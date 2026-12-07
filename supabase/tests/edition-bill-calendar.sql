-- Run on a disposable local database with a published edition and active staff.
-- The test clones authored content, adds synthetic scenarios and bills, and rolls back.
\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
  staff uuid;
  player uuid := gen_random_uuid();
  source uuid;
  draft uuid;
  copied uuid;
  refreshed uuid;
  wage_job uuid;
  wage_source uuid := gen_random_uuid();
  wage_definition jsonb;
  household uuid;
  other_household uuid;
  category uuid;
  fixed_scenario uuid;
  session public.group_sessions;
  run_id uuid;
  replay_id uuid;
  days integer[] := ARRAY[1, 2, 3, 12, 22, 30];
  chosen uuid[];
  saved jsonb;
  group_saved jsonb;
  member uuid;
  current_bill uuid;
  current_round integer;
  source_days smallint[];
  report jsonb;
  pins integer;
  revision integer;
  occurrence record;
  bundle jsonb;
BEGIN
  SELECT user_id INTO STRICT staff FROM public.cac_staff WHERE active ORDER BY user_id LIMIT 1;
  INSERT INTO auth.users(id, is_anonymous, aud, role) VALUES (player, true, 'authenticated', 'authenticated');
  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub',staff,'role','authenticated','is_anonymous',false)::text,true);
  SELECT version_id INTO STRICT source FROM public.content_versions WHERE status = 'published'
    ORDER BY version_number DESC LIMIT 1;
  SELECT array_agg(day ORDER BY day) INTO source_days FROM public.edition_bill_days WHERE version_id = source;
  draft := public.cms_create_draft(source, 'Synthetic bill calendar test', gen_random_uuid());
  SELECT persona_id INTO STRICT household FROM public.personas WHERE version_id = draft ORDER BY persona_id LIMIT 1;
  SELECT persona_id INTO other_household FROM public.personas WHERE version_id = draft AND persona_id <> household ORDER BY persona_id LIMIT 1;
  ASSERT other_household IS NOT NULL, 'Two personas are required in the fixture';
  SELECT category_id INTO STRICT category FROM public.categories ORDER BY category_id LIMIT 1;

  -- Overwrite draft schedules with a small deterministic fixture.
  DELETE FROM public.popup_events WHERE version_id = draft;
  DELETE FROM public.scenario_bill_links WHERE version_id = draft;
  UPDATE public.persona_expenses SET scheduled_bill_day = NULL WHERE version_id = draft;
  DELETE FROM public.persona_expenses WHERE version_id = draft;
  UPDATE public.scenarios SET default_day = NULL, schedule_type = 'non_scheduled' WHERE version_id = draft;
  SELECT w.revision INTO revision FROM cms_private.workspaces w WHERE version_id = draft;
  BEGIN
    PERFORM public.cms_set_bill_calendar(draft, revision, ARRAY[1, 2, 3, 3, 22, 30]);
    RAISE EXCEPTION 'Duplicate days accepted';
  EXCEPTION WHEN raise_exception THEN
    ASSERT SQLERRM LIKE 'Choose six distinct bill days%';
  END;
  revision := public.cms_set_bill_calendar(draft, revision, days);
  ASSERT (public.cms_read_draft(draft)->'bill_days') = to_jsonb(days);
  BEGIN
    PERFORM public.cms_set_bill_calendar(draft, revision - 1, days);
    RAISE EXCEPTION 'Stale revision accepted';
  EXCEPTION WHEN serialization_failure THEN NULL;
  END;

  report := public.cms_publication_preflight(draft);
  ASSERT report->>'can_publish' = 'false';
  ASSERT report->'findings' @> '[{"code":"EXP-CALENDAR-POOL","severity":"blocker"}]';
  BEGIN
    PERFORM public.cms_publish_draft(draft, revision, gen_random_uuid(), report->>'validator', report->'heads');
    RAISE EXCEPTION 'Insufficient bills accepted';
  EXCEPTION WHEN raise_exception THEN
    ASSERT SQLERRM LIKE 'Publication blocked%';
  END;

  INSERT INTO public.persona_expenses(persona_id, version_id, name, amount, first_due_day, repeat_interval_days, late_fee_amount)
    SELECT p.persona_id, draft, 'Test bill ' || n, n, 1, 3, 2
    FROM public.personas p CROSS JOIN generate_series(1, 8) n WHERE p.version_id = draft;
  SELECT array_agg(expense_id ORDER BY name) INTO chosen FROM public.persona_expenses WHERE persona_id = household;
  INSERT INTO public.scenarios(version_id, title, description, category_id, persona_intent, schedule_type, default_day)
    VALUES(draft, 'Calendar test fixed scenario', 'Test only', category, household, 'scheduled', 12) RETURNING scenario_id INTO fixed_scenario;
  ASSERT public.cms_publication_preflight(draft)->'findings' @>
    jsonb_build_array(jsonb_build_object('code','EXP-SCENARIO-COLLISION','affected',
      jsonb_build_array(jsonb_build_object('scenario_id',fixed_scenario,'day',12))));
  UPDATE public.scenarios SET default_day = 4 WHERE scenario_id = fixed_scenario;
  INSERT INTO public.choices(scenario_id, version_id, choice_text, response_text, balance_change, next_scenario_id)
    VALUES (fixed_scenario, draft, 'Continue', 'Test response', 0, NULL);
  WITH scenarios AS (
    INSERT INTO public.scenarios(version_id, title, description, category_id, schedule_type)
    SELECT draft, 'Calendar test scenario ' || n, 'Test only', category, 'non_scheduled' FROM generate_series(1, 30) n
    RETURNING scenario_id, version_id
  )
  INSERT INTO public.choices(scenario_id, version_id, choice_text, response_text, balance_change, next_scenario_id)
    SELECT scenario_id, version_id, 'Continue', 'Test response', 0, NULL FROM scenarios;
  ASSERT NOT EXISTS (SELECT 1 FROM cms_private.bill_calendar_issues(draft));

  -- Exercise both routing paths against the same authored tax card and deck.
  BEGIN
    INSERT INTO public.scenario_library_metadata(scenario_id, version_id, library_key, engine)
      VALUES (fixed_scenario, draft, 'D005', 'ordinary');
    UPDATE public.scenarios SET default_day = 18 WHERE scenario_id = fixed_scenario;
    ASSERT (SELECT count(*) = 1 AND min(day) = 18
      FROM group_private.edition_scenario_days(draft, household) WHERE scenario_id = fixed_scenario);
    ASSERT NOT EXISTS (SELECT 1 FROM group_private.edition_scenario_days(draft, household) WHERE day = ANY(days));

    INSERT INTO public.group_sessions(version_id, host_user_id, facilitator_user_id, current_scenario_id, join_code, status, created_at)
      VALUES (draft, player, player, NULL, 'TX18', 'open', clock_timestamp()) RETURNING * INTO session;
    ASSERT group_private.build_bill_calendar(session, household) IS NULL;
    ASSERT (SELECT count(*) = 1 AND min(position) = 18 FROM public.group_session_questions
      WHERE session_id = session.session_id AND scenario_id = fixed_scenario);
    ASSERT (SELECT array_agg(position ORDER BY position) = days FROM public.group_session_questions
      WHERE session_id = session.session_id AND scenario_id IS NULL);

    DELETE FROM group_private.bill_occurrences WHERE session_id = session.session_id;
    DELETE FROM public.edition_bill_days WHERE version_id = draft;
    DELETE FROM public.persona_expenses WHERE version_id = draft AND expense_id <> chosen[1];
    UPDATE public.persona_expenses SET repeat_interval_days = NULL WHERE expense_id = chosen[1];
    INSERT INTO public.group_sessions(version_id, host_user_id, facilitator_user_id, current_scenario_id, join_code, status, created_at)
      VALUES (draft, player, player, NULL, 'LGCY', 'open', clock_timestamp()) RETURNING * INTO session;
    ASSERT group_private.build_bill_calendar(session, household) IS NULL;
    ASSERT (SELECT count(*) = 1 AND min(position) = 18 FROM public.group_session_questions
      WHERE session_id = session.session_id AND scenario_id = fixed_scenario);
    ASSERT EXISTS (SELECT 1 FROM public.group_session_questions
      WHERE session_id = session.session_id AND position = 1 AND scenario_id IS NULL);
    RAISE SQLSTATE 'ZX001';
  EXCEPTION WHEN SQLSTATE 'ZX001' THEN NULL;
  END;

  FOREACH pins IN ARRAY ARRAY[0, 3, 6] LOOP
    SELECT jsonb_agg(jsonb_build_object('expense_id', expense_id, 'name', name, 'amount', amount,
      'first_due_day', first_due_day, 'repeat_interval_days', repeat_interval_days, 'late_fee_amount', late_fee_amount,
      'scheduled_bill_day', CASE WHEN array_position(chosen, expense_id) <= pins
        THEN days[array_position(chosen, expense_id)] END)) INTO bundle
      FROM public.persona_expenses WHERE persona_id = household;
    revision := (public.cms_save_persona_bundle(draft, revision, gen_random_uuid(), household, '{}'::jsonb, bundle)->>'revision')::integer;
    ASSERT (SELECT count(*) = 6 AND count(DISTINCT expense_id) = 6 AND array_agg(due_day ORDER BY due_day) = days
      FROM cms_private.draw_bill_schedule(household, draft));
    ASSERT (SELECT count(*) = pins FROM cms_private.draw_bill_schedule(household, draft) s
      JOIN public.persona_expenses e USING (expense_id) WHERE e.scheduled_bill_day = s.due_day);
  END LOOP;

  BEGIN
    UPDATE public.persona_expenses SET scheduled_bill_day = days[1] WHERE expense_id = chosen[8];
    RAISE EXCEPTION 'Duplicate household assignment accepted';
  EXCEPTION WHEN unique_violation THEN NULL;
  END;
  BEGIN
    UPDATE public.persona_expenses SET scheduled_bill_day = 5 WHERE expense_id = chosen[8];
    RAISE EXCEPTION 'Day outside the edition calendar accepted';
  EXCEPTION WHEN foreign_key_violation THEN NULL;
  END;

  -- Keep four random slots so persisted run draws are exercised.
  UPDATE public.persona_expenses SET scheduled_bill_day = NULL WHERE expense_id = ANY(chosen[3:6]);
  ASSERT NOT EXISTS (
    SELECT 1 FROM cms_private.publication_route(draft, household, 2) r WHERE r.day = ANY(days)
  );

  SELECT job_id INTO STRICT wage_job FROM public.jobs
    WHERE version_id = draft AND is_active AND is_approved ORDER BY job_id LIMIT 1;
  wage_definition := jsonb_build_object('contract','numerical-provider-v1','kind','wage',
    'soc',(SELECT soc_code FROM public.jobs WHERE job_id=wage_job),
    'area',(SELECT area_code FROM public.jobs WHERE job_id=wage_job));
  revision := public.cms_confirm_numerical_association(draft, revision, gen_random_uuid(), 'jobs', wage_job,
    'median_hourly_wage', wage_source, wage_definition);
  SELECT definition INTO STRICT wage_definition FROM cms_private.numerical_associations a
    WHERE a.version_id = draft AND a.row_id = wage_job;

  report := public.cms_publication_preflight(draft);
  ASSERT report->>'can_publish' = 'true', jsonb_path_query_array(report->'findings', '$[*] ? (@.severity == "blocker")')::text;
  PERFORM public.cms_publish_draft(draft, revision, gen_random_uuid(), report->>'validator', report->'heads');
  copied := public.cms_create_draft(draft, 'Copied bill calendar test', gen_random_uuid());
  ASSERT public.cms_read_draft(copied)->'bill_days' = to_jsonb(days);
  ASSERT (SELECT count(*) = 2 FROM public.persona_expenses
    WHERE version_id = copied AND scheduled_bill_day IS NOT NULL AND NOT (expense_id = ANY(chosen)));
  ASSERT source_days IS NOT DISTINCT FROM (SELECT array_agg(day ORDER BY day) FROM public.edition_bill_days WHERE version_id = source);
  PERFORM public.cms_delete_draft(copied, (SELECT w.revision FROM cms_private.workspaces w WHERE version_id = copied));
  BEGIN
    PERFORM public.cms_set_bill_calendar(draft, revision + 1, days);
    RAISE EXCEPTION 'Published bill calendar was editable';
  EXCEPTION WHEN raise_exception THEN
    ASSERT SQLERRM = 'Editable CMS draft required';
  END;

  PERFORM set_config('request.jwt.claims', jsonb_build_object('sub',player,'role','authenticated','is_anonymous',true)::text,true);
  BEGIN
    PERFORM public.cms_set_bill_calendar(draft, revision + 1, days);
    RAISE EXCEPTION 'Player changed the bill calendar';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  ASSERT NOT has_table_privilege('authenticated', 'public.edition_bill_days', 'INSERT, UPDATE, DELETE');
  ASSERT NOT has_function_privilege('authenticated', 'cms_private.draw_bill_schedule(uuid,uuid)', 'EXECUTE');
  ASSERT NOT has_function_privilege('authenticated', 'group_private.edition_scenario_days(uuid,uuid)', 'EXECUTE');
  SET LOCAL ROLE authenticated;
  ASSERT NOT EXISTS (SELECT 1 FROM public.edition_bill_days WHERE version_id = draft);
  RESET ROLE;

  run_id := public.start_individual_playthrough(household);
  SELECT jsonb_agg(to_jsonb(b) ORDER BY due_day) INTO saved FROM public.playthrough_expenses b WHERE playthrough_id = run_id;
  replay_id := public.start_individual_playthrough(household);
  ASSERT run_id <> replay_id;
  ASSERT (SELECT array_agg(due_day::integer ORDER BY due_day) = days AND count(DISTINCT expense_id) = 6
    FROM public.playthrough_expenses WHERE playthrough_id = run_id);
  ASSERT (SELECT count(*) FROM public.playthrough_expenses WHERE playthrough_id = replay_id) = 6;
  ASSERT saved = (SELECT jsonb_agg(to_jsonb(b) ORDER BY due_day) FROM public.playthrough_expenses b WHERE playthrough_id = run_id);

  INSERT INTO public.group_sessions(version_id, host_user_id, facilitator_user_id, current_scenario_id, join_code, status, created_at)
    VALUES (draft, player, player, NULL, 'B1LL', 'open', clock_timestamp()) RETURNING * INTO session;
  ASSERT group_private.build_bill_calendar(session, household) IS NULL;
  ASSERT (SELECT count(*) = 30 FROM public.group_session_questions WHERE session_id = session.session_id);
  FOR occurrence IN SELECT * FROM group_private.bill_occurrences WHERE session_id = session.session_id LOOP
    ASSERT occurrence.due_day = ANY(days);
    ASSERT EXISTS (SELECT 1 FROM public.group_session_questions q
      WHERE q.session_id = session.session_id AND q.position = occurrence.due_day AND q.scenario_id IS NULL);
  END LOOP;
  ASSERT (SELECT count(DISTINCT expense_id) FROM group_private.bill_occurrences WHERE session_id = session.session_id) = 6;
  ASSERT (SELECT scenario_id = fixed_scenario FROM public.group_session_questions WHERE session_id = session.session_id AND position = 4);

  -- Move the fixture to the day stage and use the real bill operations on the
  -- saved occurrence IDs. The employment suite separately drives its full setup.
  UPDATE public.playthroughs SET employment_state = jsonb_set(coalesce(employment_state, '{}'::jsonb),
    '{stage}', '"day"') WHERE playthrough_id = run_id;
  SELECT playthrough_expense_id INTO STRICT current_bill FROM public.playthrough_expenses
    WHERE playthrough_id = run_id AND due_day = 1;
  PERFORM public.pay_bill(run_id, current_bill);
  PERFORM public.pay_bill(run_id, current_bill);
  ASSERT (SELECT paid_day = 1 AND ignored_at IS NULL FROM public.playthrough_expenses WHERE playthrough_expense_id = current_bill);
  FOR occurrence IN SELECT * FROM public.playthrough_expenses
    WHERE playthrough_id = run_id AND due_day > 1 ORDER BY due_day LOOP
    UPDATE public.playthroughs SET current_day = occurrence.due_day, current_scenario_id = NULL WHERE playthrough_id = run_id;
    PERFORM public.ignore_bill(run_id, occurrence.playthrough_expense_id);
    PERFORM public.ignore_bill(run_id, occurrence.playthrough_expense_id);
    ASSERT (SELECT ignored_at IS NOT NULL AND paid_at IS NULL FROM public.playthrough_expenses
      WHERE playthrough_expense_id = occurrence.playthrough_expense_id);
  END LOOP;
  UPDATE public.playthroughs SET status = 'completed', employment_state = jsonb_set(employment_state, '{stage}', '"complete"')
    WHERE playthrough_id = run_id;
  ASSERT (SELECT current_day = 30 AND status = 'completed' FROM public.playthroughs WHERE playthrough_id = run_id);

  INSERT INTO public.group_participants(session_id, user_id, persona_id)
    VALUES(session.session_id, player, household) RETURNING participant_id INTO member;
  SELECT jsonb_agg(jsonb_build_object('bill',bill_id,'expense',expense_id,'day',due_day) ORDER BY due_day)
    INTO group_saved FROM group_private.bill_occurrences WHERE session_id = session.session_id;
  FOR occurrence IN SELECT * FROM group_private.bill_occurrences WHERE session_id = session.session_id ORDER BY due_day LOOP
    UPDATE public.group_sessions SET current_question_number = occurrence.due_day, round_type = 'scenario',
      round_state = 'voting', shared_balance = coalesce(shared_balance, 100), current_scenario_id = NULL
      WHERE session_id = session.session_id RETURNING active_bill_id, bill_vote_round INTO current_bill, current_round;
    ASSERT current_bill = occurrence.bill_id;
    ASSERT (SELECT group_private.bill_snapshot(s)#>>'{activeBill,billId}' FROM public.group_sessions s
      WHERE s.session_id = session.session_id) = current_bill::text;
    INSERT INTO group_private.bill_votes(session_id, bill_id, participant_id, choice)
      VALUES(session.session_id, current_bill, member, CASE WHEN occurrence.due_day = 1 THEN 'pay' ELSE 'ignore' END);
    PERFORM group_private.control_bill(session.session_id, current_bill, current_round, 'end_voting');
    PERFORM group_private.control_bill(session.session_id, current_bill, current_round, 'confirm');
    ASSERT (SELECT CASE WHEN occurrence.due_day = 1 THEN paid_day = 1 ELSE ignored_at IS NOT NULL END
      FROM group_private.bill_occurrences WHERE bill_id = current_bill);
  END LOOP;
  ASSERT (SELECT current_question_number = 30 AND round_state = 'results' FROM public.group_sessions WHERE session_id = session.session_id);
  ASSERT group_saved = (SELECT jsonb_agg(jsonb_build_object('bill',bill_id,'expense',expense_id,'day',due_day) ORDER BY due_day)
    FROM group_private.bill_occurrences WHERE session_id = session.session_id);
  SELECT jsonb_agg(to_jsonb(b) ORDER BY due_day) INTO saved FROM public.playthrough_expenses b WHERE playthrough_id = run_id;

  PERFORM set_config('request.jwt.claims', '{"role":"service_role"}',true);
  refreshed := public.publish_scenario_source_edition(jsonb_build_object(
    'contract','cms-numerical-v2','request_id',gen_random_uuid(),'source_version',draft,
    'configuration_fingerprint',cms_private.numerical_configuration_fingerprint(draft),
    'observations',jsonb_build_array(jsonb_build_object(
      'source_id',wage_source,'observation_id',gen_random_uuid(),
      'value_cents',(SELECT (median_hourly_wage*100)::bigint + 1 FROM public.jobs WHERE job_id=wage_job),
      'provenance',jsonb_build_object('period',extract(year FROM now())::integer::text,'association_definition',wage_definition)))));
  ASSERT refreshed <> draft;
  ASSERT (SELECT array_agg(day::integer ORDER BY day) = days FROM public.edition_bill_days WHERE version_id = refreshed);
  ASSERT (SELECT count(*) = 2 FROM public.persona_expenses
    WHERE version_id = refreshed AND scheduled_bill_day IS NOT NULL AND NOT (expense_id = ANY(chosen)));
  ASSERT saved = (SELECT jsonb_agg(to_jsonb(b) ORDER BY due_day) FROM public.playthrough_expenses b WHERE playthrough_id = run_id);
END $test$;

ROLLBACK;
