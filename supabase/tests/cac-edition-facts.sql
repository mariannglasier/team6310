-- Rollback-only verification for edition-scoped CAC facts (20261206050000_cac_edition_facts.sql).
-- Run in an owned, disposable database that has the hosted CMS schema plus the migration. The
-- fixture flag below lets the test assemble a synthetic published source edition, exactly as
-- supabase/tests/fixtures/cms-publication-source.sql does; nothing here runs against hosted data.
\set ON_ERROR_STOP on
BEGIN;
SELECT set_config('cac.fixture_id','cac-edition-facts',true);
SELECT set_config('request.jwt.claim.sub',(SELECT user_id::text FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1),true);
SELECT set_config('request.jwt.claim.role','authenticated',true);
SELECT set_config('request.jwt.claims',jsonb_build_object('sub',auth.uid(),'role','authenticated','is_anonymous',false)::text,true);

DO $$
DECLARE
  actor uuid := auth.uid();
  source uuid := gen_random_uuid(); source_s uuid := gen_random_uuid(); cat uuid;
  draft uuid; other uuid; later uuid; sid uuid; req uuid;
  result jsonb; rev integer; fact record; legacy record; options jsonb;
  baseline_digest text; baseline_count integer; year_a integer; year_b integer;
  svc text; fct text; unit_text text; before_value numeric; resolved jsonb;
BEGIN
  SELECT count(*), md5(string_agg(to_jsonb(f)::text, '' ORDER BY f.fact_id)) INTO baseline_count, baseline_digest FROM public.cac_service_facts f;
  ASSERT baseline_count > 0, 'The shared CAC registry must be present';
  SELECT category_id INTO cat FROM public.categories LIMIT 1;
  -- Pick one dollar fact with a known latest year as the main subject.
  SELECT f.service_key, f.fact_key, f.unit, f.reporting_year, f.value INTO fact
  FROM public.cac_service_facts f WHERE f.unit = 'Dollars' ORDER BY f.reporting_year DESC, f.service_key, f.fact_key LIMIT 1;
  svc := fact.service_key; fct := fact.fact_key; unit_text := fact.unit; year_a := fact.reporting_year; before_value := fact.value;
  SELECT * INTO legacy FROM public.cac_service_facts WHERE service_key = svc AND fact_key = fct AND reporting_year = year_a;

  -- Synthetic published source edition with one scenario whose CAC fact is legacy-pinned.
  INSERT INTO public.content_versions(version_id,version_number,status,created_by) VALUES(source,1,'draft',actor);
  INSERT INTO public.scenarios(scenario_id,version_id,title,description,category_id,schedule_type,default_day)
    VALUES(source_s,source,'CAC fact source','Description',cat,'non_scheduled',NULL);
  INSERT INTO public.scenario_fact_copy(scenario_id,version_id,fact_role,semantic_key,display_text,source_url,reporting_period,evidence,copy_kind,verified,fact_source,text_template)
    VALUES(source_s,source,'general','g','General fact','https://example.org','2025','{}','fact',true,NULL,NULL),
          (source_s,source,'cac','c','Pinned CAC text','https://www.ourcac.org/','2025','{}','fact',true,
           jsonb_build_object('kind','cac','id',legacy.fact_id), 'CAC reported {value} {unit} in {period}.');
  UPDATE public.content_versions SET status='published', published_at=now() WHERE version_id=source;

  draft := public.cms_create_draft(source,'CAC facts draft',gen_random_uuid());
  other := public.cms_create_draft(source,'Second isolated draft',gen_random_uuid());
  ASSERT (SELECT revision = 0 FROM cms_private.workspaces WHERE version_id = draft);

  -- A new draft reads the shared baseline and stores nothing of its own.
  result := public.cms_read_draft(draft);
  ASSERT (result->>'cac_facts_baseline')::boolean, 'A draft with no CAC edits reads the baseline';
  ASSERT jsonb_array_length(result->'cac_facts') = baseline_count, 'Baseline facts all returned';
  ASSERT jsonb_array_length(result->'cac_services') > 0;
  ASSERT NOT EXISTS (SELECT 1 FROM jsonb_array_elements(result->'cac_facts') x WHERE x->>'last_updated_at' IS NOT NULL);
  ASSERT NOT EXISTS (SELECT 1 FROM public.cac_edition_facts WHERE version_id IN (draft, other));
  ASSERT result ? 'workspace' AND result ? 'scenarios', 'Existing draft payload is preserved';

  -- Staff are the only role that can write; table and RPC are closed to clients.
  ASSERT NOT has_function_privilege('anon','public.cms_set_cac_facts(uuid,integer,uuid,integer,jsonb)','EXECUTE');
  ASSERT has_function_privilege('authenticated','public.cms_set_cac_facts(uuid,integer,uuid,integer,jsonb)','EXECUTE');
  ASSERT NOT has_function_privilege('anon','public.cms_cac_fact_options(uuid)','EXECUTE');
  ASSERT NOT has_function_privilege('anon','public.cms_preview_fact_template(jsonb,text,uuid)','EXECUTE');
  ASSERT NOT has_function_privilege('authenticated','public.cms_read_draft_before_cac_facts(uuid)','EXECUTE');
  ASSERT NOT has_function_privilege('authenticated','cms_private.cac_facts(uuid)','EXECUTE');
  ASSERT NOT has_table_privilege('authenticated','public.cac_edition_facts','SELECT');
  ASSERT NOT has_table_privilege('authenticated','public.cac_edition_facts','INSERT');
  ASSERT NOT has_table_privilege('anon','public.cac_edition_facts','SELECT');
  ASSERT (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.cac_edition_facts'::regclass);

  EXECUTE 'SET LOCAL ROLE authenticated';
  BEGIN PERFORM 1 FROM public.cac_edition_facts; RAISE EXCEPTION 'Direct read accepted';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN INSERT INTO public.cac_edition_facts(version_id,service_key,fact_key,fact_title,reporting_year,value,unit) VALUES(draft,svc,fct,'x',2026,1,'Dollars'); RAISE EXCEPTION 'Direct write accepted';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  EXECUTE 'RESET ROLE';

  -- Edit one existing statistic for its current year.
  req := gen_random_uuid();
  result := public.cms_set_cac_facts(draft,0,req,year_a,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','12345.50')));
  ASSERT (result->>'changed')::int = 1 AND (result->>'updated')::int = 1 AND (result->>'added')::int = 0 AND (result->>'revision')::int = 1, result::text;
  ASSERT (SELECT count(*) = baseline_count FROM public.cac_edition_facts WHERE version_id = draft), 'First edit stores the full set';
  ASSERT (SELECT value = 12345.50 AND last_updated_at IS NOT NULL AND last_updated_by = actor FROM public.cac_edition_facts
          WHERE version_id = draft AND service_key = svc AND fact_key = fct AND reporting_year = year_a);
  ASSERT (SELECT count(*) = 1 FROM public.cac_edition_facts WHERE version_id = draft AND last_updated_at IS NOT NULL), 'Only the edited row is stamped';
  ASSERT (SELECT revision = 1 FROM cms_private.workspaces WHERE version_id = draft);
  ASSERT NOT (public.cms_read_draft(draft)->>'cac_facts_baseline')::boolean;
  -- The shared registry is never written by the CMS.
  ASSERT (SELECT md5(string_agg(to_jsonb(f)::text, '' ORDER BY f.fact_id)) = baseline_digest FROM public.cac_service_facts f);
  -- Other drafts stay isolated.
  ASSERT NOT EXISTS (SELECT 1 FROM public.cac_edition_facts WHERE version_id = other);
  ASSERT (public.cms_read_draft(other)->>'cac_facts_baseline')::boolean;

  -- Re-entering identical values is a no-op that does not advance the draft.
  result := public.cms_set_cac_facts(draft,1,gen_random_uuid(),year_a,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value',12345.5)));
  ASSERT (result->>'changed')::int = 0 AND (result->>'revision')::int = 1, result::text;
  -- A stale revision requires reload and changes nothing.
  BEGIN PERFORM public.cms_set_cac_facts(draft,0,gen_random_uuid(),year_a,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','1')));
    RAISE EXCEPTION 'Stale accepted'; EXCEPTION WHEN serialization_failure THEN NULL; END;
  ASSERT (SELECT value = 12345.50 FROM public.cac_edition_facts WHERE version_id = draft AND service_key = svc AND fact_key = fct AND reporting_year = year_a);

  -- Enter a whole new year for a subset of the facts.
  year_b := extract(year FROM now())::integer;
  IF year_b <= year_a THEN year_b := year_a + 1; END IF;
  SELECT jsonb_agg(jsonb_build_object('service_key',x.service_key,'fact_key',x.fact_key,'value',(x.value*2)::text)) INTO options
  FROM (SELECT DISTINCT ON (service_key,fact_key) service_key,fact_key,value FROM public.cac_service_facts
        WHERE NOT (service_key = svc AND fact_key = fct)
        ORDER BY service_key,fact_key,reporting_year DESC LIMIT 2) x;
  options := options || jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','9999'));
  result := public.cms_set_cac_facts(draft,1,gen_random_uuid(),year_b,options);
  ASSERT (result->>'added')::int = 3 AND (result->>'updated')::int = 0 AND (result->>'revision')::int = 2, result::text;
  ASSERT (SELECT count(*) = baseline_count + 3 FROM public.cac_edition_facts WHERE version_id = draft);
  options := public.cms_cac_fact_options(draft);
  ASSERT jsonb_array_length(options) = (SELECT count(DISTINCT (service_key,fact_key)) FROM public.cac_service_facts);
  ASSERT (SELECT bool_and((o->>'year')::int = year_b) FROM jsonb_array_elements(options) o
          JOIN public.cac_edition_facts e ON e.version_id = draft AND e.reporting_year = year_b
           AND e.service_key = o->>'service_key' AND e.fact_key = o->>'fact_key'), 'Edited families follow the new year';
  ASSERT (SELECT count(*) = jsonb_array_length(options) - 3 FROM jsonb_array_elements(options) o WHERE (o->>'year')::int < year_b),
         'Facts not entered for the new year keep their previous latest year';
  -- Options on a baseline draft still work and are staff-only.
  ASSERT jsonb_array_length(public.cms_cac_fact_options(other)) = jsonb_array_length(options);

  -- Invalid input is rejected without side effects.
  rev := (SELECT revision FROM cms_private.workspaces WHERE version_id = draft);
  baseline_count := (SELECT count(*) FROM public.cac_edition_facts WHERE version_id = draft);
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,'[]'); RAISE EXCEPTION 'Empty accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM = 'Enter between 1 and 500 CAC facts.', SQLERRM; END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,'{}'); RAISE EXCEPTION 'Non-array accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM = 'Enter between 1 and 500 CAC facts.', SQLERRM; END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),1999,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','1'))); RAISE EXCEPTION 'Old year accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Enter a reporting year%', SQLERRM; END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),NULL,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','1'))); RAISE EXCEPTION 'Null year accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Enter a reporting year%', SQLERRM; END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),extract(year FROM now())::int + 2,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','1'))); RAISE EXCEPTION 'Far-future year accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Enter a reporting year%', SQLERRM; END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key','not_a_fact','value','1'))); RAISE EXCEPTION 'Unknown fact accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Unknown CAC fact%', SQLERRM; END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,jsonb_build_array(jsonb_build_object('service_key','not_a_service','fact_key',fct,'value','1'))); RAISE EXCEPTION 'Unknown service accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Unknown CAC fact%', SQLERRM; END;
  DECLARE bad text; BEGIN
    FOREACH bad IN ARRAY ARRAY['-1','abc','1e3','1.1234567','','1,000','NaN',' 5','1000000000000','12345678901234'] LOOP
      BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value',bad)));
        RAISE EXCEPTION 'Bad value accepted: %', bad;
      EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'CAC values must be%' OR SQLERRM LIKE 'Each CAC fact needs%', bad || ': ' || SQLERRM; END;
    END LOOP;
  END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value',true))); RAISE EXCEPTION 'Boolean accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Each CAC fact needs%', SQLERRM; END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','1','extra','x'))); RAISE EXCEPTION 'Extra field accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Each CAC fact needs%', SQLERRM; END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct))); RAISE EXCEPTION 'Missing value accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Each CAC fact needs%', SQLERRM; END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','1'),jsonb_build_object('service_key',svc,'fact_key',fct,'value','2'))); RAISE EXCEPTION 'Duplicate accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM = 'Each CAC fact can be entered only once.', SQLERRM; END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,(SELECT jsonb_agg(jsonb_build_object('service_key',svc,'fact_key',fct||g,'value','1')) FROM generate_series(1,501) g)); RAISE EXCEPTION 'Oversized accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM = 'Enter between 1 and 500 CAC facts.', SQLERRM; END;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,NULL,year_b,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','1'))); RAISE EXCEPTION 'Null request accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM = 'Request ID required', SQLERRM; END;
  -- One bad entry among good ones rolls the whole save back.
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,jsonb_build_array(
      jsonb_build_object('service_key',svc,'fact_key',fct,'value','777'),jsonb_build_object('service_key',svc,'fact_key','not_a_fact','value','1')));
    RAISE EXCEPTION 'Partial save accepted'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'Unknown CAC fact%', SQLERRM; END;
  ASSERT (SELECT revision = rev FROM cms_private.workspaces WHERE version_id = draft), 'Failed saves leave the revision alone';
  ASSERT (SELECT count(*) = baseline_count FROM public.cac_edition_facts WHERE version_id = draft);
  ASSERT NOT EXISTS (SELECT 1 FROM public.cac_edition_facts WHERE version_id = draft AND service_key = svc AND fact_key = fct AND reporting_year = year_b AND value = 777);

  -- Authorization: revoked staff, non-staff and anonymous sessions are denied.
  UPDATE public.cac_staff SET active = false WHERE user_id = actor;
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','1'))); RAISE EXCEPTION 'Revoked staff accepted'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.cms_cac_fact_options(draft); RAISE EXCEPTION 'Revoked staff read options'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.cms_read_draft(draft); RAISE EXCEPTION 'Revoked staff read draft'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  UPDATE public.cac_staff SET active = true WHERE user_id = actor;
  PERFORM set_config('request.jwt.claim.sub',gen_random_uuid()::text,true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',auth.uid(),'role','authenticated','is_anonymous',false)::text,true);
  BEGIN PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','1'))); RAISE EXCEPTION 'Non-staff accepted'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.cms_cac_fact_options(draft); RAISE EXCEPTION 'Non-staff read options'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.cms_preview_fact_template(jsonb_build_object('kind','cac','service_key',svc,'fact_key',fct),'{display_value}',draft); RAISE EXCEPTION 'Non-staff preview'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  PERFORM set_config('request.jwt.claim.sub',(SELECT user_id::text FROM public.cac_staff WHERE user_id = actor),true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',actor,'role','authenticated','is_anonymous',false)::text,true);

  -- Connected facts: the family source follows the latest year held by the edition.
  rev := (SELECT revision FROM cms_private.workspaces WHERE version_id = draft);
  sid := (SELECT scenario_id FROM public.scenarios WHERE version_id = draft AND title = 'CAC fact source');
  ASSERT sid IS NOT NULL;
  resolved := public.cms_preview_fact_template(jsonb_build_object('kind','cac','service_key',svc,'fact_key',fct),
    'In {period}, CAC reported {display_value} ({value} {unit}).', draft);
  ASSERT resolved->>'reporting_period' = year_b::text, resolved::text;
  ASSERT resolved->>'display_text' LIKE 'In ' || year_b || ', CAC reported $%', resolved::text;
  -- The same family on the baseline draft resolves to the registry's latest year.
  resolved := public.cms_preview_fact_template(jsonb_build_object('kind','cac','service_key',svc,'fact_key',fct),'{period} {value}',other);
  ASSERT resolved->>'reporting_period' = year_a::text AND resolved->>'display_text' = year_a || ' ' || before_value::text, resolved::text;
  -- A preview without an edition falls back to the registry.
  resolved := public.cms_preview_fact_template(jsonb_build_object('kind','cac','service_key',svc,'fact_key',fct),'{period}',NULL);
  ASSERT resolved->>'reporting_period' = year_a::text, resolved::text;
  -- Unknown families cannot be previewed or saved as a connection.
  ASSERT public.cms_preview_fact_template(jsonb_build_object('kind','cac','service_key',svc,'fact_key','not_a_fact'),'{value}',draft) IS NULL;
  BEGIN PERFORM public.cms_preview_fact_template(jsonb_build_object('kind','cac','service_key',svc,'fact_key',fct),'{bogus}',draft); RAISE EXCEPTION 'Unknown token accepted'; EXCEPTION WHEN raise_exception THEN NULL; END;
  BEGIN PERFORM public.cms_preview_fact_template(jsonb_build_object('kind','cac','service_key',svc,'fact_key',fct,'id',gen_random_uuid()),'{value}',draft); RAISE EXCEPTION 'Mixed source accepted'; EXCEPTION WHEN raise_exception THEN NULL; END;
  BEGIN PERFORM public.cms_preview_fact_template(jsonb_build_object('kind','cac','service_key',svc),'{value}',draft); RAISE EXCEPTION 'Partial source accepted'; EXCEPTION WHEN raise_exception THEN NULL; END;

  -- Saving a connection through the existing editor path, then publish-time rendering.
  PERFORM public.cms_save_scenario_content(draft,rev,gen_random_uuid(),sid,'CAC fact source','Description',cat,NULL,'non_scheduled',NULL,'[]',
    jsonb_build_array(
      jsonb_build_object('original_role','general','fact_role','general','display_text','General fact','source_url','https://example.org','reporting_period','2025','copy_kind','fact'),
      jsonb_build_object('original_role','cac','fact_role','cac','display_text','','source_url','https://www.ourcac.org/','copy_kind','fact',
        'fact_source',jsonb_build_object('kind','cac','service_key',svc,'fact_key',fct),
        'text_template','In {period}, CAC reported {display_value}.')));
  PERFORM cms_private.apply_fact_templates(draft,false);
  ASSERT (SELECT reporting_period = year_b::text AND display_text LIKE 'In ' || year_b || ', CAC reported $%' AND NOT display_text ~ '[{}]'
          FROM public.scenario_fact_copy WHERE version_id = draft AND scenario_id = sid AND fact_role = 'cac'), 'Connected fact follows the latest year';
  -- Edit the latest-year value again; the rendered passage follows it.
  rev := (SELECT revision FROM cms_private.workspaces WHERE version_id = draft);
  PERFORM public.cms_set_cac_facts(draft,rev,gen_random_uuid(),year_b,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key',fct,'value','4321.75')));
  PERFORM cms_private.apply_fact_templates(draft,false);
  ASSERT (SELECT display_text = 'In ' || year_b || ', CAC reported $4,321.75.' FROM public.scenario_fact_copy WHERE version_id = draft AND scenario_id = sid AND fact_role = 'cac'),
    (SELECT display_text FROM public.scenario_fact_copy WHERE version_id = draft AND scenario_id = sid AND fact_role = 'cac');
  ASSERT (SELECT value = before_value FROM public.cac_service_facts WHERE fact_id = legacy.fact_id), 'Registry value unchanged';
  -- The source edition keeps its legacy-pinned fact and text.
  ASSERT (SELECT display_text = 'Pinned CAC text' AND fact_source->>'id' = legacy.fact_id::text FROM public.scenario_fact_copy WHERE version_id = source AND fact_role = 'cac');
  -- Legacy {kind:cac,id} sources stay pinned to that exact registry row.
  resolved := cms_private.resolve_fact_template(jsonb_build_object('kind','cac','id',legacy.fact_id),'{period}:{value}',draft);
  ASSERT resolved->>'reporting_period' = year_a::text AND resolved->>'display_text' = year_a || ':' || before_value::text, resolved::text;
  resolved := cms_private.resolve_fact_template(jsonb_build_object('kind','cac','id',legacy.fact_id),'{period}:{value}');
  ASSERT resolved->>'display_text' = year_a || ':' || before_value::text, 'Two-argument resolver keeps working';
  -- Preflight resolves connected facts against this edition's values.
  ASSERT NOT EXISTS (SELECT 1 FROM jsonb_array_elements(cms_private.content_preflight(draft)->'findings') x WHERE x->>'code' = 'FACT-STORED-VALID'),
    'A resolvable connected fact must not block publication';
  -- Removing the family from the edition (cannot happen through the API) is unresolvable and blocks rendering.
  DELETE FROM public.cac_edition_facts WHERE version_id = draft AND service_key = svc AND fact_key = fct;
  ASSERT EXISTS (SELECT 1 FROM jsonb_array_elements(cms_private.content_preflight(draft)->'findings') x WHERE x->>'code' = 'FACT-STORED-VALID' AND x->>'severity' = 'blocker'),
    'A connected fact with no value blocks publication';
  BEGIN PERFORM cms_private.apply_fact_templates(draft,false); RAISE EXCEPTION 'Missing value rendered'; EXCEPTION WHEN raise_exception THEN ASSERT SQLERRM LIKE 'No usable observation%', SQLERRM; END;
  PERFORM cms_private.apply_fact_templates(draft,true);

  -- Publication freezes the facts; later drafts inherit them with their update stamps.
  ASSERT (SELECT count(*) > 0 FROM public.cac_edition_facts WHERE version_id = draft);
  EXECUTE 'ALTER TABLE public.content_versions DISABLE TRIGGER cms_version_guard';
  UPDATE public.content_versions SET status = 'published', published_at = now() WHERE version_id = draft;
  EXECUTE 'ALTER TABLE public.content_versions ENABLE TRIGGER cms_version_guard';
  BEGIN PERFORM public.cms_set_cac_facts(draft,0,gen_random_uuid(),year_b,jsonb_build_array(jsonb_build_object('service_key',svc,'fact_key','x','value','1'))); RAISE EXCEPTION 'Published edit accepted';
  EXCEPTION WHEN raise_exception OR no_data_found THEN NULL; END;
  BEGIN UPDATE public.cac_edition_facts SET value = 1 WHERE version_id = draft; RAISE EXCEPTION 'Published row updated'; EXCEPTION WHEN raise_exception THEN NULL; END;
  BEGIN DELETE FROM public.cac_edition_facts WHERE version_id = draft; RAISE EXCEPTION 'Published row deleted'; EXCEPTION WHEN raise_exception THEN NULL; END;
  BEGIN INSERT INTO public.cac_edition_facts(version_id,service_key,fact_key,fact_title,reporting_year,value,unit) VALUES(draft,'zz','zz','x',2026,1,'Dollars'); RAISE EXCEPTION 'Published insert'; EXCEPTION WHEN raise_exception OR check_violation OR foreign_key_violation THEN NULL; END;
  later := public.cms_create_draft(draft,'Next draft',gen_random_uuid());
  ASSERT (SELECT count(*) FROM public.cac_edition_facts WHERE version_id = later) = (SELECT count(*) FROM public.cac_edition_facts WHERE version_id = draft), 'Next draft inherits the full set';
  ASSERT (SELECT count(*) FROM public.cac_edition_facts WHERE version_id = later AND last_updated_at IS NOT NULL) = (SELECT count(*) FROM public.cac_edition_facts WHERE version_id = draft AND last_updated_at IS NOT NULL);
  ASSERT NOT (public.cms_read_draft(later)->>'cac_facts_baseline')::boolean;
  ASSERT (SELECT bool_and(a.value = b.value AND a.last_updated_at IS NOT DISTINCT FROM b.last_updated_at) FROM public.cac_edition_facts a
          JOIN public.cac_edition_facts b USING (service_key, fact_key, reporting_year) WHERE a.version_id = later AND b.version_id = draft);
  -- Editing the new draft never touches the frozen edition.
  SELECT e.service_key, e.fact_key, e.reporting_year INTO fact FROM public.cac_edition_facts e
  WHERE e.version_id = later ORDER BY e.service_key, e.fact_key, e.reporting_year DESC LIMIT 1;
  result := public.cms_set_cac_facts(later,0,gen_random_uuid(),fact.reporting_year,jsonb_build_array(jsonb_build_object('service_key',fact.service_key,'fact_key',fact.fact_key,'value','99')));
  ASSERT (result->>'changed')::int = 1, result::text;
  ASSERT (SELECT value = 99 FROM public.cac_edition_facts WHERE version_id = later AND service_key = fact.service_key AND fact_key = fact.fact_key AND reporting_year = fact.reporting_year);
  ASSERT NOT EXISTS (SELECT 1 FROM public.cac_edition_facts WHERE version_id = draft AND service_key = fact.service_key AND fact_key = fact.fact_key AND reporting_year = fact.reporting_year AND value = 99);
  RAISE NOTICE 'CAC edition facts: access, validation, atomicity, isolation, latest-year connections, legacy pinning, freeze and carry-forward checks passed';
END $$;
ROLLBACK;
