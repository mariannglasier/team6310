-- Shared graph-copy extraction. No maintenance API or authorization bypass.
BEGIN;
CREATE FUNCTION cms_private.copy_content_graph(p_source uuid,p_target uuid,p_snapshot jsonb)
RETURNS void LANGUAGE plpgsql SET search_path='' AS $copy$
DECLARE v uuid:=p_target;
 tables text[]:=ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects','scenario_statistics','scenario_library_metadata','scenario_fact_copy','scenario_bill_links','scenario_edition_prices'];
 t text; key text; snapshot jsonb:=p_snapshot; item jsonb; field record; mapped uuid; cols text; occupied boolean;
BEGIN
 PERFORM cms_private.require_staff();
 IF p_source IS NOT DISTINCT FROM p_target OR NOT EXISTS(
 SELECT 1 FROM cms_private.workspaces w JOIN public.content_versions c USING(version_id)
 WHERE w.version_id=p_target AND w.source_version=p_source AND c.cms_managed AND c.status='draft' AND c.published_at IS NULL)
 THEN RAISE EXCEPTION 'COPY-TARGET: isolated CMS draft and source required'; END IF;
 IF EXISTS(SELECT 1 FROM cms_private.lineage WHERE version_id=p_target) THEN
 RAISE EXCEPTION 'COPY-TARGET: destination already copied'; END IF;
 -- Refuse uncatalogued FK relationships instead of silently losing extensions.
 IF EXISTS(SELECT 1 FROM pg_constraint c JOIN pg_class r ON r.oid=c.conrelid
 JOIN pg_namespace n ON n.oid=r.relnamespace
 WHERE c.contype='f' AND c.confrelid=ANY(
 ARRAY['public.content_versions'::regclass] || ARRAY(SELECT ('public.'||x)::regclass FROM unnest(tables) x))
 AND NOT (n.nspname='cms_private' AND r.relname IN ('workspaces','lineage','receipts','choice_order','publications','publication_permits','numerical_associations','association_revisions','numerical_operations','numerical_effects','maintenance_capabilities'))
 AND NOT (n.nspname='public' AND r.relname=ANY(tables||ARRAY[
 'playthroughs','player_responses','playthrough_expenses','group_sessions','game_data_refresh_runs',
 'group_participants','group_session_questions','group_votes','group_job_votes','group_employment_votes']))
 AND NOT (n.nspname='group_private' AND r.relname IN ('bill_occurrences','bill_votes'))) THEN
 RAISE EXCEPTION 'COPY-EXTENSION: unreviewed content relationship'; END IF;
 FOREACH t IN ARRAY tables LOOP
  IF jsonb_typeof(snapshot->t) IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'COPY-SNAPSHOT: missing table %',t; END IF;
  EXECUTE format('SELECT EXISTS(SELECT 1 FROM public.%I WHERE version_id=$1)',t) INTO occupied USING p_target;
  IF occupied THEN RAISE EXCEPTION 'COPY-TARGET: destination is not empty'; END IF;
 END LOOP;
 FOREACH t IN ARRAY ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects'] LOOP
  key:=CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'statistics' THEN 'statistic_id' ELSE 'support_effect_id' END;
  INSERT INTO cms_private.lineage SELECT v,t,(r->>key)::uuid,gen_random_uuid() FROM jsonb_array_elements(snapshot->t) r;
 END LOOP;
 FOREACH t IN ARRAY tables LOOP
  SELECT string_agg(quote_ident(attname),',' ORDER BY attnum) INTO cols FROM pg_attribute WHERE attrelid=('public.'||t)::regclass AND attnum>0 AND NOT attisdropped AND attgenerated='';
  FOR item IN SELECT value FROM jsonb_array_elements(snapshot->t) LOOP
   item:=jsonb_set(item,'{version_id}',to_jsonb(v));
   -- Remap owned primary IDs and every FK into copied content, retaining shared references.
   FOR field IN SELECT a.attname AS column_name, rt.relname AS target
    FROM pg_constraint c JOIN pg_class rt ON rt.oid=c.confrelid
    JOIN pg_attribute a ON a.attrelid=c.conrelid AND a.attnum=c.conkey[1]
    WHERE c.conrelid=('public.'||t)::regclass AND c.contype='f' AND cardinality(c.conkey)=1
      AND rt.relname=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects'])
    UNION SELECT CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'statistics' THEN 'statistic_id' WHEN 'cac_support_effects' THEN 'support_effect_id' END,t
    WHERE t=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects']) LOOP
     IF item->>field.column_name IS NOT NULL THEN
      SELECT draft_id INTO mapped FROM cms_private.lineage WHERE version_id=v AND table_name=field.target AND source_id=(item->>field.column_name)::uuid;
      IF NOT FOUND THEN RAISE EXCEPTION 'Cross-edition dependency in %.%',t,field.column_name; END IF;
      item:=jsonb_set(item,ARRAY[field.column_name],to_jsonb(mapped));
     END IF;
   END LOOP;
   EXECUTE format('INSERT INTO public.%I (%s) SELECT %s FROM jsonb_populate_record(NULL::public.%I,$1)',t,cols,cols,t) USING item;
  END LOOP;
 END LOOP;
END $copy$;
REVOKE ALL ON FUNCTION cms_private.copy_content_graph(uuid,uuid,jsonb) FROM PUBLIC,anon,authenticated,service_role;
DO $extract$
DECLARE definition text; original constant text := $original$ FOREACH t IN ARRAY ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects'] LOOP
  key:=CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'statistics' THEN 'statistic_id' ELSE 'support_effect_id' END;
  INSERT INTO cms_private.lineage SELECT v,t,(r->>key)::uuid,gen_random_uuid() FROM jsonb_array_elements(snapshot->t) r;
 END LOOP;
 FOREACH t IN ARRAY tables LOOP
  SELECT string_agg(quote_ident(attname),',' ORDER BY attnum) INTO cols FROM pg_attribute WHERE attrelid=('public.'||t)::regclass AND attnum>0 AND NOT attisdropped AND attgenerated='';
  FOR item IN SELECT value FROM jsonb_array_elements(snapshot->t) LOOP
   item:=jsonb_set(item,'{version_id}',to_jsonb(v));
   -- Remap owned primary IDs and every FK into copied content, retaining shared references.
   FOR field IN SELECT a.attname AS column_name, rt.relname AS target
    FROM pg_constraint c JOIN pg_class rt ON rt.oid=c.confrelid
    JOIN pg_attribute a ON a.attrelid=c.conrelid AND a.attnum=c.conkey[1]
    WHERE c.conrelid=('public.'||t)::regclass AND c.contype='f' AND cardinality(c.conkey)=1
      AND rt.relname=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects'])
    UNION SELECT CASE t WHEN 'jobs' THEN 'job_id' WHEN 'personas' THEN 'persona_id' WHEN 'scenarios' THEN 'scenario_id' WHEN 'choices' THEN 'choice_id' WHEN 'persona_expenses' THEN 'expense_id' WHEN 'statistics' THEN 'statistic_id' WHEN 'cac_support_effects' THEN 'support_effect_id' END,t
    WHERE t=ANY(ARRAY['jobs','personas','scenarios','choices','persona_expenses','statistics','cac_support_effects']) LOOP
     IF item->>field.column_name IS NOT NULL THEN
      SELECT draft_id INTO mapped FROM cms_private.lineage WHERE version_id=v AND table_name=field.target AND source_id=(item->>field.column_name)::uuid;
      IF NOT FOUND THEN RAISE EXCEPTION 'Cross-edition dependency in %.%',t,field.column_name; END IF;
      item:=jsonb_set(item,ARRAY[field.column_name],to_jsonb(mapped));
     END IF;
   END LOOP;
   EXECUTE format('INSERT INTO public.%I (%s) SELECT %s FROM jsonb_populate_record(NULL::public.%I,$1)',t,cols,cols,t) USING item;
  END LOOP;
 END LOOP;
$original$;
BEGIN
 definition:=pg_get_functiondef('public.cms_create_draft(uuid,text,uuid)'::regprocedure);
 IF position(original IN definition)=0 THEN RAISE EXCEPTION 'COPY-EXTRACTION: existing draft copier differs; review required'; END IF;
 EXECUTE replace(definition,original,' PERFORM cms_private.copy_content_graph(p_source,v,snapshot);');
END $extract$;
COMMIT;
