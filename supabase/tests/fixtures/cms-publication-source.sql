-- Owner-only fixture assembly in a newly owned native test cluster. Existing
-- published editions are copied, never blanked, edited or temporarily unpublished.
CREATE OR REPLACE FUNCTION pg_temp.publication_source(p_minimal boolean DEFAULT false,p_balance numeric DEFAULT 100)
RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE v uuid; staff uuid; source uuid; report jsonb; t text;
BEGIN
 IF current_setting('cac.fixture_id',true) IS NULL THEN RAISE EXCEPTION 'Owned isolated cluster required'; END IF;
 SELECT user_id INTO STRICT staff FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1;
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',staff,'role','authenticated','is_anonymous',false)::text,true);
 source:=(cms_private.publication_heads()->>'individual')::uuid;
 v:=public.cms_create_draft(source,'Disposable publication fixture',gen_random_uuid());
 IF p_minimal THEN
  DELETE FROM cms_private.lineage WHERE version_id=v AND table_name NOT IN ('jobs','personas');
  FOREACH t IN ARRAY ARRAY['scenario_bill_links','scenario_fact_copy','scenario_library_metadata','scenario_statistics','cac_support_effects','choices','persona_expenses','scenarios','statistics'] LOOP
   EXECUTE format('DELETE FROM public.%I WHERE version_id=$1',t) USING v;
  END LOOP;
 END IF;
 UPDATE public.personas SET general_starting_balance=p_balance WHERE version_id=v;
 report:=public.cms_publication_preflight(v);
 PERFORM public.cms_publish_draft(v,(report->>'revision')::integer,gen_random_uuid(),report->>'validator',report->'heads');
 RETURN v;
END $$;
