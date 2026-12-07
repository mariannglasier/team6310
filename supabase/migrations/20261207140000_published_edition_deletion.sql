BEGIN;
SELECT pg_advisory_xact_lock(6310,1115);

-- Each existing row begins a separate identity. The generic edition copy
-- copies these columns unchanged and retains its temporary relationship map.
DO $matching$
DECLARE t text;
BEGIN
 FOREACH t IN ARRAY ARRAY['personas','scenarios','choices','persona_expenses','jobs','popup_events'] LOOP
  EXECUTE format('ALTER TABLE public.%I ADD COLUMN matching_id uuid NOT NULL DEFAULT gen_random_uuid(), ADD UNIQUE(version_id,matching_id)',t);
 END LOOP;
END $matching$;

ALTER TABLE public.playthroughs ADD COLUMN original_version_id uuid;
ALTER TABLE public.playthrough_expenses ALTER CONSTRAINT playthrough_expenses_bill_run_edition_fk DEFERRABLE;

CREATE TABLE cms_private.edition_delete_permits (
 source_id uuid PRIMARY KEY,
 target_id uuid,
 transaction_id xid8 NOT NULL
);
CREATE TABLE cms_private.edition_number_counter (
 singleton boolean PRIMARY KEY DEFAULT true CHECK(singleton),
 last_number integer NOT NULL
);
INSERT INTO cms_private.edition_number_counter(last_number)
SELECT coalesce(max(version_number),0) FROM public.content_versions;

-- Group summaries retain counts, with the original denominator and without
-- participant identifiers. Original session IDs are provenance, not FKs.
CREATE TABLE cms_private.migrated_group_vote_history (
 history_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 version_id uuid NOT NULL,
 original_version_id uuid NOT NULL,
 original_session_id uuid NOT NULL,
 kind text NOT NULL CHECK(kind IN ('scenario','bill','job','employment')),
 round_key text NOT NULL,
 option_key text NOT NULL,
 label text NOT NULL,
 choice_id uuid,
 expense_id uuid,
 job_id uuid,
 votes integer NOT NULL CHECK(votes>0),
 total_votes integer NOT NULL CHECK(total_votes>=votes)
);
CREATE INDEX ON cms_private.migrated_group_vote_history(version_id);
REVOKE ALL ON cms_private.edition_delete_permits,cms_private.edition_number_counter,cms_private.migrated_group_vote_history
 FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION cms_private.edition_delete_permitted(p_source uuid,p_target uuid DEFAULT NULL)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS (SELECT FROM cms_private.edition_delete_permits
  WHERE source_id=p_source AND transaction_id=pg_current_xact_id_if_assigned()
    AND (p_target IS NULL OR target_id=p_target))
$$;
REVOKE ALL ON FUNCTION cms_private.edition_delete_permitted(uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

DO $guard$
DECLARE edit record; body text;
BEGIN
 FOR edit IN SELECT * FROM (VALUES
 ('cms_private.version_guard()', $a$BEGIN
 IF TG_OP='INSERT'$a$, $b$BEGIN
 IF TG_OP='DELETE' AND cms_private.edition_delete_permitted(OLD.version_id) THEN RETURN OLD; END IF;
 IF TG_OP='INSERT'$b$),
 ('cms_private.version_guard()', $a$SELECT coalesce(max(version_number),0)+1 INTO NEW.version_number FROM public.content_versions;$a$,
  $b$UPDATE cms_private.edition_number_counter SET last_number=greatest(last_number,
    (SELECT coalesce(max(version_number),0) FROM public.content_versions))+1
   RETURNING last_number INTO NEW.version_number;$b$),
 ('cms_private.content_guard()', $a$BEGIN
 FOR v IN$a$, $b$BEGIN
 IF TG_OP='DELETE' AND cms_private.edition_delete_permitted(OLD.version_id) THEN RETURN OLD; END IF;
 FOR v IN$b$),
 ('public.guard_published_library_content()', $a$BEGIN
 IF TG_OP<>'INSERT'$a$, $b$BEGIN
 IF TG_OP='DELETE' AND cms_private.edition_delete_permitted(OLD.version_id) THEN RETURN OLD; END IF;
 IF TG_OP<>'INSERT'$b$),
 ('public.guard_scenario_fact_copy()', $a$BEGIN
  IF TG_OP <> 'INSERT'$a$, $b$BEGIN
  IF TG_OP='DELETE' AND cms_private.edition_delete_permitted(OLD.version_id) THEN RETURN OLD; END IF;
  IF TG_OP <> 'INSERT'$b$),
 ('cms_private.immutable_publication()', $a$BEGIN RAISE EXCEPTION$a$, $b$BEGIN
 IF TG_OP='DELETE' AND TG_TABLE_SCHEMA='cms_private' AND TG_TABLE_NAME='publications'
   AND cms_private.edition_delete_permitted((to_jsonb(OLD)->>'version_id')::uuid) THEN RETURN OLD; END IF;
 RAISE EXCEPTION$b$),
 ('public.guard_bill_occurrence_snapshot()', $a$BEGIN
 IF ROW(NEW.playthrough_expense_id$a$, $b$BEGIN
 IF NEW.version_id IS DISTINCT FROM OLD.version_id
  AND cms_private.edition_delete_permitted(OLD.version_id,NEW.version_id)
  AND (to_jsonb(NEW)-ARRAY['version_id','expense_id'])=(to_jsonb(OLD)-ARRAY['version_id','expense_id'])
  THEN RETURN NEW; END IF;
 IF ROW(NEW.playthrough_expense_id$b$),
 ('public.guard_bill_advancement()', $a$BEGIN
 IF (NEW.current_day$a$, $b$BEGIN
 IF NEW.version_id IS DISTINCT FROM OLD.version_id
   AND cms_private.edition_delete_permitted(OLD.version_id,NEW.version_id) THEN RETURN NEW; END IF;
 IF (NEW.current_day$b$),
 ('public.manage_scheduled_scenario_progression()', $a$BEGIN
 IF OLD.current_scenario_id$a$, $b$BEGIN
 IF NEW.version_id IS DISTINCT FROM OLD.version_id
   AND cms_private.edition_delete_permitted(OLD.version_id,NEW.version_id) THEN RETURN NEW; END IF;
 IF OLD.current_scenario_id$b$)
 ) AS changes(signature,anchor,replacement) LOOP
   body:=pg_get_functiondef(edit.signature::regprocedure);
   IF length(body)-length(replace(body,edit.anchor,''))<>length(edit.anchor) THEN
      RAISE EXCEPTION 'Published deletion migration needs review of %',edit.signature;
   END IF;
   EXECUTE replace(body,edit.anchor,edit.replacement);
 END LOOP;
END $guard$;
ALTER FUNCTION cms_private.immutable_publication() SECURITY DEFINER;
ALTER FUNCTION public.guard_bill_occurrence_snapshot() SECURITY DEFINER;

DO $additional_guards$
DECLARE edit record; body text;
BEGIN
 FOR edit IN SELECT * FROM (VALUES
 ('public.guard_bill_definition()', $a$BEGIN
 IF TG_OP<>'INSERT'$a$, $b$BEGIN
 IF TG_OP='DELETE' AND cms_private.edition_delete_permitted(OLD.version_id) THEN RETURN OLD; END IF;
 IF TG_OP<>'INSERT'$b$),
 ('public.jobs_reject_published_changes()', $a$begin
  affected_version :=$a$, $b$begin
  if tg_op = 'DELETE' and cms_private.edition_delete_permitted(old.version_id) then return old; end if;
  affected_version :=$b$),
 ('retention_private.stamp_run()', $a$begin
  if new.owner_user_id$a$, $b$begin
  if new.version_id is distinct from old.version_id
    and cms_private.edition_delete_permitted(old.version_id,new.version_id) then return new; end if;
  if new.owner_user_id$b$)
 ) AS changes(signature,anchor,replacement) LOOP
   body:=pg_get_functiondef(edit.signature::regprocedure);
   IF length(body)-length(replace(body,edit.anchor,''))<>length(edit.anchor) THEN
      RAISE EXCEPTION 'Published deletion migration needs review of %',edit.signature;
   END IF;
   EXECUTE replace(body,edit.anchor,edit.replacement);
 END LOOP;
END $additional_guards$;

CREATE FUNCTION cms_private.guard_run_origin() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF TG_OP='INSERT' THEN
  IF NEW.original_version_id IS NOT NULL THEN
   RAISE EXCEPTION 'New runs start in their own edition';
  END IF;
 ELSIF (NEW.original_version_id IS DISTINCT FROM OLD.original_version_id OR NEW.version_id IS DISTINCT FROM OLD.version_id)
  AND NOT cms_private.edition_delete_permitted(OLD.version_id,NEW.version_id) THEN
  RAISE EXCEPTION 'Run edition provenance is immutable';
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION cms_private.guard_run_origin() FROM PUBLIC,anon,authenticated,service_role;
CREATE TRIGGER guard_run_origin BEFORE INSERT OR UPDATE OF original_version_id,version_id ON public.playthroughs
FOR EACH ROW EXECUTE FUNCTION cms_private.guard_run_origin();

CREATE FUNCTION cms_private.edition_successor(p_map jsonb,p_old uuid,p_suggested uuid)
RETURNS uuid LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT CASE WHEN p_map ? p_old::text THEN (p_map->>p_old::text)::uuid ELSE p_suggested END
$$;

-- Flatten raw vote rows and inherited summaries so a second deletion can
-- move the same counts without rebuilding ratios from rounded percentages.
CREATE FUNCTION cms_private.edition_group_vote_history(p_source uuid)
RETURNS TABLE(original_version_id uuid,original_session_id uuid,kind text,round_key text,option_key text,
 label text,choice_id uuid,expense_id uuid,job_id uuid,votes integer,total_votes integer)
LANGUAGE sql STABLE SET search_path='' AS $$
 WITH options AS (
  SELECT g.session_id,'scenario' kind,v.scenario_id::text round_key,v.choice_id::text option_key,
    c.choice_text label,v.choice_id,NULL::uuid expense_id,NULL::uuid job_id
  FROM public.group_sessions g JOIN public.group_votes v USING(session_id)
  JOIN public.choices c USING(choice_id) WHERE g.version_id=p_source
  UNION ALL
  SELECT g.session_id,'bill',b.bill_id::text,v.choice,v.choice,NULL,b.expense_id,NULL
  FROM public.group_sessions g JOIN group_private.bill_occurrences b USING(session_id)
  JOIN group_private.bill_votes v USING(session_id,bill_id) WHERE g.version_id=p_source
  UNION ALL
  SELECT g.session_id,'job','job',j.job_id::text,j.title,NULL,NULL,j.job_id
  FROM public.group_sessions g JOIN public.group_job_votes v USING(session_id)
  JOIN public.jobs j USING(job_id) WHERE g.version_id=p_source
  UNION ALL
  SELECT g.session_id,'employment',v.stage,v.option_id,v.option_id,NULL,NULL,NULL
  FROM public.group_sessions g JOIN public.group_employment_votes v USING(session_id) WHERE g.version_id=p_source
 ), counts AS (
  SELECT o.*,count(*)::integer votes FROM options o GROUP BY 1,2,3,4,5,6,7,8
 )
 SELECT p_source,c.session_id,c.kind,c.round_key,c.option_key,c.label,c.choice_id,c.expense_id,c.job_id,
   c.votes,sum(c.votes) OVER (PARTITION BY c.session_id,c.kind,c.round_key)::integer
 FROM counts c
 UNION ALL
 SELECT h.original_version_id,h.original_session_id,h.kind,h.round_key,h.option_key,h.label,h.choice_id,h.expense_id,h.job_id,h.votes,h.total_votes
 FROM cms_private.migrated_group_vote_history h WHERE h.version_id=p_source
$$;

CREATE FUNCTION cms_private.edition_delete_plan(p_source uuid,p_target uuid,p_mappings jsonb)
RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE source_number integer; result jsonb;
BEGIN
 SELECT version_number INTO STRICT source_number FROM public.content_versions
 WHERE version_id=p_source AND status='published' AND published_at IS NOT NULL;
 IF p_target IS NOT NULL AND NOT EXISTS (SELECT FROM public.content_versions
  WHERE version_id=p_target AND status='published' AND published_at IS NOT NULL AND version_number>source_number)
 THEN RAISE EXCEPTION 'Choose a newer published destination edition'; END IF;
 IF jsonb_typeof(p_mappings) IS DISTINCT FROM 'object'
  OR p_mappings-ARRAY['personas','choices','bills'] <> '{}'::jsonb
  OR EXISTS(SELECT FROM jsonb_each(p_mappings) x WHERE jsonb_typeof(x.value)<>'object')
 THEN RAISE EXCEPTION 'Invalid edition mappings'; END IF;

 WITH history AS MATERIALIZED (SELECT * FROM cms_private.edition_group_vote_history(p_source)),
 persona_map AS (
  SELECT p.persona_id id,p.name label,
   cms_private.edition_successor(p_mappings->'personas',p.persona_id,d.persona_id) successor,
   count(r.playthrough_id)::integer records
  FROM public.personas p LEFT JOIN public.personas d ON d.version_id=p_target AND d.matching_id=p.matching_id
  LEFT JOIN public.playthroughs r ON r.version_id=p_source AND r.persona_id=p.persona_id
  WHERE p.version_id=p_source GROUP BY p.persona_id,p.name,d.persona_id
 ), kept AS (
  SELECT r.playthrough_id,m.successor AS persona FROM public.playthroughs r
  JOIN persona_map m ON m.id=r.persona_id WHERE r.version_id=p_source AND m.successor IS NOT NULL
 ), choice_uses AS (
  SELECT r.choice_id,k.persona,1 AS records FROM public.player_responses r JOIN kept k USING(playthrough_id)
  WHERE r.version_id=p_source
  UNION ALL SELECT h.choice_id,NULL,h.votes FROM history h WHERE h.choice_id IS NOT NULL
 ), bill_uses AS (
  SELECT b.expense_id,k.persona,1 AS records FROM public.playthrough_expenses b JOIN kept k USING(playthrough_id)
  WHERE b.version_id=p_source
  UNION ALL SELECT h.expense_id,NULL,h.votes FROM history h WHERE h.expense_id IS NOT NULL
 ), choice_map AS (
  SELECT c.choice_id id,c.choice_text label,s.title AS scenario,
   array_remove(array_agg(DISTINCT u.persona),NULL) personas,sum(u.records)::integer records,
   cms_private.edition_successor(p_mappings->'choices',c.choice_id,d.choice_id) successor,
   coalesce((p_mappings->'choices') ? c.choice_id::text,false) decided
  FROM choice_uses u JOIN public.choices c ON c.choice_id=u.choice_id AND c.version_id=p_source
  JOIN public.scenarios s USING(scenario_id,version_id)
  LEFT JOIN public.choices d ON d.version_id=p_target AND d.matching_id=c.matching_id
  GROUP BY c.choice_id,c.choice_text,s.title,d.choice_id
 ), bill_map AS (
  SELECT e.expense_id id,e.name label,m.label AS source_persona,m.id AS source_persona_id,m.successor AS persona,
   sum(u.records)::integer records,
   cms_private.edition_successor(p_mappings->'bills',e.expense_id,d.expense_id) successor,
   coalesce((p_mappings->'bills') ? e.expense_id::text,false) decided
  FROM bill_uses u JOIN public.persona_expenses e ON e.expense_id=u.expense_id AND e.version_id=p_source
  JOIN persona_map m ON m.id=e.persona_id
  LEFT JOIN public.persona_expenses d ON d.version_id=p_target AND d.matching_id=e.matching_id AND d.persona_id=m.successor
  GROUP BY e.expense_id,e.name,m.label,m.id,m.successor,d.expense_id
 )
 SELECT jsonb_build_object(
  'source',p_source,'target',p_target,
  'live',p_source IS NOT DISTINCT FROM public.get_live_content_version(),
  'active_runs',(SELECT count(*) FROM public.playthroughs WHERE version_id=p_source AND (status IS NULL OR status NOT IN ('completed','ended'))),
  'open_groups',(SELECT count(*) FROM public.group_sessions WHERE version_id=p_source AND status='open'),
  'groups',(SELECT count(*) FROM public.group_sessions WHERE version_id=p_source),
  'group_votes',(SELECT coalesce(sum(votes),0) FROM history),
  'personas',coalesce((SELECT jsonb_agg(to_jsonb(m)||jsonb_build_object(
    'decided',coalesce((p_mappings->'personas') ? m.id::text,false),
    'valid',m.successor IS NULL OR EXISTS(SELECT FROM public.personas d WHERE d.version_id=p_target AND d.persona_id=m.successor)
   ) ORDER BY label,id) FROM persona_map m WHERE records>0 OR EXISTS(SELECT FROM bill_map b WHERE b.source_persona_id=m.id)),'[]'),
  'choices',coalesce((SELECT jsonb_agg(to_jsonb(m)||jsonb_build_object('valid',m.successor IS NULL OR EXISTS(
    SELECT FROM public.choices c JOIN public.scenarios s USING(scenario_id,version_id)
    WHERE c.version_id=p_target AND c.choice_id=m.successor AND
     (s.persona_intent IS NULL OR cardinality(m.personas)=0 OR m.personas=ARRAY[s.persona_intent])
   )) ORDER BY scenario,label,id) FROM choice_map m),'[]'),
  'bills',coalesce((SELECT jsonb_agg(to_jsonb(m)||jsonb_build_object('valid',m.successor IS NULL OR EXISTS(
    SELECT FROM public.persona_expenses d WHERE d.version_id=p_target AND d.expense_id=m.successor AND d.persona_id=m.persona
   )) ORDER BY label,id) FROM bill_map m),'[]'),
  'destination_personas',coalesce((SELECT jsonb_agg(jsonb_build_object('id',persona_id,'name',name) ORDER BY name,persona_id)
   FROM public.personas WHERE version_id=p_target),'[]'),
  'destination_scenarios',coalesce((SELECT jsonb_agg(jsonb_build_object('id',s.scenario_id,'title',s.title,
    'persona_id',s.persona_intent,'persona',p.name,'choices',coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.choice_id,'label',c.choice_text) ORDER BY c.choice_text,c.choice_id)
      FROM public.choices c WHERE c.version_id=p_target AND c.scenario_id=s.scenario_id),'[]')) ORDER BY s.title,s.scenario_id)
   FROM public.scenarios s LEFT JOIN public.personas p ON p.persona_id=s.persona_intent AND p.version_id=s.version_id WHERE s.version_id=p_target),'[]'),
  'destination_bills',coalesce((SELECT jsonb_agg(jsonb_build_object('id',expense_id,'label',name,'persona_id',persona_id) ORDER BY name,expense_id)
   FROM public.persona_expenses WHERE version_id=p_target),'[]')
 ) INTO result;
 RETURN result;
END $$;

CREATE FUNCTION public.cms_review_published_deletion(p_source uuid,p_target uuid,p_mappings jsonb)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE plan jsonb;
BEGIN
 PERFORM cms_private.require_staff();
 plan:=cms_private.edition_delete_plan(p_source,p_target,p_mappings);
 RETURN plan||jsonb_build_object('fingerprint',md5(plan::text));
END $$;

CREATE FUNCTION public.cms_delete_published_edition(p_source uuid,p_target uuid,p_mappings jsonb,p_fingerprint text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE plan jsonb; item text; migrated integer:=0; discarded integer:=0;
BEGIN
 PERFORM cms_private.require_staff();
 PERFORM set_config('lock_timeout','5s',true);
 PERFORM pg_advisory_xact_lock(6310,1115);
 -- Exclude new starts and protect the reviewed records through the commit.
 LOCK TABLE public.group_sessions, public.playthroughs, public.player_responses, public.playthrough_expenses,
  public.group_votes, public.group_job_votes, public.group_employment_votes,
  group_private.bill_occurrences, group_private.bill_votes, popup_private.instances IN SHARE ROW EXCLUSIVE MODE;
 plan:=cms_private.edition_delete_plan(p_source,p_target,p_mappings);
 IF p_fingerprint IS DISTINCT FROM md5(plan::text) THEN
  RAISE EXCEPTION 'Edition history changed. Review deletion again.' USING ERRCODE='40001';
 END IF;
 IF (plan->>'live')::boolean OR (plan->>'active_runs')::integer>0 OR (plan->>'open_groups')::integer>0 THEN
  RAISE EXCEPTION 'A Live edition or an edition with a game in progress cannot be deleted';
 END IF;
 IF EXISTS (SELECT FROM jsonb_array_elements((plan->'personas')||(plan->'choices')||(plan->'bills')) m
   WHERE NOT (m->>'valid')::boolean) THEN
  RAISE EXCEPTION 'Resolve invalid mappings before deleting';
 END IF;
 INSERT INTO cms_private.edition_delete_permits VALUES(p_source,p_target,pg_current_xact_id());
 SET CONSTRAINTS public.playthrough_expenses_bill_run_edition_fk DEFERRED;

 IF p_target IS NOT NULL THEN
  WITH choices AS (SELECT * FROM jsonb_to_recordset(plan->'choices') AS m(id uuid,successor uuid)),
       bills AS (SELECT * FROM jsonb_to_recordset(plan->'bills') AS m(id uuid,successor uuid))
  INSERT INTO cms_private.migrated_group_vote_history
    (version_id,original_version_id,original_session_id,kind,round_key,option_key,label,choice_id,expense_id,job_id,votes,total_votes)
  SELECT p_target,h.original_version_id,h.original_session_id,h.kind,h.round_key,h.option_key,h.label,
    c.successor,b.successor,new_job.job_id,h.votes,h.total_votes
  FROM cms_private.edition_group_vote_history(p_source) h
  LEFT JOIN choices c ON c.id=h.choice_id
  LEFT JOIN bills b ON b.id=h.expense_id
  LEFT JOIN public.jobs old_job ON old_job.job_id=h.job_id AND old_job.version_id=p_source
  LEFT JOIN public.jobs new_job ON new_job.matching_id=old_job.matching_id AND new_job.version_id=p_target
  WHERE (h.kind<>'scenario' OR c.successor IS NOT NULL) AND (h.kind<>'bill' OR b.successor IS NOT NULL);

  -- Keep actual committed amounts. Keep popup instances only when both their
  -- event definition and the associated run/bill will survive the move.
  UPDATE popup_private.instances i SET version_id=p_target,popup_event_id=new_popup.popup_event_id
  FROM public.playthroughs r JOIN jsonb_to_recordset(plan->'personas') AS m(id uuid,successor uuid) ON m.id=r.persona_id,
   public.popup_events old_popup JOIN public.popup_events new_popup
    ON new_popup.version_id=p_target AND new_popup.matching_id=old_popup.matching_id
  WHERE i.version_id=p_source AND r.playthrough_id=i.playthrough_id AND m.successor IS NOT NULL
    AND old_popup.version_id=p_source AND old_popup.popup_event_id=i.popup_event_id
    AND (i.individual_bill_id IS NULL OR EXISTS(SELECT FROM public.playthrough_expenses b
       JOIN jsonb_to_recordset(plan->'bills') AS mapped(id uuid,successor uuid) ON mapped.id=b.expense_id
       WHERE b.playthrough_expense_id=i.individual_bill_id AND mapped.successor IS NOT NULL));

  UPDATE public.player_responses a SET version_id=p_target,choice_id=c.successor
  FROM public.playthroughs r JOIN jsonb_to_recordset(plan->'personas') AS m(id uuid,successor uuid) ON m.id=r.persona_id,
    jsonb_to_recordset(plan->'choices') AS c(id uuid,successor uuid)
  WHERE a.version_id=p_source AND a.playthrough_id=r.playthrough_id AND a.choice_id=c.id
   AND m.successor IS NOT NULL AND c.successor IS NOT NULL;

  UPDATE public.playthrough_expenses b SET version_id=p_target,expense_id=e.successor
  FROM public.playthroughs r JOIN jsonb_to_recordset(plan->'personas') AS m(id uuid,successor uuid) ON m.id=r.persona_id,
    jsonb_to_recordset(plan->'bills') AS e(id uuid,successor uuid)
  WHERE b.version_id=p_source AND b.playthrough_id=r.playthrough_id AND b.expense_id=e.id
   AND m.successor IS NOT NULL AND e.successor IS NOT NULL;

  WITH retained AS (
   SELECT r.playthrough_id,m.successor persona_id,new_s.scenario_id,new_j.job_id
   FROM public.playthroughs r JOIN jsonb_to_recordset(plan->'personas') AS m(id uuid,successor uuid) ON m.id=r.persona_id
   LEFT JOIN public.scenarios old_s ON old_s.scenario_id=r.current_scenario_id AND old_s.version_id=p_source
   LEFT JOIN public.scenarios new_s ON new_s.version_id=p_target AND new_s.matching_id=old_s.matching_id
    AND (new_s.persona_intent IS NULL OR new_s.persona_intent=m.successor)
   LEFT JOIN public.jobs old_j ON old_j.job_id=r.current_job_id AND old_j.version_id=p_source
   LEFT JOIN public.jobs new_j ON new_j.version_id=p_target AND new_j.matching_id=old_j.matching_id
   WHERE r.version_id=p_source AND m.successor IS NOT NULL
  )
  UPDATE public.playthroughs r SET version_id=p_target,persona_id=k.persona_id,
   current_scenario_id=k.scenario_id,current_job_id=k.job_id,session_id=NULL,participant_id=NULL,
   original_version_id=coalesce(r.original_version_id,p_source)
  FROM retained k WHERE k.playthrough_id=r.playthrough_id;
  GET DIAGNOSTICS migrated=ROW_COUNT;
 END IF;

 DELETE FROM popup_private.instances WHERE version_id=p_source;
 DELETE FROM public.player_responses WHERE version_id=p_source;
 DELETE FROM public.playthrough_expenses WHERE version_id=p_source;
 DELETE FROM public.playthroughs WHERE version_id=p_source;
 GET DIAGNOSTICS discarded=ROW_COUNT;
 DELETE FROM public.group_sessions WHERE version_id=p_source;
 DELETE FROM cms_private.migrated_group_vote_history WHERE version_id=p_source;
 DELETE FROM cms_private.numerical_associations WHERE version_id=p_source;
 DELETE FROM cms_private.publications WHERE version_id=p_source;
 UPDATE cms_private.workspaces SET source_version=NULL WHERE source_version=p_source;
 DELETE FROM cms_private.workspaces WHERE version_id=p_source;

 FOREACH item IN ARRAY ARRAY['popup_events','scenario_bill_links','scenario_fact_copy',
   'scenario_library_metadata','scenario_statistics','cac_support_effects','choices',
   'persona_expenses','scenarios','personas','jobs','statistics','scenario_edition_prices','cac_edition_facts'] LOOP
   EXECUTE format('DELETE FROM public.%I WHERE version_id=$1',item) USING p_source;
 END LOOP;
 DELETE FROM public.content_versions WHERE version_id=p_source;
 DELETE FROM cms_private.edition_delete_permits WHERE source_id=p_source;
 SET CONSTRAINTS public.playthrough_expenses_bill_run_edition_fk IMMEDIATE;
 RETURN jsonb_build_object('version_id',p_source,'migrated',migrated,'discarded',discarded);
END $$;

REVOKE ALL ON FUNCTION public.cms_review_published_deletion(uuid,uuid,jsonb),
 public.cms_delete_published_edition(uuid,uuid,jsonb,text) FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON FUNCTION cms_private.edition_successor(jsonb,uuid,uuid),
 cms_private.edition_group_vote_history(uuid), cms_private.edition_delete_plan(uuid,uuid,jsonb)
 FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_review_published_deletion(uuid,uuid,jsonb),
 public.cms_delete_published_edition(uuid,uuid,jsonb,text) TO authenticated;

DO $counts$
DECLARE body text := pg_get_functiondef('public.cms_list_publications()'::regprocedure);
 anchor text := '''is_live'',v.version_id IS NOT DISTINCT FROM public.get_live_content_version()';
BEGIN
 IF strpos(body,anchor)=0 THEN RAISE EXCEPTION 'Edition count migration needs review of the published list'; END IF;
 EXECUTE replace(body,anchor,anchor||$fields$,
   'playthrough_count',(SELECT count(*) FROM public.playthroughs r
     WHERE r.version_id=v.version_id AND (r.original_version_id IS NULL OR r.original_version_id=v.version_id)),
   'inherited_playthrough_count',(SELECT count(*) FROM public.playthroughs r
     WHERE r.version_id=v.version_id AND r.original_version_id IS NOT NULL AND r.original_version_id<>v.version_id)$fields$);
END $counts$;

NOTIFY pgrst,'reload schema';
COMMIT;
