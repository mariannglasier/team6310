-- Rollback-only verification for public.get_published_cac_facts
-- (20261206090000_public_cac_facts.sql). Run in the same disposable database as the other CAC suites,
-- after the edition-facts, registry-mirror, write-guard and remove-year migrations. Run as the owner of
-- public.content_versions: publishing the synthetic draft briefly disables the version guard.
\set ON_ERROR_STOP on
BEGIN;
SELECT set_config('cac.fixture_id','cac-published-facts',true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',(SELECT user_id FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1),'role','authenticated','is_anonymous',false)::text,true);
SELECT set_config('request.jwt.claim.sub',(SELECT user_id::text FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1),true);

DO $$
DECLARE
  actor uuid := auth.uid();
  source uuid := gen_random_uuid(); source_s uuid := gen_random_uuid(); cat uuid;
  draft uuid; later uuid; rev integer; year_b integer; families integer; fact record; got record;
BEGIN
  SELECT category_id INTO cat FROM public.categories LIMIT 1;
  SELECT f.service_key, f.fact_key, f.reporting_year, f.value INTO fact
    FROM public.cac_service_facts f WHERE f.unit = 'Number' ORDER BY f.service_key, f.fact_key LIMIT 1;
  year_b := (SELECT max(reporting_year) + 1 FROM public.cac_service_facts);
  families := (SELECT count(DISTINCT (service_key, fact_key)) FROM public.cac_service_facts);

  -- Shape and grants: six columns, anonymous visitors may read, nobody else gains table access.
  ASSERT (SELECT array_agg(a ORDER BY o) FROM unnest(
    (SELECT proargnames FROM pg_proc WHERE oid = 'public.get_published_cac_facts()'::regprocedure)) WITH ORDINALITY t(a, o))
    = ARRAY['service_key','fact_key','fact_title','reporting_year','value','unit'], 'Only the six public columns are returned';
  ASSERT has_function_privilege('anon','public.get_published_cac_facts()','EXECUTE');
  ASSERT has_function_privilege('authenticated','public.get_published_cac_facts()','EXECUTE');
  ASSERT NOT has_table_privilege('anon','public.cac_edition_facts','SELECT');

  -- A newest published edition with no CAC rows of its own reads the registry.
  INSERT INTO public.content_versions(version_id,version_number,status,created_by) VALUES(source,1,'draft',actor);
  INSERT INTO public.scenarios(scenario_id,version_id,title,description,category_id,schedule_type,default_day) VALUES(source_s,source,'Public facts source','Description',cat,'non_scheduled',NULL);
  INSERT INTO public.scenario_fact_copy(scenario_id,version_id,fact_role,semantic_key,display_text,source_url,reporting_period,evidence,copy_kind,verified)
    VALUES(source_s,source,'general','g','General','https://example.org','2025','{}','fact',true);
  UPDATE public.content_versions SET status='published', published_at=now() + interval '1 day' WHERE version_id=source;
  ASSERT (SELECT count(*) FROM public.get_published_cac_facts()) = families, 'Registry fallback returns one row per statistic';
  SELECT * INTO got FROM public.get_published_cac_facts() g WHERE g.service_key = fact.service_key AND g.fact_key = fact.fact_key;
  ASSERT got.value = (SELECT f.value FROM public.cac_service_facts f WHERE f.service_key = fact.service_key AND f.fact_key = fact.fact_key ORDER BY f.reporting_year DESC LIMIT 1), 'Registry value returned';

  -- A draft's edit is not visible until it is published.
  draft := public.cms_create_draft(source,'Public facts draft',gen_random_uuid());
  SELECT revision INTO rev FROM cms_private.workspaces WHERE version_id = draft;
  PERFORM public.cms_set_cac_facts(draft, rev, gen_random_uuid(), year_b,
    jsonb_build_array(jsonb_build_object('service_key',fact.service_key,'fact_key',fact.fact_key,'value','9999')));
  ASSERT NOT EXISTS (SELECT 1 FROM public.get_published_cac_facts() WHERE value = 9999), 'Draft values are not public';

  -- Once published as the newest edition (owner-only fixture), its own rows are returned, newest year per statistic.
  EXECUTE 'ALTER TABLE public.content_versions DISABLE TRIGGER cms_version_guard';
  UPDATE public.content_versions SET status='published', published_at=now() + interval '2 days' WHERE version_id=draft;
  EXECUTE 'ALTER TABLE public.content_versions ENABLE TRIGGER cms_version_guard';
  ASSERT (SELECT count(*) FROM public.get_published_cac_facts()) = families, 'Still one row per statistic';
  SELECT * INTO got FROM public.get_published_cac_facts() g WHERE g.service_key = fact.service_key AND g.fact_key = fact.fact_key;
  ASSERT got.value = 9999 AND got.reporting_year = year_b, 'Published edit with its newest year is returned';
  ASSERT NOT EXISTS (SELECT 1 FROM public.get_published_cac_facts() g WHERE g.reporting_year = year_b
    AND (g.service_key, g.fact_key) <> (fact.service_key, fact.fact_key)), 'Statistics left blank keep their previous year';

  -- A later draft does not replace the published values.
  later := public.cms_create_draft(draft,'Later draft',gen_random_uuid());
  SELECT revision INTO rev FROM cms_private.workspaces WHERE version_id = later;
  PERFORM public.cms_set_cac_facts(later, rev, gen_random_uuid(), year_b,
    jsonb_build_array(jsonb_build_object('service_key',fact.service_key,'fact_key',fact.fact_key,'value','1234')));
  SELECT * INTO got FROM public.get_published_cac_facts() g WHERE g.service_key = fact.service_key AND g.fact_key = fact.fact_key;
  ASSERT got.value = 9999, 'Newer draft is ignored';
  RAISE NOTICE 'Published CAC facts: shape, grants, registry fallback, draft isolation, newest edition and newest year passed';
END $$;

-- An anonymous visitor reads the same rows through the function but not the table.
SET LOCAL ROLE anon;
DO $$
BEGIN
  ASSERT (SELECT count(*) FROM public.get_published_cac_facts() WHERE value = 9999) = 1, 'Anonymous visitors see the published value';
  BEGIN PERFORM 1 FROM public.cac_edition_facts LIMIT 1; RAISE EXCEPTION 'Table readable by anon';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  RAISE NOTICE 'Anonymous read through the function passed; direct table read denied';
END $$;
ROLLBACK;
