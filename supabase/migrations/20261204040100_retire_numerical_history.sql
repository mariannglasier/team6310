BEGIN;

-- Preserve the reporting floor for each edition's exact wage connection.
UPDATE cms_private.numerical_associations a
SET context=context||jsonb_build_object('accepted_wage_year',
 greatest((context->>'accepted_wage_year')::integer,
   cms_private.minimum_wage_year(a.version_id,a.source_id,a.definition)))
WHERE definition->>'kind'='wage'
 AND cms_private.minimum_wage_year(a.version_id,a.source_id,a.definition) >
   coalesce((context->>'accepted_wage_year')::integer,0);

CREATE OR REPLACE FUNCTION cms_private.minimum_wage_year(p_version uuid,p_source uuid,p_definition jsonb)
RETURNS integer LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT max((context->>'accepted_wage_year')::integer)
 FROM cms_private.numerical_associations
 WHERE version_id=p_version AND source_id=p_source AND definition=p_definition
$$;

DO $migration$
DECLARE
 rule record;
 body text;
 publisher regprocedure := 'public.publish_scenario_source_edition(jsonb)'::regprocedure;
 old_hash text := md5(pg_get_functiondef(publisher));
BEGIN
 IF NOT EXISTS (SELECT FROM cms_private.publication_runtime_contract
    WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash)
 THEN RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract'; END IF;

 -- The existing validated cache extraction becomes an ordinary private helper.
 body:=pg_get_functiondef('cms_private.cache_refresh_readings()'::regprocedure);
 body:=replace(body,'cms_private.cache_refresh_readings()','cms_private.cache_refresh_readings(p_provider text,p_result jsonb)');
 body:=replace(body,'RETURNS trigger','RETURNS void');
 body:=replace(body,'NEW.observation','p_result');
 body:=replace(body,'NEW.provider','p_provider');
 body:=replace(body,'RETURN NEW;','RETURN;');
 EXECUTE body;

 -- Enumerate the explicitly authorized differences from the transaction's
 -- in-memory change set. The full graph comparison still runs before and after publication.
 body:=pg_get_functiondef('cms_private.verify_numerical_graph(jsonb,uuid)'::regprocedure);
 body:=replace(body,'p_target uuid)','p_target uuid, p_changes jsonb)');
 FOR rule IN SELECT * FROM (VALUES
 ($old$SELECT a.row_id,a.column_name,e.after_cents FROM cms_private.numerical_effects e JOIN cms_private.numerical_associations a USING(version_id,association_id) WHERE e.version_id=p_target AND a.table_name=t$old$,
  $new$SELECT a.row_id,a.column_name,(change->>'after')::numeric AS after_cents
 FROM jsonb_array_elements(p_changes) change
 JOIN cms_private.numerical_associations a
 ON a.version_id=p_target AND a.association_id=(change->>'association_id')::uuid
 WHERE a.table_name=t$new$)
 ) AS edit(before_text,after_text) LOOP
   IF length(body)-length(replace(body,rule.before_text,''))<>length(rule.before_text)
   THEN RAISE EXCEPTION 'Numerical verification definition drift'; END IF;
   body:=replace(body,rule.before_text,rule.after_text);
 END LOOP;
 EXECUTE body;
 body:=pg_get_functiondef(publisher);
 FOR rule IN SELECT * FROM (VALUES
 ($old$prior cms_private.numerical_operations; $old$, ''),
 ($old$ SELECT * INTO prior FROM cms_private.numerical_operations WHERE operation_id=operation;
 IF FOUND THEN
 IF prior.payload IS DISTINCT FROM p_catalog THEN RAISE EXCEPTION 'Operation identity reused with different input'; END IF;
 RETURN prior.result_version; END IF;$old$, ''),
 ($old$   INSERT INTO cms_private.numerical_observations VALUES((o->>'observation_id')::uuid,
     (o->>'source_id')::uuid,cents,o->'provenance',clock_timestamp()) ON CONFLICT DO NOTHING;
   IF NOT EXISTS(SELECT 1 FROM cms_private.numerical_observations WHERE observation_id=(o->>'observation_id')::uuid
     AND source_id=(o->>'source_id')::uuid AND value_cents=cents AND provenance=o->'provenance') THEN
     RAISE EXCEPTION 'Observation identity reused';
   END IF;$old$, ''),
 ($old$ INSERT INTO cms_private.numerical_effects VALUES(target,a.association_id,(change->>'observation')::uuid,(change->>'before')::bigint,(change->>'after')::bigint);$old$, ''),
 ($old$ INSERT INTO cms_private.numerical_operations(operation_id,source_version,result_version,payload,result) VALUES(operation,source,target,p_catalog,result||jsonb_build_object('principal','maintenance'));$old$, '')
 ) AS edit(before_text,after_text) LOOP
   IF length(body)-length(replace(body,rule.before_text,''))<>length(rule.before_text)
   THEN RAISE EXCEPTION 'Numerical history removal definition drift'; END IF;
   body:=replace(body,rule.before_text,rule.after_text);
 END LOOP;
 IF length(body)-length(replace(body,'verify_numerical_graph(snapshot,target)','')) <>
    2*length('verify_numerical_graph(snapshot,target)') THEN RAISE EXCEPTION 'Graph verification call drift'; END IF;
 EXECUTE replace(body,'verify_numerical_graph(snapshot,target)','verify_numerical_graph(snapshot,target,changes)');
 UPDATE cms_private.publication_runtime_contract SET definition_hash=md5(pg_get_functiondef(publisher))
 WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash;
END $migration$;

REVOKE ALL ON FUNCTION cms_private.cache_refresh_readings(text,jsonb),
 cms_private.verify_numerical_graph(jsonb,uuid,jsonb) FROM PUBLIC,anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION public.record_provider_observation(p_request uuid,p_provider text,p_observation jsonb)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM cms_private.require_maintenance();
 IF p_request IS NULL OR p_provider IS NULL OR p_provider NOT IN ('census-acs','simulation-numerical-v1')
   OR jsonb_typeof(p_observation) IS DISTINCT FROM 'object'
 THEN RAISE EXCEPTION 'Invalid provider observation'; END IF;
 PERFORM cms_private.cache_refresh_readings(p_provider,p_observation);
 PERFORM cms_private.cache_fact_readings(p_provider,p_observation,
   coalesce((p_observation->>'checkedAt')::timestamptz,clock_timestamp()));
END $$;

DROP FUNCTION cms_private.verify_numerical_graph(jsonb,uuid);
DROP TABLE cms_private.numerical_effects;
DROP TABLE cms_private.numerical_observations;
DROP TABLE cms_private.numerical_operations;
DROP TABLE cms_private.provider_observations;
DROP FUNCTION cms_private.cache_refresh_readings();
DROP FUNCTION cms_private.cache_fact_refresh();

NOTIFY pgrst,'reload schema';
COMMIT;
