-- Rollback-only verification for public.cms_remove_cac_fact_year
-- (20261206080000_cac_remove_fact_year.sql). Run in the same disposable database as the other CAC suites,
-- after the edition-facts, registry-mirror and write-guard migrations.
\set ON_ERROR_STOP on
BEGIN;
SELECT set_config('cac.fixture_id','cac-remove-fact-year',true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',(SELECT user_id FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1),'role','authenticated','is_anonymous',false)::text,true);
SELECT set_config('request.jwt.claim.sub',(SELECT user_id::text FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1),true);

DO $$
DECLARE
  actor uuid := auth.uid();
  source uuid := gen_random_uuid(); source_s uuid := gen_random_uuid(); cat uuid;
  draft uuid; rev integer; year_b integer; base_count integer; registry_before integer; res jsonb; fact record; preview text;
  registry_2026 integer;
BEGIN
  SELECT category_id INTO cat FROM public.categories LIMIT 1;
  SELECT f.service_key, f.fact_key, f.reporting_year, f.value INTO fact
    FROM public.cac_service_facts f WHERE f.reporting_year = 2025 AND f.unit = 'Dollars' ORDER BY f.service_key, f.fact_key LIMIT 1;
  year_b := extract(year FROM now())::integer;
  IF year_b <= fact.reporting_year THEN year_b := fact.reporting_year + 1; END IF;
  registry_before := (SELECT count(*) FROM public.cac_service_facts);
  registry_2026 := (SELECT count(*) FROM public.cac_service_facts WHERE reporting_year = 2026);

  INSERT INTO public.content_versions(version_id,version_number,status,created_by) VALUES(source,1,'draft',actor);
  INSERT INTO public.scenarios(scenario_id,version_id,title,description,category_id,schedule_type,default_day) VALUES(source_s,source,'Remove year source','Description',cat,'non_scheduled',NULL);
  INSERT INTO public.scenario_fact_copy(scenario_id,version_id,fact_role,semantic_key,display_text,source_url,reporting_period,evidence,copy_kind,verified)
    VALUES(source_s,source,'general','g','General','https://example.org','2025','{}','fact',true);
  UPDATE public.content_versions SET status='published', published_at=now() WHERE version_id=source;
  draft := public.cms_create_draft(source,'Remove year draft',gen_random_uuid());
  SELECT revision INTO rev FROM cms_private.workspaces WHERE version_id = draft;

  -- Set up a 2026 year in the draft (the first edit stores the complete set).
  PERFORM public.cms_set_cac_facts(draft, rev, gen_random_uuid(), year_b,
    jsonb_build_array(jsonb_build_object('service_key',fact.service_key,'fact_key',fact.fact_key,'value','9999')));
  SELECT revision INTO rev FROM cms_private.workspaces WHERE version_id = draft;
  base_count := (SELECT count(*) FROM public.cac_edition_facts WHERE version_id = draft);
  ASSERT (SELECT count(*) FROM public.cac_edition_facts WHERE version_id = draft AND reporting_year = year_b) >= 1, 'Test year is stored in the draft';

  -- Deny: stale revision, a year with no facts, a published edition, and a missing request.
  BEGIN PERFORM public.cms_remove_cac_fact_year(draft, rev - 1, gen_random_uuid(), year_b); RAISE EXCEPTION 'Stale revision accepted';
  EXCEPTION WHEN sqlstate '40001' THEN NULL; END;
  BEGIN PERFORM public.cms_remove_cac_fact_year(draft, rev, gen_random_uuid(), 1999); RAISE EXCEPTION 'Out-of-range year accepted';
  EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Enter a reporting year%', SQLERRM; END;
  BEGIN PERFORM public.cms_remove_cac_fact_year(draft, rev, gen_random_uuid(), 2001); RAISE EXCEPTION 'Missing year accepted';
  EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'No CAC facts are stored%', SQLERRM; END;
  BEGIN PERFORM public.cms_remove_cac_fact_year(draft, rev, NULL, year_b); RAISE EXCEPTION 'Missing request accepted';
  EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Request ID required%', SQLERRM; END;
  BEGIN PERFORM public.cms_remove_cac_fact_year(source, 0, gen_random_uuid(), year_b); RAISE EXCEPTION 'Published edition changed';
  EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Editable CMS draft required%', SQLERRM; END;
  ASSERT (SELECT count(*) FROM public.cac_edition_facts WHERE version_id = draft) = base_count, 'Denied calls change nothing';

  -- Allow: remove the year; the draft keeps its other years and bumps its revision.
  res := public.cms_remove_cac_fact_year(draft, rev, gen_random_uuid(), year_b);
  ASSERT (res->>'removed')::integer >= 1, 'Rows removed: ' || (res->>'removed');
  ASSERT (res->>'revision')::integer = rev + 1, 'Revision bumped';
  ASSERT NOT EXISTS (SELECT 1 FROM public.cac_edition_facts WHERE version_id = draft AND reporting_year = year_b), 'The year is gone from the draft';
  ASSERT (SELECT count(*) FROM public.cac_edition_facts WHERE version_id = draft AND reporting_year = fact.reporting_year) = (SELECT count(*) FROM public.cac_service_facts WHERE reporting_year = fact.reporting_year), 'Other years are untouched';

  -- Stale retry after success is refused, not applied twice.
  BEGIN PERFORM public.cms_remove_cac_fact_year(draft, rev, gen_random_uuid(), year_b); RAISE EXCEPTION 'Stale retry accepted';
  EXCEPTION WHEN sqlstate '40001' THEN NULL; END;

  -- A connected fact renders from the latest remaining year.
  preview := public.cms_preview_fact_template(jsonb_build_object('kind','cac','service_key',fact.service_key,'fact_key',fact.fact_key), '{value}', draft);
  ASSERT preview IS NOT NULL AND preview <> '' AND position(year_b::text IN preview) = 0 AND preview <> '9999',
    'Preview renders from the remaining year: ' || coalesce(preview, 'null');

  -- Publication does not delete registry rows, so the shared table keeps its rows until a reviewed step.
  ASSERT (SELECT count(*) FROM public.cac_service_facts) = registry_before, 'Removing a year does not touch the registry';
  ASSERT (SELECT count(*) FROM public.cac_service_facts WHERE reporting_year = 2026) = registry_2026, 'Registry 2026 rows unchanged by the draft';

  -- Client roles cannot call it directly without the grant.
  ASSERT has_function_privilege('authenticated','public.cms_remove_cac_fact_year(uuid,integer,uuid,integer)','EXECUTE');
  ASSERT NOT has_function_privilege('anon','public.cms_remove_cac_fact_year(uuid,integer,uuid,integer)','EXECUTE');
  ASSERT NOT has_function_privilege('service_role','public.cms_remove_cac_fact_year(uuid,integer,uuid,integer)','EXECUTE');
  RAISE NOTICE 'CAC fact year removal: staff allow, stale/invalid/published/no-request denials, idempotent refusal, latest-year rendering and registry isolation passed';
END $$;
ROLLBACK;
