-- Run only against an owned, disposable copy with the General CPI and explicit pause migrations.
\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
  staff uuid;
  base uuid;
  draft uuid;
  target uuid;
  paused uuid;
  choice uuid;
  job uuid;
  scenario uuid;
  details jsonb;
  item record;
  source_state jsonb;
  report jsonb;
  evidence jsonb;
  payload jsonb;
  operation uuid;
  expected_cents bigint;
  price_cents bigint;
  observed_index numeric;
  observed_period text;
  category uuid;
  step integer;
  staff_claims text;
BEGIN
  IF current_setting('cac.fixture_id',true) IS DISTINCT FROM 'general-cpi' THEN
    RAISE EXCEPTION 'This rehearsal requires the owned General CPI fixture';
  END IF;
  IF EXISTS(SELECT FROM unnest(ARRAY['numerical_operations','numerical_observations',
    'numerical_effects','provider_observations','association_events','choice_order',
    'association_revisions','lineage','receipts']) AS legacy(name)
    WHERE to_regclass('cms_private.'||name) IS NOT NULL)
  THEN RAISE EXCEPTION 'Retired numerical history is still present'; END IF;
  SELECT user_id INTO STRICT staff FROM public.cac_staff WHERE active LIMIT 1;
  staff_claims:=jsonb_build_object('role','authenticated','sub',staff,'is_anonymous',false)::text;
  base:=(cms_private.publication_heads()->>'individual')::uuid;
  DELETE FROM cms_private.latest_numerical_observations
    WHERE query='{"provider":"cpi","series":"CUUR0000SA0"}';
  PERFORM set_config('request.jwt.claims',staff_claims,true);
  draft:=public.cms_create_draft(base,'General CPI publication rehearsal',gen_random_uuid());
  SELECT c.choice_id, c.balance_change*100 INTO STRICT choice, price_cents
  FROM public.choices c
  LEFT JOIN public.scenario_library_metadata m USING(version_id,scenario_id)
  WHERE c.version_id=draft AND c.balance_change<>0 AND m.library_key IS DISTINCT FROM 'D005'
  AND NOT EXISTS(SELECT FROM cms_private.numerical_associations a
    WHERE a.version_id=draft AND a.row_id=c.choice_id AND a.column_name='balance_change')
  ORDER BY c.choice_id LIMIT 1;
  PERFORM public.cms_set_numerical_connection(draft,0,'choices',choice,'balance_change','confirm','general-cpi');
  BEGIN
    UPDATE public.choices SET balance_change=balance_change-1 WHERE choice_id=choice;
    RAISE EXCEPTION 'Active numerical amount accepted a manual edit';
  EXCEPTION WHEN invalid_parameter_value THEN
    IF SQLERRM <> 'Pause automatic updates before editing this amount' THEN RAISE; END IF;
  END;
  report:=public.cms_publication_preflight(draft);
  IF NOT (report->>'can_publish')::boolean THEN RAISE EXCEPTION 'Draft cannot publish: %',report; END IF;
  PERFORM public.cms_publish_draft(draft,1,gen_random_uuid(),report->>'validator',report->'heads');
  IF (SELECT fact_source_scenarios FROM cms_private.workspaces WHERE version_id=draft) <> '{}'::jsonb
  THEN RAISE EXCEPTION 'Publishing retained the draft-only source pointers'; END IF;

  PERFORM set_config('request.jwt.claims','{"role":"service_role"}',true);
  FOR step IN 1..3 LOOP
    observed_index:=CASE WHEN step=1 THEN 100 ELSE 105 END;
    observed_period:=CASE WHEN step=1 THEN '2026-10' ELSE '2026-11' END;
    expected_cents:=round(price_cents*observed_index/100);
    operation:=gen_random_uuid();
    source_state:=public.numerical_refresh_state();
    SELECT a.* INTO STRICT item FROM cms_private.numerical_associations a
    WHERE a.version_id=(source_state->>'source_version')::uuid AND a.row_id=choice
      AND a.column_name='balance_change';
    evidence:=jsonb_build_object('period',observed_period,'value',observed_index);
    PERFORM public.record_provider_observation(operation,'simulation-numerical-v1',
      jsonb_build_object('checkedAt',clock_timestamp(),'observations',
        jsonb_build_object('CUUR0000SA0',jsonb_build_array(evidence))));
    payload:=jsonb_build_object('contract','cms-numerical-v2','request_id',operation,
      'source_version',source_state->'source_version','configuration_fingerprint',source_state->'configuration_fingerprint',
      'observations',jsonb_build_array(jsonb_build_object('source_id',item.source_id,
        'observation_id',gen_random_uuid(),'value_cents',expected_cents,
        'provenance',jsonb_build_object('association_definition',item.definition,'general_cpi',evidence))));
    IF step=3 THEN EXIT; END IF;
    target:=public.publish_scenario_source_edition(payload);
    IF step=1 THEN
      IF target<>draft OR (SELECT context#>>'{cpi_anchor,index}' FROM cms_private.numerical_associations
        WHERE version_id=draft AND association_id=item.association_id) IS DISTINCT FROM '100'
      THEN RAISE EXCEPTION 'First CPI reading must anchor in place'; END IF;
      BEGIN
        PERFORM public.publish_scenario_source_edition(payload);
        RAISE EXCEPTION 'An old configuration fingerprint must fail after anchor initialization';
      EXCEPTION WHEN serialization_failure THEN NULL;
      END;
    ELSE
      IF target=draft OR public.publish_scenario_source_edition(payload)<>target THEN
        RAISE EXCEPTION 'A changed CPI price must publish once and recover on retry'; END IF;
      IF NOT EXISTS (SELECT FROM cms_private.workspaces WHERE version_id=target
          AND request_id=operation AND numerical_payload_fingerprint=md5(payload::text)) THEN
        RAISE EXCEPTION 'Published edition is missing its compact receipt';
      END IF;
      BEGIN
        PERFORM public.publish_scenario_source_edition(jsonb_set(payload,'{observations}','[]'));
        RAISE EXCEPTION 'A conflicting retry must fail';
      EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Operation identity reused with different input' THEN RAISE; END IF;
      END;
      SELECT row_id INTO STRICT choice FROM cms_private.numerical_associations
      WHERE version_id=target AND association_id=item.association_id;
      IF (SELECT balance_change*100 FROM public.choices WHERE choice_id=choice)
          IS DISTINCT FROM expected_cents::numeric
      THEN RAISE EXCEPTION 'Published CPI balance differs from the anchored result'; END IF;
    END IF;
  END LOOP;

  PERFORM set_config('request.jwt.claims',staff_claims,true);
  paused:=public.cms_create_draft(target,'Pause General CPI rehearsal',gen_random_uuid());
  SELECT row_id INTO STRICT choice FROM cms_private.numerical_associations
    WHERE version_id=paused AND association_id=item.association_id;
  PERFORM public.cms_set_numerical_connection(paused,0,'choices',choice,'balance_change','pause',NULL);
  report:=public.cms_publication_preflight(paused);
  IF NOT (report->>'can_publish')::boolean THEN RAISE EXCEPTION 'Paused draft cannot publish: %',report; END IF;
  PERFORM public.cms_publish_draft(paused,1,gen_random_uuid(),report->>'validator',report->'heads');
  PERFORM set_config('request.jwt.claims','{"role":"service_role"}',true);
  BEGIN
    PERFORM public.publish_scenario_source_edition(payload);
    RAISE EXCEPTION 'Stale publication must fail after staff publishes a pause';
  EXCEPTION WHEN serialization_failure THEN NULL;
  END;
  IF (cms_private.publication_heads()->>'individual')::uuid<>paused THEN
    RAISE EXCEPTION 'Stale refresh changed the published head';
  END IF;

  PERFORM set_config('request.jwt.claims',staff_claims,true);
  draft:=public.cms_create_draft(paused,'Rebase General CPI rehearsal',gen_random_uuid());
  SELECT row_id INTO STRICT choice FROM cms_private.numerical_associations
    WHERE version_id=draft AND association_id=item.association_id;
  PERFORM public.cms_set_numerical_connection(draft,0,'choices',choice,'balance_change','confirm','general-cpi');
  IF (SELECT context#>>'{cpi_anchor,index}' FROM cms_private.numerical_associations
    WHERE version_id=draft AND association_id=item.association_id) IS DISTINCT FROM '100'
  THEN RAISE EXCEPTION 'Unchanged pause must preserve the anchor'; END IF;
  PERFORM public.cms_set_numerical_connection(draft,1,'choices',choice,'balance_change','pause',NULL);
  UPDATE public.choices SET balance_change=-37 WHERE choice_id=choice;
  IF EXISTS(SELECT FROM cms_private.numerical_associations
    WHERE version_id=draft AND association_id=item.association_id AND overridden)
  THEN RAISE EXCEPTION 'Editing a paused amount created an override'; END IF;
  PERFORM public.cms_set_numerical_connection(draft,2,'choices',choice,'balance_change','confirm','general-cpi');
  IF (SELECT context->'cpi_anchor' FROM cms_private.numerical_associations
    WHERE version_id=draft AND association_id=item.association_id) IS DISTINCT FROM
    '{"price_cents":-3700,"index":105,"period":"2026-11"}'::jsonb
  THEN RAISE EXCEPTION 'Edited pause did not rebase to the latest reading'; END IF;

  SELECT j.job_id INTO STRICT job FROM public.jobs j
  WHERE j.version_id=draft AND j.geography_level='MSA'
    AND j.soc_code ~ '^[0-9]{2}-[0-9]{4}$' AND j.area_code ~ '^[0-9]{1,7}$'
    AND j.median_hourly_wage IS NOT NULL
    AND j.wage_year <= extract(year FROM clock_timestamp())
  ORDER BY j.job_id LIMIT 1;
  PERFORM public.cms_set_numerical_connection(draft,3,'jobs',job,'median_hourly_wage','confirm','wage');
  report:=public.cms_publication_preflight(draft);
  IF NOT (report->>'can_publish')::boolean THEN RAISE EXCEPTION 'Wage draft cannot publish: %',report; END IF;
  PERFORM public.cms_publish_draft(draft,4,gen_random_uuid(),report->>'validator',report->'heads');
  SELECT a.* INTO STRICT item FROM cms_private.numerical_associations a
    WHERE a.version_id=draft AND a.row_id=job AND a.column_name='median_hourly_wage';
  SELECT median_hourly_wage*100 INTO STRICT expected_cents FROM public.jobs WHERE job_id=job;

  PERFORM set_config('request.jwt.claims','{"role":"service_role"}',true);
  source_state:=public.numerical_refresh_state();
  operation:=gen_random_uuid();
  payload:=jsonb_build_object('contract','cms-numerical-v2','request_id',operation,
    'source_version',source_state->'source_version','configuration_fingerprint',source_state->'configuration_fingerprint',
    'observations',jsonb_build_array(jsonb_build_object('source_id',item.source_id,
      'observation_id',gen_random_uuid(),'value_cents',expected_cents,
      'provenance',jsonb_build_object('association_definition',item.definition,
        'period',extract(year FROM clock_timestamp())::integer::text))));
  IF public.publish_scenario_source_edition(payload)<>draft OR
    EXISTS (SELECT FROM cms_private.workspaces WHERE request_id=operation)
  THEN RAISE EXCEPTION 'Unchanged wage left a publication record'; END IF;
  source_state:=public.numerical_refresh_state();
  IF NOT EXISTS (SELECT FROM jsonb_array_elements(source_state->'associations') a
    WHERE a->>'association_id'=item.association_id::text
    AND (a->>'minimum_wage_year')::integer=extract(year FROM clock_timestamp()))
  THEN RAISE EXCEPTION 'Unchanged wage failed to advance the reporting floor'; END IF;

  PERFORM public.record_provider_observation(gen_random_uuid(),'simulation-numerical-v1',
    jsonb_build_object('checkedAt',clock_timestamp(),'wages',jsonb_build_array(jsonb_build_object(
      'sourceStatus','current','socCode',item.definition->>'soc','areaCode',item.definition->>'area',
      'year',extract(year FROM clock_timestamp())::integer,'hourly',42,
      'sourceUrl','https://data.bls.gov/timeseries/OEUM123',
      'sourceObservation',jsonb_build_object('amount',42,'unit','hourly','series','OEUM123'))),
      'observations','{"CUUR0000SAA":[{"period":"2026-10","value":110},{"period":"2025-10","value":100}]}'::jsonb));
  PERFORM public.record_provider_observation(gen_random_uuid(),'census-acs',
    '{"year":2025,"period":"2021–2025","sourceUrl":"https://api.census.gov/data/2025/acs/acs5",
      "geography":{"state":"13","place":"68516","name":"Sandy Springs city, Georgia"},
      "metrics":{"D006":{"value":0,"table":"B25070"}}}');
  PERFORM set_config('request.jwt.claims',staff_claims,true);
  details:=public.cms_numerical_field_details(draft,'jobs',job,'median_hourly_wage');
  IF (details#>>'{observation,cents}')::numeric IS DISTINCT FROM 4200
    OR (details#>>'{source_evidence,input}')::numeric IS DISTINCT FROM 42
  THEN RAISE EXCEPTION 'Wage evidence did not come from the observation cache'; END IF;
  target:=public.cms_create_draft(draft,'Fact cache rehearsal',gen_random_uuid());
  SELECT f.scenario_id INTO STRICT scenario FROM public.scenario_fact_copy f
    WHERE f.version_id=target AND fact_role='general' ORDER BY f.scenario_id LIMIT 1;
  UPDATE public.scenario_fact_copy SET semantic_key='cpi:SAA'
    WHERE version_id=target AND scenario_id=scenario AND fact_role='general';
  details:=public.cms_fact_observation_preview(target,scenario,'general');
  IF (details#>>'{sample,evidence,prior,value}')::numeric IS DISTINCT FROM 100
    OR (details#>>'{sample,value}')::numeric IS DISTINCT FROM 110
    OR details->>'published_text' IS NULL
  THEN RAISE EXCEPTION 'CPI fact preview did not return the cached pair'; END IF;
  UPDATE public.scenario_fact_copy SET semantic_key='acs:B25070:rent_burden'
    WHERE version_id=target AND scenario_id=scenario AND fact_role='general';
  details:=public.cms_fact_observation_preview(target,scenario,'general');
  IF (details#>>'{sample,value}')::numeric IS DISTINCT FROM 0
  THEN RAISE EXCEPTION 'Census fact preview discarded a valid zero'; END IF;
  details:=public.cms_read_draft(target);
  IF details->'choices' IS DISTINCT FROM (
    SELECT coalesce(jsonb_agg(c ORDER BY c->>'choice_id'),'[]')
    FROM jsonb_array_elements(details->'choices') c)
  THEN RAISE EXCEPTION 'Draft choices are not in choice ID order'; END IF;
  SELECT category_id INTO STRICT category FROM public.scenarios WHERE scenario_id=scenario;
  operation:=gen_random_uuid();
  details:=public.cms_save_scenario_content(target,0,operation,NULL,
    'Receipt-free rehearsal','The original response is treated as lost.',category,NULL,
    'non_scheduled',NULL,'[]','[]');
  IF (details->>'revision')::integer IS DISTINCT FROM 1 THEN
    RAISE EXCEPTION 'Draft save did not advance the revision';
  END IF;
  BEGIN
    PERFORM public.cms_save_scenario_content(target,0,operation,NULL,
      'Receipt-free rehearsal','The original response is treated as lost.',category,NULL,
      'non_scheduled',NULL,'[]','[]');
    RAISE EXCEPTION 'A stale save replay must require reload';
  EXCEPTION WHEN serialization_failure THEN NULL;
  END;
  IF (SELECT count(*) FROM public.scenarios WHERE version_id=target AND title='Receipt-free rehearsal')<>1
  THEN RAISE EXCEPTION 'Retry created duplicate draft content'; END IF;
  PERFORM public.cms_delete_draft(target,1);
  IF EXISTS(SELECT FROM public.content_versions WHERE version_id=target)
  THEN RAISE EXCEPTION 'Protected draft deletion did not complete'; END IF;
END $test$;
ROLLBACK;
