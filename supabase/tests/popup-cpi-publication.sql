-- Run against the disposable migration fixture.
BEGIN;
DO $test$
DECLARE
  draft uuid;
  base uuid := (cms_private.publication_heads()->>'individual')::uuid;
  choice uuid;
  popup uuid;
  saved jsonb;
  report jsonb;
  state jsonb;
  payload jsonb;
  association cms_private.numerical_associations;
  target uuid;
  reading jsonb;
  operation uuid;
  staff_claims text;
  revision integer;
BEGIN
  SELECT jsonb_build_object('role','authenticated','sub',user_id,'is_anonymous',false)::text
  INTO STRICT staff_claims FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1;
  PERFORM set_config('request.jwt.claims',staff_claims,true);
  draft:=public.cms_create_draft(base,'Popup CPI test',gen_random_uuid());
  SELECT choice_id INTO STRICT choice FROM public.choices WHERE version_id=draft ORDER BY choice_id LIMIT 1;
  saved:=public.cms_write_popup_event(draft,0,gen_random_uuid(),NULL,
    jsonb_build_object('cause_choice_id',choice,'delay_in_days',1,'visible',true,'description','A repair bill.',
      'missed_work_days',0,'weekly_pay_effect','unchanged','weekly_pay_change',0,'balance_change',-32));
  popup:=(saved->>'popup_event_id')::uuid;

  PERFORM set_config('request.jwt.claims','{"role":"anon"}',true);
  BEGIN
    PERFORM public.cms_set_numerical_connection(draft,1,'popup_events',popup,'balance_change','confirm','general-cpi-SAS');
    RAISE EXCEPTION 'Anonymous popup association succeeded';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  PERFORM set_config('request.jwt.claims',staff_claims,true);

  revision:=public.cms_set_numerical_connection(draft,1,'popup_events',popup,'balance_change','confirm','general-cpi-SAS');
  saved:=public.cms_numerical_field_details(draft,'popup_events',popup,'balance_change');
  IF saved#>>'{connected,key}' IS DISTINCT FROM 'general-cpi-SAS'
    OR (saved->>'value')::numeric IS DISTINCT FROM -32
    OR jsonb_array_length(saved->'calculations')<>16
  THEN RAISE EXCEPTION 'Incorrect saved popup price or connection'; END IF;
  BEGIN
    UPDATE public.popup_events SET balance_change=-40 WHERE version_id=draft AND popup_event_id=popup;
    RAISE EXCEPTION 'Connected popup accepted a manual price change';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;

  report:=public.cms_publication_preflight(draft);
  IF NOT (report->>'can_publish')::boolean THEN RAISE EXCEPTION 'Draft cannot publish: %',report; END IF;
  PERFORM public.cms_publish_draft(draft,revision,gen_random_uuid(),report->>'validator',report->'heads');

  PERFORM set_config('request.jwt.claims','{"role":"service_role"}',true);
  FOR step IN 1..2 LOOP
    operation:=gen_random_uuid();
    reading:=CASE step WHEN 1 THEN '{"value":100,"period":"2026-10"}'::jsonb
      ELSE '{"value":105,"period":"2026-11"}'::jsonb END;
    state:=public.numerical_refresh_state();
    SELECT * INTO STRICT association FROM cms_private.numerical_associations
      WHERE version_id=draft AND row_id=popup AND table_name='popup_events';
    PERFORM public.record_provider_observation(operation,'simulation-numerical-v1',
      jsonb_build_object('checkedAt',clock_timestamp(),'observations',
        jsonb_build_object('CUUR0000SAS',jsonb_build_array(reading))));
    payload:=jsonb_build_object('contract','cms-numerical-v2','request_id',operation,
      'source_version',state->'source_version','configuration_fingerprint',state->'configuration_fingerprint',
      'observations',jsonb_build_array(jsonb_build_object('source_id',association.source_id,
        'observation_id',gen_random_uuid(),'value_cents',CASE step WHEN 1 THEN -3200 ELSE -3360 END,
        'provenance',jsonb_build_object('association_definition',association.definition,'general_cpi',reading))));
    target:=public.publish_scenario_source_edition(payload);
    IF step=1 AND target IS DISTINCT FROM draft THEN RAISE EXCEPTION 'First reading changed edition'; END IF;
  END LOOP;
  IF (SELECT balance_change FROM public.popup_events WHERE version_id=draft AND popup_event_id=popup) IS DISTINCT FROM -32
    OR (SELECT balance_change FROM public.popup_events WHERE version_id=target AND popup_event_id=popup) IS DISTINCT FROM -33.60
  THEN RAISE EXCEPTION 'Incorrect popup CPI publication'; END IF;

  PERFORM set_config('request.jwt.claims',staff_claims,true);
  draft:=public.cms_create_draft(target,'Popup CPI copy test',gen_random_uuid());
  PERFORM public.cms_set_numerical_connection(draft,0,'popup_events',popup,'balance_change','pause',NULL);
  PERFORM public.cms_write_popup_event(draft,1,gen_random_uuid(),popup,NULL);
  IF NOT EXISTS (SELECT FROM cms_private.numerical_associations
    WHERE version_id=draft AND row_id=popup AND status='missing')
  THEN RAISE EXCEPTION 'Deleting a connected popup did not mark the destination missing'; END IF;
END $test$;
ROLLBACK;
