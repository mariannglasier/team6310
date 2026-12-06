BEGIN;

CREATE FUNCTION cms_private.general_cpi_definition() RETURNS jsonb
LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT '{"contract":"numerical-provider-v1","kind":"general-cpi","key":"general-cpi","calculation":{"series":"CUUR0000SA0","source":"cpi"}}'::jsonb
$$;
REVOKE ALL ON FUNCTION cms_private.general_cpi_definition() FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION cms_private.general_cpi_anchor(p_amount numeric) RETURNS jsonb
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT jsonb_build_object('price_cents',p_amount*100,'index',r.value,'period',r.period)
 FROM (SELECT 1) seed LEFT JOIN cms_private.latest_numerical_observations r
 ON r.query='{"provider":"cpi","series":"CUUR0000SA0"}'::jsonb
$$;
REVOKE ALL ON FUNCTION cms_private.general_cpi_anchor(numeric) FROM PUBLIC,anon,authenticated,service_role;

-- Published prices remain immutable. A pending CPI anchor may be filled once
-- by the protected publisher, which already holds the publication lock.
DO $migration$
DECLARE r record; d text;
 publisher regprocedure := 'public.publish_scenario_source_edition(jsonb)'::regprocedure;
 old_hash text := md5(pg_get_functiondef(publisher));
BEGIN
 IF NOT EXISTS (SELECT FROM cms_private.publication_runtime_contract
    WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash)
 THEN RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract'; END IF;
 FOR r IN SELECT * FROM (VALUES
 ('cms_private.staff_calculations(uuid,text,uuid,text)',
   $old$WHERE item->>'field'=p_column),'[]');$old$,
   $new$WHERE item->>'field'=p_column),'[]') ||
     CASE WHEN destination->>p_column IS NOT NULL AND
          cms_private.publication_money((destination->>p_column)::numeric)
       THEN jsonb_build_array(jsonb_build_object('key','general-cpi','label','General CPI',
         'provider','BLS Consumer Price Index','series','CUUR0000SA0',
         'definition',cms_private.general_cpi_definition()))
       ELSE '[]'::jsonb END;$new$),
 ('public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text)',
   $old$UPDATE cms_private.numerical_associations SET status='paused'$old$,
   $new$UPDATE cms_private.numerical_associations SET status='paused',
     context=CASE WHEN definition=cms_private.general_cpi_definition()
       THEN context || jsonb_build_object('paused_amount',
         cms_private.content_row(p_version,p_table,p_row)->p_column) ELSE context END$new$),
 ('public.cms_set_numerical_connection(uuid,integer,text,uuid,text,text,text)',
   $old$IF src IS NULL THEN$old$,
   $new$IF src IS NULL AND selected<>cms_private.general_cpi_definition() THEN$new$),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
   $old$DECLARE r jsonb; revision bigint;$old$,
   $new$DECLARE r jsonb; revision bigint; anchor jsonb; prior cms_private.numerical_associations;$new$),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
   $old$ IF p_definition->>'contract' IS DISTINCT FROM 'numerical-provider-v1'$old$,
   $new$ IF p_definition->>'kind'='tax' OR p_tax_copy_approved THEN RAISE EXCEPTION 'Tax automation is unsupported'; END IF;
 IF p_definition=cms_private.general_cpi_definition() THEN
   IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(cms_private.staff_calculations(p_version,p_table,p_row,p_column)) option
     WHERE option->'definition'=p_definition)
   OR EXISTS (SELECT 1 FROM cms_private.numerical_associations WHERE version_id=p_version AND source_id=p_source AND association_id<>p_association)
   THEN RAISE EXCEPTION 'Invalid General CPI destination or source identity'; END IF;
   SELECT * INTO prior FROM cms_private.numerical_associations
   WHERE version_id=p_version AND association_id=p_association AND table_name=p_table
     AND row_id=p_row AND column_name=p_column AND definition=p_definition;
   IF FOUND AND (prior.status='confirmed' OR
       (prior.status='paused' AND prior.context->'paused_amount'=r->p_column)) THEN
     anchor:=prior.context->'cpi_anchor';
   ELSE
     anchor:=cms_private.general_cpi_anchor((r->>p_column)::numeric);
   END IF;
 ELSIF p_definition->>'contract' IS DISTINCT FROM 'numerical-provider-v1'$new$),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
   $old$p_definition,r-'created_at','confirmed'$old$,
   $new$p_definition,(r-'created_at') ||
     CASE WHEN anchor IS NOT NULL THEN jsonb_build_object('cpi_anchor',anchor) ELSE '{}'::jsonb END,'confirmed'$new$),
 ('cms_private.audit_numerical_association()',
   $old$ PERFORM cms_private.require_staff();$old$,
   $new$ IF TG_OP='UPDATE' AND auth.role()='service_role' AND auth.uid() IS NULL
     AND OLD.definition=cms_private.general_cpi_definition()
     AND OLD.context#>>'{cpi_anchor,index}' IS NULL AND NEW.context#>>'{cpi_anchor,index}' IS NOT NULL
     AND to_jsonb(OLD)-'context'=to_jsonb(NEW)-'context'
     AND OLD.context-'cpi_anchor'=NEW.context-'cpi_anchor' THEN RETURN NEW; END IF;
 PERFORM cms_private.require_staff();$new$),
 ('public.publish_scenario_source_edition(jsonb)',
   $old$ cents:=(o->>'value_cents')::bigint;$old$,
   $new$ IF a.definition->>'kind'='tax' THEN CONTINUE; END IF;
 cents:=(o->>'value_cents')::bigint;
 IF a.definition=cms_private.general_cpi_definition() THEN
   DECLARE reading cms_private.latest_numerical_observations; anchor jsonb := a.context->'cpi_anchor';
   BEGIN
     SELECT * INTO reading FROM cms_private.latest_numerical_observations
     WHERE query='{"provider":"cpi","series":"CUUR0000SA0"}'::jsonb;
     IF NOT FOUND OR jsonb_build_object('period',reading.period,'value',reading.value)
        IS DISTINCT FROM o#>'{provenance,general_cpi}' THEN
       RAISE EXCEPTION 'General CPI reading changed' USING ERRCODE='40001';
     END IF;
     IF anchor->>'index' IS NULL THEN
       IF cents IS DISTINCT FROM (anchor->>'price_cents')::numeric THEN RAISE EXCEPTION 'Invalid CPI anchor price'; END IF;
       UPDATE cms_private.numerical_associations
       SET context=jsonb_set(context,'{cpi_anchor}',jsonb_build_object(
         'price_cents',anchor->'price_cents','index',reading.value,'period',reading.period))
       WHERE version_id=source AND association_id=a.association_id;
       CONTINUE;
     END IF;
     IF reading.period < anchor->>'period' OR
        cents IS DISTINCT FROM round((anchor->>'price_cents')::numeric * reading.value / (anchor->>'index')::numeric)
     THEN RAISE EXCEPTION 'Invalid General CPI projection'; END IF;
   END;
 END IF;$new$)
 ) AS patch(signature, before_text, after_text) LOOP
   d:=pg_get_functiondef(to_regprocedure(r.signature));
   IF d IS NULL OR length(d)-length(replace(d,r.before_text,''))<>length(r.before_text)
   THEN RAISE EXCEPTION 'General CPI implementation drift: %',r.signature; END IF;
   EXECUTE replace(d,r.before_text,r.after_text);
 END LOOP;
 UPDATE cms_private.publication_runtime_contract SET definition_hash=md5(pg_get_functiondef(publisher))
 WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash;
END $migration$;
NOTIFY pgrst,'reload schema';
COMMIT;
