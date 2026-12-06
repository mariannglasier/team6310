BEGIN;

ALTER TABLE cms_private.workspaces ADD COLUMN numerical_payload_fingerprint text;
CREATE UNIQUE INDEX cms_numerical_publication_request ON cms_private.workspaces(request_id)
 WHERE numerical_payload_fingerprint IS NOT NULL;

CREATE FUNCTION cms_private.numerical_configuration_fingerprint(p_version uuid) RETURNS text
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT md5(coalesce(jsonb_agg(jsonb_build_array(
   a.association_id,a.table_name,a.row_id,a.column_name,a.source_id,a.definition,
   a.status,a.overridden,a.context->'cpi_anchor',a.context->'accepted_wage_year',
   CASE WHEN a.status='confirmed' THEN cms_private.content_row(p_version,a.table_name,a.row_id)->a.column_name END
 ) ORDER BY a.association_id),'[]')::text)
 FROM cms_private.numerical_associations a WHERE a.version_id=p_version
$$;
REVOKE ALL ON FUNCTION cms_private.numerical_configuration_fingerprint(uuid)
 FROM PUBLIC,anon,authenticated,service_role;

-- Replace the transport and retry checks in the protected publisher. Changed
-- publications still feed the existing evidence readers during the transition.
DO $migration$
DECLARE rule record; body text;
 publisher regprocedure := 'public.publish_scenario_source_edition(jsonb)'::regprocedure;
 old_hash text := md5(pg_get_functiondef(publisher));
BEGIN
 IF NOT EXISTS (SELECT FROM cms_private.publication_runtime_contract
    WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash)
 THEN RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract'; END IF;

 FOR rule IN SELECT * FROM (VALUES
 ('public.numerical_refresh_state()',
  $old$'contract','cms-numerical-v1'$old$,
  $new$'contract','cms-numerical-v2','configuration_fingerprint',cms_private.numerical_configuration_fingerprint(v)$new$),
 ('public.numerical_refresh_state()',
  $old$THEN cms_private.minimum_wage_year(v,a.source_id,a.definition) END$old$,
  $new$THEN greatest(cms_private.minimum_wage_year(v,a.source_id,a.definition),(a.context->>'accepted_wage_year')::integer) END$new$),
 ('public.cms_confirm_numerical_association(uuid,integer,uuid,text,uuid,text,uuid,jsonb,boolean)',
  $old$definition=excluded.definition,context=excluded.context,status='confirmed'$old$,
  $new$definition=excluded.definition,context=excluded.context ||
   CASE WHEN numerical_associations.source_id=excluded.source_id
     AND numerical_associations.definition=excluded.definition
     AND numerical_associations.context ? 'accepted_wage_year'
   THEN jsonb_build_object('accepted_wage_year',numerical_associations.context->'accepted_wage_year')
   ELSE '{}'::jsonb END,status='confirmed'$new$),
 ('cms_private.audit_numerical_association()',
  $old$ PERFORM cms_private.require_staff();$old$,
  $new$ IF TG_OP='UPDATE' AND auth.role()='service_role' AND auth.uid() IS NULL
   AND OLD.definition->>'kind'='wage'
   AND to_jsonb(OLD)-'context'=to_jsonb(NEW)-'context'
   AND OLD.context-'accepted_wage_year'=NEW.context-'accepted_wage_year'
   AND (NEW.context->>'accepted_wage_year')::integer > coalesce((OLD.context->>'accepted_wage_year')::integer,0)
 THEN RETURN NEW; END IF;
 PERFORM cms_private.require_staff();$new$),
 (publisher::text,
  $old$prior cms_private.numerical_operations;$old$,
  $new$prior cms_private.numerical_operations; receipt_version uuid; receipt_fingerprint text;$new$),
 (publisher::text,
  $old$IF p_catalog->>'contract' IS DISTINCT FROM 'cms-numerical-v1' OR jsonb_typeof(p_catalog->'observations') IS DISTINCT FROM 'array'
 OR p_catalog-ARRAY['contract','request_id','source_version','association_revision','observations']<>'{}'$old$,
  $new$IF p_catalog->>'contract' IS DISTINCT FROM 'cms-numerical-v2' OR jsonb_typeof(p_catalog->'observations') IS DISTINCT FROM 'array'
 OR (p_catalog->>'configuration_fingerprint' ~ '^[0-9a-f]{32}$') IS NOT TRUE
 OR p_catalog-ARRAY['contract','request_id','source_version','configuration_fingerprint','observations']<>'{}'$new$),
 (publisher::text,
  $old$ SELECT * INTO prior FROM cms_private.numerical_operations WHERE operation_id=operation;$old$,
  $new$ SELECT version_id,numerical_payload_fingerprint INTO receipt_version,receipt_fingerprint
 FROM cms_private.workspaces WHERE request_id=operation AND numerical_payload_fingerprint IS NOT NULL;
 IF FOUND THEN
   IF receipt_fingerprint IS DISTINCT FROM md5(p_catalog::text) THEN
     RAISE EXCEPTION 'Operation identity reused with different input';
   END IF;
   RETURN receipt_version;
 END IF;
 SELECT * INTO prior FROM cms_private.numerical_operations WHERE operation_id=operation;$new$),
 (publisher::text,
  $old$(p_catalog->>'association_revision')::bigint IS DISTINCT FROM coalesce((SELECT revision FROM cms_private.association_revisions WHERE version_id=source),0)$old$,
  $new$p_catalog->>'configuration_fingerprint' IS DISTINCT FROM cms_private.numerical_configuration_fingerprint(source)$new$),
 (publisher::text,
  $old$ INSERT INTO cms_private.numerical_observations VALUES((o->>'observation_id')::uuid,(o->>'source_id')::uuid,(o->>'value_cents')::bigint,o->'provenance',clock_timestamp()) ON CONFLICT DO NOTHING;
 IF NOT EXISTS(SELECT 1 FROM cms_private.numerical_observations WHERE observation_id=(o->>'observation_id')::uuid AND source_id=(o->>'source_id')::uuid AND value_cents=(o->>'value_cents')::bigint AND provenance=o->'provenance') THEN RAISE EXCEPTION 'Observation identity reused'; END IF;$old$,
  $new$ IF (o->>'observation_id')::uuid IS NULL OR (o->>'source_id')::uuid IS NULL THEN
   RAISE EXCEPTION 'Observation and source identity required';
 END IF;$new$),
 (publisher::text,
  $old$< cms_private.minimum_wage_year(source,a.source_id,a.definition)$old$,
  $new$< greatest(cms_private.minimum_wage_year(source,a.source_id,a.definition),(a.context->>'accepted_wage_year')::integer)$new$),
 (publisher::text,
  $old$ IF before_value*100<>cents THEN changes:=$old$,
  $new$ IF a.definition->>'kind'='wage' AND (o#>>'{provenance,period}')::integer >
       coalesce((a.context->>'accepted_wage_year')::integer,0) THEN
   UPDATE cms_private.numerical_associations SET context=context ||
     jsonb_build_object('accepted_wage_year',(o#>>'{provenance,period}')::integer)
   WHERE version_id=source AND association_id=a.association_id;
 END IF;
 IF before_value*100<>cents THEN
   INSERT INTO cms_private.numerical_observations VALUES((o->>'observation_id')::uuid,
     (o->>'source_id')::uuid,cents,o->'provenance',clock_timestamp()) ON CONFLICT DO NOTHING;
   IF NOT EXISTS(SELECT 1 FROM cms_private.numerical_observations WHERE observation_id=(o->>'observation_id')::uuid
     AND source_id=(o->>'source_id')::uuid AND value_cents=cents AND provenance=o->'provenance') THEN
     RAISE EXCEPTION 'Observation identity reused';
   END IF;
   changes:=$new$),
 (publisher::text,
  $old$ result:=jsonb_build_object('status','unchanged','version_id',source);
 INSERT INTO cms_private.numerical_operations(operation_id,source_version,result_version,payload,result) VALUES(operation,source,source,p_catalog,result);
 RETURN source; END IF;$old$,
  $new$ RETURN source; END IF;$new$),
 (publisher::text,
  $old$ DELETE FROM cms_private.maintenance_capabilities WHERE version_id=target;$old$,
  $new$ UPDATE cms_private.workspaces SET numerical_payload_fingerprint=md5(p_catalog::text)
 WHERE version_id=target;
 DELETE FROM cms_private.maintenance_capabilities WHERE version_id=target;$new$)
 ) AS edits(signature,before_text,after_text) LOOP
   body:=pg_get_functiondef(to_regprocedure(rule.signature));
   IF body IS NULL OR length(body)-length(replace(body,rule.before_text,''))<>length(rule.before_text) THEN
     RAISE EXCEPTION 'Numerical publication contract drift: %',rule.signature;
   END IF;
   EXECUTE replace(body,rule.before_text,rule.after_text);
 END LOOP;
 UPDATE cms_private.publication_runtime_contract SET definition_hash=md5(pg_get_functiondef(publisher))
 WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash;
END $migration$;

NOTIFY pgrst,'reload schema';
COMMIT;
