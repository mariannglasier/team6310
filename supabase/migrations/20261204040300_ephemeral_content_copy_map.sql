BEGIN;

-- Only unpublished fact previews need to find their immediate source scenario.
ALTER TABLE cms_private.workspaces
 ADD COLUMN fact_source_scenarios jsonb NOT NULL DEFAULT '{}'::jsonb;
UPDATE cms_private.workspaces w SET fact_source_scenarios=source.scenarios
FROM (
  SELECT l.version_id,jsonb_object_agg(l.draft_id::text,l.source_id) AS scenarios
  FROM cms_private.lineage l JOIN public.content_versions v USING(version_id)
  WHERE l.table_name='scenarios' AND v.status='draft' AND v.published_at IS NULL
  GROUP BY l.version_id
) source WHERE w.version_id=source.version_id;

DO $migration$
DECLARE
 edit record;
 body text;
 function_signature text;
 publisher regprocedure := 'public.publish_scenario_source_edition(jsonb)'::regprocedure;
 old_hash text := md5(pg_get_functiondef(publisher));
BEGIN
 IF NOT EXISTS (SELECT FROM cms_private.publication_runtime_contract
    WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash)
 THEN RAISE EXCEPTION 'Numerical publisher differs from its installed runtime contract'; END IF;

 FOR edit IN SELECT * FROM (VALUES
 ('cms_private.copy_content_graph(uuid,uuid,jsonb)',
  $old$ IF EXISTS(SELECT 1 FROM cms_private.lineage WHERE version_id=p_target) THEN
 RAISE EXCEPTION 'COPY-TARGET: destination already copied'; END IF;$old$,
  $new$ -- Intentionally fail if the caller's session already owns this temp name.
 CREATE TEMP TABLE cms_copy_map (
   version_id uuid NOT NULL, table_name text NOT NULL, source_id uuid NOT NULL, draft_id uuid NOT NULL,
   PRIMARY KEY(version_id,table_name,source_id), UNIQUE(version_id,table_name,draft_id)
 ) ON COMMIT DROP;$new$),
 ('cms_private.create_content_draft(uuid,text,uuid)',
  $old$PERFORM cms_private.copy_associations(p_source,v); RETURN v;$old$,
  $new$PERFORM cms_private.copy_associations(p_source,v);
 IF auth.role() IS DISTINCT FROM 'service_role' THEN
   UPDATE cms_private.workspaces SET fact_source_scenarios=coalesce((
     SELECT jsonb_object_agg(draft_id::text,source_id) FROM pg_temp.cms_copy_map
     WHERE version_id=v AND table_name='scenarios'
   ),'{}') WHERE version_id=v;
   DROP TABLE pg_temp.cms_copy_map;
 END IF;
 RETURN v;$new$),
 ('public.cms_fact_observation_preview(uuid,uuid,text)',
  $old$ LEFT JOIN cms_private.lineage l ON l.version_id=v.version_id AND l.table_name='scenarios' AND l.draft_id=p_scenario$old$,''),
 ('public.cms_fact_observation_preview(uuid,uuid,text)',
  $old$ELSE l.source_id END$old$,$new$ELSE (w.fact_source_scenarios->>p_scenario::text)::uuid END$new$),
 ('public.cms_delete_scenario(uuid,integer,uuid,uuid)',
  $old$ UPDATE cms_private.workspaces SET revision=revision+1,updated_at=now() WHERE version_id=p_version;$old$,
  $new$ UPDATE cms_private.workspaces SET revision=revision+1,updated_at=now(),
 fact_source_scenarios=fact_source_scenarios-p_scenario::text WHERE version_id=p_version;$new$),
 ('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)',
  $old$ UPDATE cms_private.workspaces SET revision=revision+1,updated_at=instant WHERE version_id=p_version;$old$,
  $new$ UPDATE cms_private.workspaces SET revision=revision+1,updated_at=instant,
 fact_source_scenarios='{}' WHERE version_id=p_version;$new$),
 ('public.publish_scenario_source_edition(jsonb)',
  $old$ DELETE FROM cms_private.maintenance_capabilities WHERE version_id=target;$old$,
  $new$ DROP TABLE pg_temp.cms_copy_map;
 DELETE FROM cms_private.maintenance_capabilities WHERE version_id=target;$new$)
 ) AS changes(fn,old_text,new_text) LOOP
   body:=pg_get_functiondef(to_regprocedure(edit.fn));
   IF body IS NULL OR length(body)-length(replace(body,edit.old_text,''))<>length(edit.old_text)
   THEN RAISE EXCEPTION 'Copy mapping contract drift: %',edit.fn; END IF;
   EXECUTE replace(body,edit.old_text,edit.new_text);
 END LOOP;

 FOREACH function_signature IN ARRAY ARRAY['cms_private.copy_content_graph(uuid,uuid,jsonb)',
   'cms_private.copy_associations(uuid,uuid)','cms_private.remap_popup_event(jsonb,uuid)',
   'cms_private.verify_numerical_graph(jsonb,uuid,jsonb)'] LOOP
   body:=pg_get_functiondef(to_regprocedure(function_signature));
   body:=replace(body,$token$'lineage',$token$,'');
   EXECUTE replace(body,'cms_private.lineage','pg_temp.cms_copy_map');
 END LOOP;
 FOREACH function_signature IN ARRAY ARRAY['public.cms_delete_draft(uuid,integer)',
   'public.cms_delete_scenario(uuid,integer,uuid,uuid)','public.cms_delete_persona(uuid,integer,uuid,uuid)',
   'public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)','public.cms_delete_job(uuid,integer,uuid,uuid)',
   'cms_private.content_preflight(uuid)','public.cms_publication_preflight(uuid)'] LOOP
   body:=pg_get_functiondef(to_regprocedure(function_signature));
   body:=regexp_replace(body,'DELETE FROM cms_private\.lineage[^;]+;','','g');
   body:=replace(body,$token$'cms_private.lineage'::regclass,$token$,'');
   body:=replace(body,$token$'cms_private.lineage',$token$,'');
   body:=replace(body,$token$,'lineage_count',(SELECT count(*) FROM cms_private.lineage WHERE version_id=p_version)$token$,'');
   EXECUTE body;
 END LOOP;
 IF EXISTS (
   SELECT FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname IN ('public','cms_private') AND p.prosrc ~ 'cms_private\.lineage\M'
 ) THEN RAISE EXCEPTION 'Persistent lineage still has live database callers'; END IF;
 UPDATE cms_private.publication_runtime_contract SET definition_hash=md5(pg_get_functiondef(publisher))
 WHERE signature='public.publish_scenario_source_edition(jsonb)' AND definition_hash=old_hash;
END $migration$;

DROP TABLE cms_private.lineage;
NOTIFY pgrst,'reload schema';
COMMIT;
