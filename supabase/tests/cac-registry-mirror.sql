-- Rollback-only verification for the CAC registry mirror (20261206060000_cac_registry_mirror.sql).
-- Run in an owned, disposable database that has the CMS schema, 20261206050000_cac_edition_facts.sql,
-- the mirror migration and 20261206070000_cac_registry_write_guard.sql. The fixture flag lets the test assemble a synthetic published source edition.
\set ON_ERROR_STOP on
BEGIN;
SELECT set_config('cac.fixture_id','cac-registry-mirror',true);
SELECT set_config('request.jwt.claim.sub',(SELECT user_id::text FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1),true);
SELECT set_config('request.jwt.claim.role','authenticated','true');
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',auth.uid(),'role','authenticated','is_anonymous',false)::text,true);

DO $$
DECLARE
  actor uuid := auth.uid();
  source uuid := gen_random_uuid(); source_s uuid := gen_random_uuid(); cat uuid;
  draft uuid; fresh uuid; empty uuid; unpub uuid;
  published timestamptz := now() + interval '1 minute';
  fact record; second record; third record; year_b integer; registry_count integer; changed integer;
  before_digest text; result jsonb; stamp record; entries jsonb;
BEGIN
  SELECT count(*) INTO registry_count FROM public.cac_service_facts;
  ASSERT registry_count > 0 AND NOT EXISTS (SELECT 1 FROM public.cac_service_facts WHERE last_updated_at IS NOT NULL OR last_updated_version_id IS NOT NULL),
    'The registry starts as the original import';
  -- Even the table owner cannot change the registry outside publication.
  BEGIN UPDATE public.cac_service_facts SET value = value + 1; RAISE EXCEPTION 'Direct update accepted';
  EXCEPTION WHEN insufficient_privilege THEN ASSERT SQLERRM LIKE 'CAC statistics change only through the CAC facts tab%', SQLERRM; END;
  BEGIN DELETE FROM public.cac_service_facts; RAISE EXCEPTION 'Direct delete accepted';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN INSERT INTO public.cac_service_facts(service_key, fact_key, fact_title, value, unit, reporting_year)
          SELECT service_key, fact_key || '_x', fact_title, 1, unit, reporting_year FROM public.cac_service_facts LIMIT 1;
        RAISE EXCEPTION 'Direct insert accepted';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN TRUNCATE public.cac_service_facts; RAISE EXCEPTION 'Direct truncate accepted';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  ASSERT (SELECT count(*) FROM public.cac_service_facts) = registry_count, 'Rejected writes changed nothing';
  SELECT category_id INTO cat FROM public.categories LIMIT 1;
  SELECT f.service_key, f.fact_key, f.reporting_year, f.value, f.unit, f.fact_title INTO fact
    FROM public.cac_service_facts f WHERE f.unit = 'Dollars' ORDER BY f.service_key, f.fact_key LIMIT 1;
  SELECT f.service_key, f.fact_key, f.reporting_year, f.value INTO second
    FROM public.cac_service_facts f WHERE (f.service_key, f.fact_key) <> (fact.service_key, fact.fact_key) ORDER BY f.service_key, f.fact_key LIMIT 1;
  SELECT f.service_key, f.fact_key, f.reporting_year, f.value INTO third
    FROM public.cac_service_facts f WHERE (f.service_key, f.fact_key) NOT IN ((fact.service_key, fact.fact_key), (second.service_key, second.fact_key)) ORDER BY f.service_key, f.fact_key LIMIT 1;
  year_b := extract(year FROM now())::integer;
  IF year_b <= fact.reporting_year THEN year_b := fact.reporting_year + 1; END IF;

  INSERT INTO public.content_versions(version_id,version_number,status,created_by) VALUES(source,1,'draft',actor);
  INSERT INTO public.scenarios(scenario_id,version_id,title,description,category_id,schedule_type,default_day) VALUES(source_s,source,'Mirror source','Description',cat,'non_scheduled',NULL);
  INSERT INTO public.scenario_fact_copy(scenario_id,version_id,fact_role,semantic_key,display_text,source_url,reporting_period,evidence,copy_kind,verified)
    VALUES(source_s,source,'general','g','General','https://example.org','2025','{}','fact',true);
  UPDATE public.content_versions SET status='published', published_at=now() WHERE version_id=source;
  draft := public.cms_create_draft(source,'Mirror draft',gen_random_uuid());
  empty := public.cms_create_draft(source,'Mirror draft with no CAC edits',gen_random_uuid());
  fresh := public.cms_create_draft(source,'Mirror baseline reader',gen_random_uuid());
  unpub := public.cms_create_draft(source,'Mirror never published',gen_random_uuid());

  -- Edit one existing value and enter a new year for two other statistics.
  PERFORM public.cms_set_cac_facts(draft,0,gen_random_uuid(),fact.reporting_year,
    jsonb_build_array(jsonb_build_object('service_key',fact.service_key,'fact_key',fact.fact_key,'value','4321.75')));
  PERFORM public.cms_set_cac_facts(draft,1,gen_random_uuid(),year_b,jsonb_build_array(
    jsonb_build_object('service_key',second.service_key,'fact_key',second.fact_key,'value','11'),
    jsonb_build_object('service_key',third.service_key,'fact_key',third.fact_key,'value','22')));
  ASSERT (SELECT count(*) FROM public.cac_edition_facts WHERE version_id = draft) = registry_count + 2;

  -- Nothing reaches the registry before publication, and the mirror refuses unpublished editions.
  ASSERT NOT EXISTS (SELECT 1 FROM public.cac_service_facts WHERE last_updated_at IS NOT NULL), 'Draft saves must not touch the registry';
  BEGIN PERFORM cms_private.mirror_cac_facts(draft, published); RAISE EXCEPTION 'Unpublished edition mirrored';
  EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'CAC facts can be mirrored only%', SQLERRM; END;
  BEGIN PERFORM cms_private.mirror_cac_facts(unpub, published); RAISE EXCEPTION 'Unpublished edition mirrored';
  EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'CAC facts can be mirrored only%', SQLERRM; END;

  -- Publish the edition (owner-only fixture) and mirror at its publication time.
  EXECUTE 'ALTER TABLE public.content_versions DISABLE TRIGGER cms_version_guard';
  UPDATE public.content_versions SET status = 'published', published_at = published WHERE version_id IN (draft, empty);
  EXECUTE 'ALTER TABLE public.content_versions ENABLE TRIGGER cms_version_guard';
  BEGIN PERFORM cms_private.mirror_cac_facts(draft, published + interval '1 second'); RAISE EXCEPTION 'Wrong time accepted';
  EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'CAC facts can be mirrored only%', SQLERRM; END;
  changed := cms_private.mirror_cac_facts(draft, published);
  ASSERT changed = 3, 'Only the edited value and two new-year values change: ' || changed;
  ASSERT (SELECT count(*) = registry_count + 2 FROM public.cac_service_facts), 'New years add rows and nothing is deleted';
  ASSERT (SELECT value = 4321.75 AND last_updated_at = published AND last_updated_version_id = draft
          FROM public.cac_service_facts WHERE service_key = fact.service_key AND fact_key = fact.fact_key AND reporting_year = fact.reporting_year);
  ASSERT (SELECT count(*) = 2 AND bool_and(fact_id IS NOT NULL AND last_updated_at = published AND last_updated_version_id = draft)
          FROM public.cac_service_facts WHERE reporting_year = year_b);
  ASSERT (SELECT unit = fact.unit AND fact_title = fact.fact_title FROM public.cac_service_facts
          WHERE service_key = fact.service_key AND fact_key = fact.fact_key AND reporting_year = fact.reporting_year), 'Title and unit are not rewritten';
  ASSERT (SELECT count(*) = registry_count - 1 FROM public.cac_service_facts WHERE last_updated_at IS NULL), 'Unchanged values keep Original import';
  -- Repeating the mirror is a no-op.
  SELECT md5(string_agg(to_jsonb(f)::text,'' ORDER BY f.fact_id)) INTO before_digest FROM public.cac_service_facts f;
  ASSERT cms_private.mirror_cac_facts(draft, published) = 0, 'Mirror is idempotent';
  ASSERT (SELECT md5(string_agg(to_jsonb(f)::text,'' ORDER BY f.fact_id)) = before_digest FROM public.cac_service_facts f);
  -- An edition with no CAC facts of its own changes nothing.
  ASSERT cms_private.mirror_cac_facts(empty, published) = 0;

  -- Drafts that read the baseline now see the mirrored values and when they changed.
  result := public.cms_read_draft(fresh);
  ASSERT (result->>'cac_facts_baseline')::boolean;
  ASSERT (SELECT (x->>'value')::numeric = 4321.75 AND (x->>'last_updated_at')::timestamptz = published
          FROM jsonb_array_elements(result->'cac_facts') x
          WHERE x->>'service_key' = fact.service_key AND x->>'fact_key' = fact.fact_key AND (x->>'reporting_year')::int = fact.reporting_year);
  ASSERT (SELECT count(*) = 2 FROM jsonb_array_elements(result->'cac_facts') x WHERE (x->>'reporting_year')::int = year_b);
  ASSERT (SELECT bool_and((o->>'year')::int = year_b) FROM jsonb_array_elements(public.cms_cac_fact_options(fresh)) o
          WHERE (o->>'service_key', o->>'fact_key') IN ((second.service_key, second.fact_key), (third.service_key, third.fact_key)));
  -- The first edit in such a draft keeps the stamps it inherited.
  PERFORM public.cms_set_cac_facts(fresh,0,gen_random_uuid(),third.reporting_year,
    jsonb_build_array(jsonb_build_object('service_key',third.service_key,'fact_key',third.fact_key,'value','7')));
  ASSERT (SELECT last_updated_at = published FROM public.cac_edition_facts
          WHERE version_id = fresh AND service_key = fact.service_key AND fact_key = fact.fact_key AND reporting_year = fact.reporting_year), 'Inherited stamp is kept';
  ASSERT (SELECT count(*) FILTER (WHERE last_updated_at = published) = 3 AND count(*) FILTER (WHERE last_updated_at IS NOT NULL AND last_updated_at <> published) = 1
          FROM public.cac_edition_facts WHERE version_id = fresh), 'Three inherited stamps plus the one new edit are stamped';

  -- Publication calls the mirror right after the edition becomes published.
  ASSERT position('mirror_cac_facts(p_version,instant)' IN pg_get_functiondef('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)'::regprocedure))
       > position('SET status=''published''' IN pg_get_functiondef('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)'::regprocedure))
     AND position('SET status=''published''' IN pg_get_functiondef('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)'::regprocedure)) > 0;

  -- Access: only publication can run the mirror, and no client can write the registry.
  ASSERT NOT has_function_privilege('anon','cms_private.mirror_cac_facts(uuid,timestamptz)','EXECUTE');
  ASSERT NOT has_function_privilege('authenticated','cms_private.mirror_cac_facts(uuid,timestamptz)','EXECUTE');
  ASSERT NOT has_function_privilege('service_role','cms_private.mirror_cac_facts(uuid,timestamptz)','EXECUTE');
  ASSERT NOT has_table_privilege('authenticated','public.cac_service_facts','INSERT');
  ASSERT NOT has_table_privilege('authenticated','public.cac_service_facts','UPDATE');
  ASSERT NOT has_table_privilege('anon','public.cac_service_facts','SELECT');
  EXECUTE 'SET LOCAL ROLE authenticated';
  BEGIN UPDATE public.cac_service_facts SET value = 1; RAISE EXCEPTION 'Client registry write accepted';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM cms_private.mirror_cac_facts(draft, published); RAISE EXCEPTION 'Client mirror accepted';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  EXECUTE 'RESET ROLE';
  RAISE NOTICE 'CAC registry mirror: publish-time copy, stamps, no deletes, idempotence, baseline reads, inherited stamps and access checks passed';
END $$;
ROLLBACK;
