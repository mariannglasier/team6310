-- Hosted CMS publication upgrade. Read README.md before running.

BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '90s';

DO $preflight$
BEGIN
  IF current_database() <> 'postgres' OR current_user <> 'postgres'
    OR NOT EXISTS (
      SELECT FROM cms_private.installations
      WHERE installation_id='cms-hosted-install-v1' AND discovery_project='uucneyuspeqpygiucfvr'
    )
  THEN RAISE EXCEPTION 'Use the reviewed hosted project SQL Editor as postgres'; END IF;

  IF (SELECT count(*) FROM cron.job WHERE jobname='refresh-scenario-prices-monthly'
      AND command LIKE '%uucneyuspeqpygiucfvr.supabase.co/functions/v1/refresh-game-data%') <> 1
  THEN RAISE EXCEPTION 'The expected hosted refresh job was not found'; END IF;

  IF EXISTS (SELECT FROM cron.job WHERE active AND command LIKE '%/functions/v1/refresh-game-data%')
    OR EXISTS (
      SELECT FROM cron.job_run_details r JOIN cron.job j USING(jobid)
      WHERE j.jobname='refresh-scenario-prices-monthly' AND r.end_time IS NULL
        AND r.status IN ('starting','running','sending','connecting')
    )
    OR EXISTS (SELECT FROM public.game_data_refresh_runs
      WHERE status='running' AND claimed_at>=clock_timestamp()-interval '15 minutes')
    OR EXISTS (SELECT FROM cms_private.maintenance_capabilities)
  THEN RAISE EXCEPTION 'Pause the hosted refresh and wait for active work to finish'; END IF;

  IF to_regclass('cms_private.live_content_edition') IS NOT NULL
    OR to_regclass('cms_private.edition_delete_permits') IS NOT NULL
    OR to_regprocedure('retention_private.stamp_run()') IS NOT NULL
    OR to_regclass('public.edition_bill_days') IS NULL
    OR to_regclass('public.cac_edition_facts') IS NULL
    OR to_regprocedure('public.cms_read_draft_before_popup_events(uuid)') IS NULL
    OR position('cms-numerical-v2' IN pg_get_functiondef('public.numerical_refresh_state()'::regprocedure))=0
    OR position('popup_events' IN pg_get_functiondef('cms_private.content_row(uuid,text,uuid)'::regprocedure))=0
    OR NOT EXISTS (SELECT FROM storage.buckets WHERE id='persona-images')
  THEN RAISE EXCEPTION 'Hosted CMS starting state differs from the reviewed baseline'; END IF;

  PERFORM pg_advisory_xact_lock(6310,1115);
END $preflight$;

LOCK TABLE public.content_versions, public.playthroughs, public.group_sessions,
  public.player_responses, public.playthrough_expenses, public.popup_events,
  cms_private.workspaces, cms_private.publications, cms_private.numerical_associations,
  public.edition_bill_days IN SHARE ROW EXCLUSIVE MODE;

CREATE TEMP TABLE cms_publication_upgrade_snapshot ON COMMIT DROP AS
SELECT (cms_private.publication_heads()->>'individual')::uuid AS initial_live,
  (SELECT count(*) FROM public.content_versions) AS editions,
  (SELECT count(*) FROM public.playthroughs) AS runs,
  (SELECT count(*) FROM public.group_sessions) AS groups,
  (SELECT count(*) FROM public.player_responses) AS responses,
  (SELECT count(*) FROM public.playthrough_expenses) AS charges,
  (SELECT count(*) FROM public.popup_events) AS popups,
  (SELECT count(*) FROM popup_private.instances) AS popup_instances,
  (SELECT count(*) FROM cms_private.workspaces) AS drafts,
  (SELECT count(*) FROM cms_private.publications) AS publications,
  (SELECT count(*) FROM cms_private.numerical_associations) AS connections,
  (SELECT count(*) FROM public.edition_bill_days) AS bill_days,
  (SELECT count(*) FROM storage.objects WHERE bucket_id='persona-images') AS images;

-- Read-only catalog fingerprints of the hosted routines reviewed for this upgrade.
DO $baseline$
DECLARE drift text;
BEGIN
  SELECT string_agg(signature, ', ' ORDER BY signature) INTO drift
  FROM (VALUES
    ('cms_private.content_guard()','16ab221776e54536e7dd150673e86b08'),
    ('cms_private.content_preflight(uuid)','576e27c3684a594fe308aabcd723f91a'),
    ('cms_private.content_row(uuid, text, uuid)','614657f743e38ba5d27c141adba5e772'),
    ('cms_private.create_content_draft(uuid, text, uuid)','d6c87053d77eab4c86aeb26d38e566e3'),
    ('cms_private.immutable_publication()','4bb8cb8eca0169b5bfb092fbd6999435'),
    ('cms_private.mirror_cac_facts(uuid, timestamp with time zone)','c8735dbf2ad963cbd6fd98a31d5c0424'),
    ('cms_private.prevent_popup_cause_removal()','a98d5daa00341c8256dbb077f943a908'),
    ('cms_private.publication_heads()','05436cc6d6dd3a6bdeeb6c2987593931'),
    ('cms_private.publication_rule(text)','3b9215d92e19c166930725c7646a665b'),
    ('cms_private.publish_content_draft(uuid, integer, uuid, text, jsonb)','d9259f3f86a21c5810fea8e0250c18e0'),
    ('cms_private.track_numerical_override()','01504a6398b5925710c01116cc179456'),
    ('cms_private.version_guard()','c589d484b4127d65fb3ba4b432d8cf7a'),
    ('group_private.configure_host_session(boolean, integer)','234600edb537bac861c77b52730b7b71'),
    ('group_private.configure_host_session(boolean, integer, boolean)','9e71127a1e5e63a3d62383dbdaae5913'),
    ('popup_private.job_only_card(text)','a09d26bd8eb56ac4eea10debda10b33c'),
    ('public.cms_create_draft(uuid, text, uuid)','cb4efac015950d25932549d6cd1a1694'),
    ('public.cms_delete_persona(uuid, integer, uuid, uuid)','d13976ab4fbdd7e24886283bc7fc4bec'),
    ('public.cms_delete_scenario(uuid, integer, uuid, uuid)','559ce2da66024ba02591a61e8a9c7de5'),
    ('public.cms_list_publications()','eecec345b51aaad4879cf86cb0a72aa8'),
    ('public.cms_publish_draft(uuid, integer, uuid, text, jsonb)','54a1e67971fd73c9bcb4ea22d09a1329'),
    ('public.cms_read_draft_before_popup_events(uuid)','7c6497cf8a7444e8caf09e78a57b8d8b'),
    ('public.cms_recover_draft(uuid, integer, uuid, text, uuid)','4c163b849920319929892c1ec248ff29'),
    ('public.cms_save_persona_bundle(uuid, integer, uuid, uuid, jsonb, jsonb)','6e743e8fd6fa305f529e258ae5dc042b'),
    ('public.cms_write_popup_event(uuid, integer, uuid, uuid, jsonb)','987043fd21c30d278d9c6131bd0ee9ca'),
    ('public.guard_bill_advancement()','7b4c655fe9ac7fc87649954f1a00d415'),
    ('public.guard_bill_definition()','e44135904c2094544d9c7bc30b1547ac'),
    ('public.guard_bill_occurrence_snapshot()','4087c4094fc1cf0ea6dfa0b75f25557c'),
    ('public.guard_published_library_content()','cf80d61a0aa24dc032c2c3fac6cfc2e6'),
    ('public.guard_scenario_fact_copy()','6b57cf19205927671f180ebac62f4658'),
    ('public.individual_scenario_candidates(uuid, uuid, integer, boolean)','0c6462210cf73e307d5de826dd3f73a5'),
    ('public.jobs_reject_published_changes()','3977753dd659ab187638bb6dc392f92f'),
    ('public.manage_scheduled_scenario_progression()','e0b6ade8e6519691647145048fb78782'),
    ('public.numerical_refresh_state()','ea9a4790a592df2e69f15b2b7ac558bb'),
    ('public.publish_scenario_source_edition(jsonb)','93be33a195580086dc56a1a8cc48487e'),
    ('public.start_individual_playthrough(uuid)','9a52f4e6594eda39da98523a6bfe4a4a')
  ) AS expected(signature, definition_hash)
  WHERE md5(replace(pg_get_functiondef(to_regprocedure(signature)),chr(13),'')) IS DISTINCT FROM definition_hash;
  IF drift IS NOT NULL THEN
    RAISE EXCEPTION 'Hosted CMS definitions changed since review: %', drift;
  END IF;
END $baseline$;

-- 20261207000000_live_content_edition.sql
SELECT pg_advisory_xact_lock(6310,1115);

-- Published editions are immutable. Only the selector changes during activation.
CREATE TABLE cms_private.live_content_edition (
 singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
 version_id uuid NOT NULL,
 changed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
 changed_by uuid
);
REVOKE ALL ON cms_private.live_content_edition FROM PUBLIC, anon, authenticated, service_role;
INSERT INTO cms_private.live_content_edition(version_id)
SELECT version_id FROM public.content_versions
WHERE status='published' AND published_at IS NOT NULL
ORDER BY version_number DESC LIMIT 1;

CREATE FUNCTION public.get_live_content_version() RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT version_id FROM cms_private.live_content_edition
$$;
REVOKE ALL ON FUNCTION public.get_live_content_version() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_live_content_version() TO anon, authenticated, service_role;

CREATE FUNCTION cms_private.activate_content_version(p_version uuid,p_actor uuid)
RETURNS uuid LANGUAGE plpgsql SET search_path='' AS $$
BEGIN
 PERFORM pg_advisory_xact_lock(6310,1115);
 IF NOT EXISTS(SELECT FROM public.content_versions WHERE version_id=p_version
   AND status='published' AND published_at IS NOT NULL) THEN
   RAISE EXCEPTION 'Choose a published edition.' USING ERRCODE='22023';
 END IF;
 INSERT INTO cms_private.live_content_edition AS live(version_id,changed_by)
 VALUES(p_version,p_actor)
 ON CONFLICT(singleton) DO UPDATE SET
   version_id=excluded.version_id,changed_by=excluded.changed_by,changed_at=clock_timestamp()
 WHERE live.version_id IS DISTINCT FROM excluded.version_id;
 RETURN p_version;
END $$;
REVOKE ALL ON FUNCTION cms_private.activate_content_version(uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION public.cms_set_live_content_version(p_version uuid) RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 RETURN cms_private.activate_content_version(p_version,auth.uid());
END $$;
REVOKE ALL ON FUNCTION public.cms_set_live_content_version(uuid) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_set_live_content_version(uuid) TO authenticated;

-- Preserve the review payload shape and record both inputs that affect review.
CREATE OR REPLACE FUNCTION cms_private.publication_heads() RETURNS jsonb
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT jsonb_build_object('individual',live.id,'group',live.id,'newest',
   (SELECT version_id FROM public.content_versions WHERE status='published' AND published_at IS NOT NULL
    ORDER BY version_number DESC LIMIT 1))
 FROM (SELECT public.get_live_content_version() id) live
$$;

CREATE OR REPLACE FUNCTION public.cms_list_publications() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 RETURN coalesce((SELECT jsonb_agg(coalesce(p.result,'{}'::jsonb)||jsonb_build_object(
   'version_id',v.version_id,'version_number',v.version_number,'published_at',v.published_at,
   'name',coalesce(w.name,'Edition '||v.version_number),'source_version',w.source_version,
   'is_live',v.version_id IS NOT DISTINCT FROM public.get_live_content_version()
 ) ORDER BY v.version_number DESC)
 FROM public.content_versions v
 LEFT JOIN cms_private.workspaces w USING(version_id)
 LEFT JOIN cms_private.publications p USING(version_id)
 WHERE v.status='published' AND v.published_at IS NOT NULL),'[]');
END $$;

DO $migration$
DECLARE edit record; body text; original_hash text; fn regprocedure;
BEGIN
 FOR edit IN SELECT * FROM (VALUES
 ('public.start_individual_playthrough(uuid)',
  $a$WHERE p.persona_id=p_persona_id AND v.status='published'$a$,
  $b$WHERE p.persona_id=p_persona_id AND v.version_id=public.get_live_content_version() AND v.status='published'$b$),
 ('group_private.configure_host_session(boolean,integer)',
  $a$where status = 'published' and published_at is not null$a$,
  $b$where version_id = public.get_live_content_version() and status = 'published' and published_at is not null$b$),
 ('cms_private.publication_rule(text)',
  $a$'PUB-ORDER','blocker','Draft number is not strictly greater than the highest published number, or final server timestamp would leave either default selector pointing elsewhere. No renumbering or selector workaround.'$a$,
  $b$'PUB-ORDER','warning','A higher-numbered edition is already published. Publishing this draft leaves the shared CAC baseline unchanged.'$b$),
 ('cms_private.content_preflight(uuid)',
  $a$AND version_number>=v.version_number)
 OR EXISTS(SELECT 1 FROM public.content_versions WHERE status='published' AND published_at>clock_timestamp()) THEN$a$,
  $b$AND version_number>v.version_number) THEN$b$),
 ('cms_private.content_preflight(uuid)',
  $a$The edition has been overtaken, or a future publication timestamp prevents a shared default. Create a fresh draft from the latest canonical published edition.$a$,
  $b$A higher-numbered edition is already published. You can publish this draft, and the shared CAC baseline will stay as it is.$b$),
 ('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)',
  $a$ PERFORM cms_private.mirror_cac_facts(p_version,instant);$a$,
  $b$ IF w.maintenance THEN
   PERFORM cms_private.activate_content_version(p_version,NULL);
 ELSIF NOT EXISTS(SELECT FROM public.content_versions WHERE status='published'
   AND published_at IS NOT NULL AND version_number>v.version_number) THEN
   PERFORM cms_private.mirror_cac_facts(p_version,instant);
 END IF;$b$),
 ('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)',
  $a$ IF cms_private.publication_heads() IS DISTINCT FROM jsonb_build_object('individual',p_version,'group',p_version) THEN
  RAISE EXCEPTION 'PUB-ORDER: selectors would not agree on the new canonical edition'; END IF;$a$,
  $b$$b$),
 ('public.publish_scenario_source_edition(jsonb)',
  $a$IF heads IS DISTINCT FROM jsonb_build_object('individual',source,'group',source)$a$,
  $b$IF (heads->>'individual')::uuid IS DISTINCT FROM source$b$),
 ('public.cms_read_draft_before_popup_events(uuid)',
  $a$ SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id=p_version;
 RETURN jsonb_build_object(
 'workspace',to_jsonb(w),$a$,
  $b$ SELECT * INTO w FROM cms_private.workspaces WHERE version_id=p_version;
 IF NOT FOUND THEN
  SELECT version_id,version_id,'Edition '||version_number,0,published_at
    INTO STRICT w.version_id,w.source_version,w.name,w.revision,w.updated_at
  FROM public.content_versions WHERE version_id=p_version AND status='published' AND published_at IS NOT NULL;
 END IF;
 RETURN jsonb_build_object('workspace',to_jsonb(w),$b$)
 ) AS changes(signature,anchor,replacement) LOOP
  fn:=edit.signature::regprocedure;
  body:=pg_get_functiondef(fn);
  original_hash:=md5(body);
  body:=replace(body,chr(13),'');
  IF length(body)-length(replace(body,edit.anchor,''))<>length(edit.anchor) THEN
   RAISE EXCEPTION 'Live edition migration needs review of % (anchor %)',fn,edit.anchor;
  END IF;
  EXECUTE replace(body,edit.anchor,edit.replacement);
  UPDATE cms_private.publication_runtime_contract SET definition_hash=md5(pg_get_functiondef(fn))
   WHERE to_regprocedure(signature)=fn AND definition_hash=original_hash;
 END LOOP;
END $migration$;

DO $recovery$
DECLARE
 fn regprocedure := 'public.cms_recover_draft(uuid,integer,uuid,text,uuid)'::regprocedure;
 body text := pg_get_functiondef(fn);
 anchor text := $old$ IF p_source IS NULL OR p_source::text IS DISTINCT FROM cms_private.publication_heads()->>'individual' THEN
  RAISE EXCEPTION 'Latest canonical published source changed. Review recovery again.' USING ERRCODE='40001'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.content_versions d JOIN public.content_versions latest ON latest.version_id=p_source WHERE d.version_id=p_version AND d.version_number<=latest.version_number) THEN
  RAISE EXCEPTION 'This draft is not overtaken. Create a normal new draft if needed.'; END IF;$old$;
BEGIN
 IF strpos(body,anchor)=0 THEN RAISE EXCEPTION 'Live edition recovery definition requires review'; END IF;
 EXECUTE replace(body,anchor,$new$ IF NOT EXISTS(SELECT FROM public.content_versions
  WHERE version_id=p_source AND status='published' AND published_at IS NOT NULL) THEN
  RAISE EXCEPTION 'Choose a published edition.' USING ERRCODE='22023'; END IF;$new$);
END $recovery$;

NOTIFY pgrst,'reload schema';

-- 20261207120000_publication_validate_behavior.sql
SELECT pg_advisory_xact_lock(6310,1115);

-- Function definitions can change without invalidating the publication data
-- contract. Keep the actual preflight checks and the transactional publisher.
DO $migration$
DECLARE
  target regprocedure := 'cms_private.content_preflight(uuid)'::regprocedure;
  definition text := pg_get_functiondef(target);
  fingerprint_check constant text := $check$ FOR x IN SELECT * FROM cms_private.publication_runtime_contract WHERE signature NOT LIKE 'group_private.%' AND (to_regprocedure(signature) IS NULL OR md5(pg_get_functiondef(to_regprocedure(signature))) IS DISTINCT FROM definition_hash) LOOP
  f:=f||jsonb_build_array(cms_private.publication_finding('PUB-MANDATORY-UNPROVEN',jsonb_build_array(to_jsonb(x)),'Gameplay functions changed since this validator was reviewed. Revalidate the contract before publication.','platform'));
 END LOOP;$check$;
BEGIN
  IF length(definition) - length(replace(definition,fingerprint_check,'')) <> length(fingerprint_check) THEN
    RAISE EXCEPTION 'Publication fingerprint gate differs from the reviewed definition';
  END IF;
  EXECUTE replace(definition,fingerprint_check,'');
END $migration$;

NOTIFY pgrst,'reload schema';

-- 20261207130000_cms_draft_publication_actions.sql
SELECT pg_advisory_xact_lock(6310,1115);

ALTER TABLE cms_private.workspaces ALTER COLUMN source_version DROP NOT NULL;

CREATE OR REPLACE FUNCTION public.cms_create_draft(p_source uuid,p_name text,p_request uuid)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE v uuid; prior cms_private.workspaces;
BEGIN
 PERFORM cms_private.require_staff();
 IF p_request IS NULL OR p_name IS NULL OR length(btrim(p_name)) NOT BETWEEN 1 AND 120 THEN
  RAISE EXCEPTION 'Draft name and request required';
 END IF;
 PERFORM pg_advisory_xact_lock(6310,1115);
 SELECT * INTO prior FROM cms_private.workspaces WHERE created_by=auth.uid() AND request_id=p_request;
 IF FOUND THEN
  IF prior.source_version IS DISTINCT FROM p_source OR prior.name IS DISTINCT FROM btrim(p_name) THEN
   RAISE EXCEPTION 'Request reused with different input';
  END IF;
  RETURN prior.version_id;
 END IF;
 IF p_source IS NOT NULL THEN
  RETURN cms_private.create_content_draft(p_source,p_name,p_request);
 END IF;

 INSERT INTO public.content_versions(version_id,version_number,status,created_by,created_at,published_at,change_summary,cms_managed)
 VALUES(gen_random_uuid(),1,'draft',auth.uid(),now(),NULL,btrim(p_name),true) RETURNING version_id INTO v;
 INSERT INTO cms_private.workspaces(version_id,source_version,name,created_by,request_id)
 VALUES(v,NULL,btrim(p_name),auth.uid(),p_request);
 INSERT INTO public.cac_edition_facts
  (version_id,service_key,fact_key,fact_title,reporting_year,value,unit,last_updated_at)
 SELECT v,c.service_key,c.fact_key,c.fact_title,c.reporting_year,c.value,c.unit,c.last_updated_at
 FROM cms_private.cac_facts(NULL) c;
 RETURN v;
END $$;

-- Extend publication without changing the maintenance or legacy caller signatures.
DO $migration$
DECLARE
 fn regprocedure := 'cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)'::regprocedure;
 body text := pg_get_functiondef(fn);
 edit record;
BEGIN
 FOR edit IN SELECT * FROM (VALUES
  ($a$p_heads jsonb)$a$, $b$p_heads jsonb, p_set_live boolean)$b$),
  ($a$jsonb_build_array('publish',p_version,p_revision,p_validator,p_heads);$a$,
   $b$jsonb_build_array('publish',p_version,p_revision,p_validator,p_heads)
        || CASE WHEN p_set_live THEN '[true]'::jsonb ELSE '[]'::jsonb END;$b$),
  ($a$ IF w.maintenance THEN
   PERFORM cms_private.activate_content_version(p_version,NULL);
 ELSIF NOT EXISTS(SELECT FROM public.content_versions WHERE status='published'
   AND published_at IS NOT NULL AND version_number>v.version_number) THEN
   PERFORM cms_private.mirror_cac_facts(p_version,instant);
 END IF;$a$,
   $b$ IF NOT w.maintenance AND NOT EXISTS(SELECT FROM public.content_versions WHERE status='published'
   AND published_at IS NOT NULL AND version_number>v.version_number) THEN
   PERFORM cms_private.mirror_cac_facts(p_version,instant);
 END IF;
 IF w.maintenance OR p_set_live THEN
   PERFORM cms_private.activate_content_version(p_version,auth.uid());
 END IF;$b$)
 ) AS patch(anchor,replacement) LOOP
  IF length(body)-length(replace(body,edit.anchor,''))<>length(edit.anchor) THEN
   RAISE EXCEPTION 'Publication actions migration needs review of %',edit.anchor;
  END IF;
  body:=replace(body,edit.anchor,edit.replacement);
 END LOOP;
 EXECUTE body;
END $migration$;

REVOKE ALL ON FUNCTION cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb,boolean)
 FROM PUBLIC,anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION cms_private.publish_content_draft(p_version uuid,p_revision integer,p_request uuid,p_validator text,p_heads jsonb)
RETURNS jsonb LANGUAGE sql SET search_path='' AS $$
 SELECT cms_private.publish_content_draft(p_version,p_revision,p_request,p_validator,p_heads,false)
$$;

CREATE FUNCTION public.cms_publish_draft(p_version uuid,p_revision integer,p_request uuid,p_validator text,p_heads jsonb,p_set_live boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_staff();
 RETURN cms_private.publish_content_draft(p_version,p_revision,p_request,p_validator,p_heads,p_set_live);
END $$;
REVOKE ALL ON FUNCTION public.cms_publish_draft(uuid,integer,uuid,text,jsonb,boolean)
 FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.cms_publish_draft(uuid,integer,uuid,text,jsonb,boolean) TO authenticated;

DO $migration$
DECLARE
 fn regprocedure := 'public.cms_list_publications()'::regprocedure;
 body text := pg_get_functiondef(fn);
 anchor text := '''name'',coalesce(w.name,''Edition ''||v.version_number),''source_version'',w.source_version,';
BEGIN
 IF strpos(body,anchor)=0 THEN RAISE EXCEPTION 'Published list definition requires review'; END IF;
 EXECUTE replace(body,anchor,anchor||' ''revision'',coalesce(w.revision,0),');
END $migration$;

DO $empty_review$
DECLARE
 body text := pg_get_functiondef('cms_private.content_preflight(uuid)'::regprocedure);
 anchor text := 'IF w.source_version::text IS DISTINCT FROM heads->>''individual'' THEN';
BEGIN
 IF strpos(body,anchor)=0 THEN RAISE EXCEPTION 'Publication source comparison requires review'; END IF;
 EXECUTE replace(body,anchor,replace(anchor,'IF ','IF w.source_version IS NOT NULL AND '));
END $empty_review$;

NOTIFY pgrst,'reload schema';

-- 20261207140000_published_edition_deletion.sql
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
  affected_version :=$b$)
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
 IF EXISTS (SELECT FROM public.game_data_refresh_runs WHERE published_version=p_source) THEN
  RAISE EXCEPTION 'A refresh log references this edition. Nothing was deleted.';
 END IF;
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

-- 20261207150000_published_deletion_review_counts.sql
DO $review_counts$
DECLARE
 body text := pg_get_functiondef('cms_private.edition_delete_plan(uuid,uuid,jsonb)'::regprocedure);
 anchor text := $old$'groups',(SELECT count(*) FROM public.group_sessions WHERE version_id=p_source),$old$;
BEGIN
 IF length(body)-length(replace(body,anchor,''))<>length(anchor) THEN
  RAISE EXCEPTION 'Published deletion review counts require review';
 END IF;
 EXECUTE replace(body,anchor,$new$'individual_runs',(SELECT count(*) FROM public.playthroughs WHERE version_id=p_source AND session_id IS NULL),
  'groups',(SELECT count(*) FROM (
   SELECT session_id FROM public.group_sessions WHERE version_id=p_source
   UNION SELECT original_session_id FROM history
  ) sessions),$new$);
END $review_counts$;

NOTIFY pgrst,'reload schema';

-- 20261207160000_discard_stale_edition_runs.sql
-- Match the eligibility for stale standalone runs in the retention job.
CREATE FUNCTION cms_private.is_stale_edition_run(run public.playthroughs)
RETURNS boolean LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT coalesce(run.session_id IS NULL AND run.status='active'
  AND run.started_at < statement_timestamp()-interval '30 days'
  AND (run.owner_user_id IS NULL OR EXISTS(
   SELECT FROM auth.users u WHERE u.id=run.owner_user_id AND u.is_anonymous
  )),false)
$$;
REVOKE ALL ON FUNCTION cms_private.is_stale_edition_run(public.playthroughs)
 FROM PUBLIC,anon,authenticated,service_role;

DO $migration$
DECLARE edit record; body text; fn regprocedure;
BEGIN
 FOR edit IN SELECT * FROM (VALUES
 ('cms_private.edition_delete_plan(uuid,uuid,jsonb)',
  $old$LEFT JOIN public.playthroughs r ON r.version_id=p_source AND r.persona_id=p.persona_id$old$,
  $new$LEFT JOIN public.playthroughs r ON r.version_id=p_source AND r.persona_id=p.persona_id
    AND NOT cms_private.is_stale_edition_run(r)$new$),
 ('cms_private.edition_delete_plan(uuid,uuid,jsonb)',
  $old$JOIN persona_map m ON m.id=r.persona_id WHERE r.version_id=p_source AND m.successor IS NOT NULL$old$,
  $new$JOIN persona_map m ON m.id=r.persona_id WHERE r.version_id=p_source AND m.successor IS NOT NULL
    AND NOT cms_private.is_stale_edition_run(r)$new$),
 ('cms_private.edition_delete_plan(uuid,uuid,jsonb)',
  $old$'active_runs',(SELECT count(*) FROM public.playthroughs WHERE version_id=p_source AND (status IS NULL OR status NOT IN ('completed','ended'))),$old$,
  $new$'active_runs',(SELECT count(*) FROM public.playthroughs r WHERE r.version_id=p_source
    AND (r.status IS NULL OR r.status NOT IN ('completed','ended')) AND NOT cms_private.is_stale_edition_run(r)),
  'stale_runs',(SELECT count(*) FROM public.playthroughs r WHERE r.version_id=p_source AND cms_private.is_stale_edition_run(r)),$new$),
 ('public.cms_delete_published_edition(uuid,uuid,jsonb,text)',
  $old$discarded integer:=0;$old$, $new$discarded integer:=0; stale_discarded integer:=0;$new$),
 ('public.cms_delete_published_edition(uuid,uuid,jsonb,text)',
  $old$ SET CONSTRAINTS public.playthrough_expenses_bill_run_edition_fk DEFERRED;

 IF p_target$old$,
  $new$ SET CONSTRAINTS public.playthrough_expenses_bill_run_edition_fk DEFERRED;

 -- Remove stale runs before applying any persona-based successor maps.
 DELETE FROM popup_private.instances i USING public.playthroughs r
  WHERE i.playthrough_id=r.playthrough_id AND r.version_id=p_source AND cms_private.is_stale_edition_run(r);
 DELETE FROM public.playthrough_expenses b USING public.playthroughs r
  WHERE b.playthrough_id=r.playthrough_id AND r.version_id=p_source AND cms_private.is_stale_edition_run(r);
 DELETE FROM public.playthroughs r WHERE r.version_id=p_source AND cms_private.is_stale_edition_run(r);
 GET DIAGNOSTICS stale_discarded=ROW_COUNT;

 IF p_target$new$),
 ('public.cms_delete_published_edition(uuid,uuid,jsonb,text)',
  $old$'discarded',discarded);$old$, $new$'discarded',discarded+stale_discarded);$new$)
 ) AS patch(signature,anchor,replacement) LOOP
  fn:=edit.signature::regprocedure;
  body:=pg_get_functiondef(fn);
  IF length(body)-length(replace(body,edit.anchor,''))<>length(edit.anchor) THEN
   RAISE EXCEPTION 'Stale edition run migration needs review of %',fn;
  END IF;
  EXECUTE replace(body,edit.anchor,edit.replacement);
 END LOOP;
END $migration$;

NOTIFY pgrst,'reload schema';

-- 20261207170000_discard_invalid_edition_mappings.sql
DO $migration$
DECLARE
 fn regprocedure := 'public.cms_delete_published_edition(uuid,uuid,jsonb,text)'::regprocedure;
 body text := pg_get_functiondef(fn);
 anchor text := $old$ IF EXISTS (SELECT FROM jsonb_array_elements((plan->'personas')||(plan->'choices')||(plan->'bills')) m
   WHERE NOT (m->>'valid')::boolean) THEN
  RAISE EXCEPTION 'Resolve invalid mappings before deleting';
 END IF;$old$;
BEGIN
 IF length(body)-length(replace(body,anchor,''))<>length(anchor) THEN
  RAISE EXCEPTION 'Edition deletion mapping guard requires review';
 END IF;
 EXECUTE replace(body,anchor,$new$
 -- Invalid suggestions count as unmapped when staff commit the reviewed
 -- deletion. Normalize personas first, since they determine eligible bills
 -- and choices. Rebuild each plan under the same locks and transaction.
 FOREACH item IN ARRAY ARRAY['personas','choices','bills'] LOOP
  IF EXISTS (SELECT FROM jsonb_array_elements(plan->item) m WHERE NOT (m->>'valid')::boolean) THEN
   p_mappings:=jsonb_set(p_mappings,ARRAY[item],coalesce(p_mappings->item,'{}'::jsonb)||
    (SELECT jsonb_object_agg(m->>'id',NULL::uuid) FROM jsonb_array_elements(plan->item) m
     WHERE NOT (m->>'valid')::boolean));
   plan:=cms_private.edition_delete_plan(p_source,p_target,p_mappings);
  END IF;
 END LOOP;$new$);
END $migration$;

NOTIFY pgrst,'reload schema';

-- 20261207180000_allow_edition_deletion_with_open_individual_runs.sql
CREATE FUNCTION cms_private.discard_individual_run_on_edition_deletion(run public.playthroughs)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT coalesce(run.session_id IS NULL AND run.status='active',false)
$$;
REVOKE ALL ON FUNCTION cms_private.discard_individual_run_on_edition_deletion(public.playthroughs)
 FROM PUBLIC,anon,authenticated,service_role;

DO $migration$
DECLARE fn regprocedure; body text;
BEGIN
 FOREACH fn IN ARRAY ARRAY[
  'cms_private.edition_delete_plan(uuid,uuid,jsonb)'::regprocedure,
  'public.cms_delete_published_edition(uuid,uuid,jsonb,text)'::regprocedure
 ] LOOP
  body:=pg_get_functiondef(fn);
  IF strpos(body,'cms_private.is_stale_edition_run(r)')=0 THEN
   RAISE EXCEPTION 'Edition individual run selection requires review: %',fn;
  END IF;
  body:=replace(body,'cms_private.is_stale_edition_run(r)',
    'cms_private.discard_individual_run_on_edition_deletion(r)');
  body:=replace(body,'''stale_runs''','''active_individual_runs_to_discard''');
  body:=replace(body,'stale_discarded','active_individual_discarded');
  EXECUTE replace(body,'Remove stale runs before applying','Remove active standalone runs before applying');
 END LOOP;
END $migration$;

DROP FUNCTION cms_private.is_stale_edition_run(public.playthroughs);
NOTIFY pgrst,'reload schema';

-- 20261207190000_scope_edition_counter_update.sql
DO $migration$
DECLARE
 body text := pg_get_functiondef('cms_private.version_guard()'::regprocedure);
 anchor text := $old$(SELECT coalesce(max(version_number),0) FROM public.content_versions))+1
   RETURNING last_number INTO NEW.version_number;$old$;
BEGIN
 IF length(body)-length(replace(body,anchor,''))<>length(anchor) THEN
  RAISE EXCEPTION 'Edition number counter definition requires review';
 END IF;
 EXECUTE replace(body,anchor,$new$(SELECT coalesce(max(version_number),0) FROM public.content_versions))+1
   WHERE singleton
   RETURNING last_number INTO NEW.version_number;$new$);
END $migration$;

-- 20261207200000_fix_popup_matching_id.sql
-- Leave matching_id out of the insert so PostgreSQL assigns it on creation.
-- The existing conflict update keeps the saved identity on edits.
DO $migration$
DECLARE
  definition text := pg_get_functiondef(
    'public.cms_write_popup_event(uuid,integer,uuid,uuid,jsonb)'::regprocedure
  );
  old_insert constant text := 'insert into public.popup_events values (event.*)';
BEGIN
  IF strpos(definition, old_insert) = 0 THEN
    RAISE EXCEPTION 'Popup write definition drift';
  END IF;

  EXECUTE replace(definition, old_insert, $insert$
    insert into public.popup_events (
      version_id, popup_event_id, cause_choice_id, cause_bill_expense_id,
      delay_in_days, visible, description, missed_work_days, weekly_pay_effect,
      weekly_pay_change, balance_change
    ) values (
      event.version_id, event.popup_event_id, event.cause_choice_id, event.cause_bill_expense_id,
      event.delay_in_days, event.visible, event.description, event.missed_work_days,
      event.weekly_pay_effect, event.weekly_pay_change, event.balance_change
    )$insert$);
END $migration$;

-- 20261207210000_include_general_individual_scenarios.sql
CREATE OR REPLACE FUNCTION public.individual_scenario_candidates(v uuid,p uuid,d integer,employed boolean)
RETURNS TABLE(scenario_id uuid,scheduled boolean)
LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT s.scenario_id,s.schedule_type='scheduled'
  FROM public.scenarios s
  LEFT JOIN public.scenario_library_metadata m USING(scenario_id,version_id)
  WHERE s.version_id=v AND (s.persona_intent=p OR s.persona_intent IS NULL)
    AND (NOT cms_private.has_bill_calendar(v) OR NOT EXISTS (
      SELECT 1 FROM public.scenario_bill_links l
      WHERE l.version_id=v AND l.scenario_id=s.scenario_id
    ))
    AND (m.scenario_id IS NULL OR (m.enabled AND m.engine='ordinary'
      AND (NOT (m.requires_employment OR popup_private.job_only_card(m.library_key)) OR employed IS TRUE)))
    AND ((s.schedule_type='scheduled' AND s.default_day=d)
      OR (s.schedule_type='non_scheduled' AND m.library_key IS DISTINCT FROM 'D005'))
$$;

UPDATE cms_private.publication_runtime_contract
SET definition_hash=md5(pg_get_functiondef(signature::regprocedure))
WHERE signature='public.individual_scenario_candidates(uuid,uuid,integer,boolean)';

DO $migration$
BEGIN
  EXECUTE replace(
    pg_get_functiondef('cms_private.publication_rule(text)'::regprocedure),
    'General/unassigned scenarios, missing library metadata or employment gating exclude optional content.',
    'Scheduling, library availability or employment gating can exclude optional content.'
  );
END $migration$;

-- 20261207220000_cascade_popup_cause_deletion.sql
DROP TRIGGER protect_popup_choice ON public.choices;
DROP TRIGGER protect_popup_bill ON public.persona_expenses;
DROP FUNCTION cms_private.prevent_popup_cause_removal();

ALTER TABLE public.popup_events
  DROP CONSTRAINT popup_events_cause_choice,
  DROP CONSTRAINT popup_events_cause_bill,
  ADD CONSTRAINT popup_events_cause_choice
    FOREIGN KEY (version_id, cause_choice_id)
    REFERENCES public.choices(version_id, choice_id)
    ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED,
  ADD CONSTRAINT popup_events_cause_bill
    FOREIGN KEY (version_id, cause_bill_expense_id)
    REFERENCES public.persona_expenses(version_id, expense_id)
    ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED;

-- 20261207230000_allow_bill_popup_cascade_in_persona_save.sql
DO $migration$
DECLARE
  body text := pg_get_functiondef(
    'public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)'::regprocedure
  );
  anchor constant text :=
    $$FOR dependency IN SELECT * FROM pg_constraint WHERE contype = 'f' AND confrelid = 'public.persona_expenses'::regclass LOOP$$;
BEGIN
  IF strpos(body, anchor) = 0 THEN
    RAISE EXCEPTION 'Persona expense dependency check definition drift';
  END IF;

  EXECUTE replace(body, anchor, $query$
    FOR dependency IN
      SELECT * FROM pg_constraint
      WHERE contype = 'f' AND confrelid = 'public.persona_expenses'::regclass
        AND NOT (conrelid = 'public.popup_events'::regclass
          AND conname = 'popup_events_cause_bill' AND confdeltype = 'c')
    LOOP$query$);
END $migration$;

-- 20261208000000_scope_numerical_override_to_edited_row.sql
CREATE OR REPLACE FUNCTION cms_private.track_numerical_override() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  association cms_private.numerical_associations;
  old_row jsonb := to_jsonb(OLD);
  new_row jsonb := to_jsonb(NEW);
  row_key text := CASE TG_TABLE_NAME
    WHEN 'jobs' THEN 'job_id'
    WHEN 'choices' THEN 'choice_id'
    WHEN 'popup_events' THEN 'popup_event_id'
    WHEN 'persona_expenses' THEN 'expense_id'
    WHEN 'scenario_edition_prices' THEN 'version_id'
  END;
BEGIN
  IF EXISTS (
    SELECT 1 FROM cms_private.maintenance_capabilities
    WHERE version_id = NEW.version_id AND transaction_id = pg_current_xact_id()
  ) THEN RETURN NEW; END IF;

  FOR association IN
    SELECT * FROM cms_private.numerical_associations
    WHERE version_id = NEW.version_id AND table_name = TG_TABLE_NAME
      AND row_id = (new_row->>row_key)::uuid
  LOOP
    IF association.status = 'confirmed'
      AND old_row->association.column_name IS DISTINCT FROM new_row->association.column_name
    THEN
      RAISE EXCEPTION 'Pause automatic updates before editing this amount' USING ERRCODE = '22023';
    END IF;

    IF old_row->>'persona_id' IS DISTINCT FROM new_row->>'persona_id'
      OR old_row->>'soc_code' IS DISTINCT FROM new_row->>'soc_code'
      OR old_row->>'area_code' IS DISTINCT FROM new_row->>'area_code'
      OR old_row->>'scenario_id' IS DISTINCT FROM new_row->>'scenario_id'
    THEN
      UPDATE cms_private.numerical_associations SET status = 'ambiguous'
      WHERE version_id = association.version_id AND association_id = association.association_id;
    END IF;

    IF old_row->>'response_text' IS DISTINCT FROM new_row->>'response_text' THEN
      UPDATE cms_private.numerical_associations SET tax_copy_approved = false
      WHERE version_id = association.version_id AND association_id = association.association_id;
    END IF;
  END LOOP;
  RETURN NEW;
END $$;

-- 20261208010000_allow_popup_cascades_in_editor_deletions.sql
DO $migration$
DECLARE
  edit record;
  body text;
  anchor constant text :=
    $$FOR x IN SELECT * FROM pg_constraint WHERE contype='f' AND confrelid=ANY(owned) LOOP$$;
BEGIN
  FOR edit IN SELECT * FROM (VALUES
    ('public.cms_delete_scenario(uuid,integer,uuid,uuid)', 'popup_events_cause_choice'),
    ('public.cms_delete_persona(uuid,integer,uuid,uuid)', 'popup_events_cause_bill')
  ) AS targets(signature, constraint_name)
  LOOP
    body := pg_get_functiondef(edit.signature::regprocedure);
    IF strpos(body, anchor) = 0 THEN
      RAISE EXCEPTION 'Editor deletion dependency check definition drift in %', edit.signature;
    END IF;

    EXECUTE replace(body, anchor, format($query$
      FOR x IN SELECT * FROM pg_constraint
      WHERE contype='f' AND confrelid=ANY(owned)
        AND NOT (conrelid='public.popup_events'::regclass
          AND conname=%L AND confdeltype='c')
      LOOP$query$, edit.constraint_name));
  END LOOP;
END $migration$;

DO $postflight$
BEGIN
  IF NOT EXISTS (
    SELECT FROM cms_publication_upgrade_snapshot s
    WHERE s.initial_live IS NOT NULL
      AND public.get_live_content_version()=s.initial_live
      AND s.editions=(SELECT count(*) FROM public.content_versions)
      AND s.runs=(SELECT count(*) FROM public.playthroughs)
      AND s.groups=(SELECT count(*) FROM public.group_sessions)
      AND s.responses=(SELECT count(*) FROM public.player_responses)
      AND s.charges=(SELECT count(*) FROM public.playthrough_expenses)
      AND s.popups=(SELECT count(*) FROM public.popup_events)
      AND s.popup_instances=(SELECT count(*) FROM popup_private.instances)
      AND s.drafts=(SELECT count(*) FROM cms_private.workspaces)
      AND s.publications=(SELECT count(*) FROM cms_private.publications)
      AND s.connections=(SELECT count(*) FROM cms_private.numerical_associations)
      AND s.bill_days=(SELECT count(*) FROM public.edition_bill_days)
      AND s.images=(SELECT count(*) FROM storage.objects WHERE bucket_id='persona-images')
  ) THEN RAISE EXCEPTION 'CMS publication upgrade failed its preservation check'; END IF;

  IF NOT has_function_privilege('anon','public.get_live_content_version()','EXECUTE')
    OR has_function_privilege('anon','public.cms_set_live_content_version(uuid)','EXECUTE')
    OR has_function_privilege('anon','public.cms_delete_published_edition(uuid,uuid,jsonb,text)','EXECUTE')
    OR position('has_bill_calendar' IN pg_get_functiondef(
      'public.individual_scenario_candidates(uuid,uuid,integer,boolean)'::regprocedure))=0
    OR position('popup_event_id' IN pg_get_functiondef('cms_private.track_numerical_override()'::regprocedure))=0
  THEN RAISE EXCEPTION 'CMS publication upgrade failed its runtime and access check'; END IF;
END $postflight$;

NOTIFY pgrst,'reload schema';
COMMIT;
SELECT 'Hosted CMS publication upgrade committed' AS result, public.get_live_content_version() AS live_version;
