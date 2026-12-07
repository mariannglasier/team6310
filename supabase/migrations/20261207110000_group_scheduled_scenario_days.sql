BEGIN;

-- Both group calendar formats reserve bill days before placing ordinary cards.
CREATE OR REPLACE FUNCTION group_private.edition_scenario_days(p_version uuid, p_persona uuid)
RETURNS TABLE(day integer, scenario_id uuid)
LANGUAGE sql STABLE SET search_path = '' AS $$
  WITH bill_days AS (
    SELECT b.day::integer FROM public.edition_bill_days b WHERE b.version_id = p_version
    UNION ALL
    SELECT b.due_day FROM public.capped_bill_schedule(p_persona, p_version) b
    WHERE NOT cms_private.has_bill_calendar(p_version)
  ), available AS (
    SELECT d.day FROM generate_series(1, 30) AS d(day)
    WHERE NOT EXISTS (SELECT 1 FROM bill_days b WHERE b.day = d.day)
  ), eligible AS (
    SELECT q.scenario_id, q.title, q.description, q.schedule_type, q.default_day, m.library_key
    FROM public.scenarios q
    LEFT JOIN public.scenario_library_metadata m ON m.scenario_id = q.scenario_id AND m.version_id = q.version_id
    WHERE q.version_id = p_version AND (q.persona_intent = p_persona OR q.persona_intent IS NULL)
      AND (m.scenario_id IS NULL OR (m.enabled AND m.engine = 'ordinary'))
      AND NOT EXISTS (SELECT 1 FROM public.scenario_bill_links l WHERE l.version_id = p_version AND l.scenario_id = q.scenario_id)
      AND EXISTS (SELECT 1 FROM public.choices c WHERE c.version_id = p_version AND c.scenario_id = q.scenario_id)
  ), fixed AS (
    SELECT DISTINCT ON (d.day) d.day, q.scenario_id
    FROM available d JOIN eligible q ON q.schedule_type = 'scheduled' AND q.default_day = d.day
    ORDER BY d.day, (q.library_key = 'D005') DESC NULLS LAST, lower(q.title), q.scenario_id
  ), open_days AS (
    SELECT d.day, row_number() OVER (ORDER BY d.day) AS position
    FROM available d WHERE NOT EXISTS (SELECT 1 FROM fixed f WHERE f.day = d.day)
  ), pool AS (
    SELECT q.scenario_id, row_number() OVER (ORDER BY lower(q.title), q.scenario_id) AS position
    FROM (
      SELECT DISTINCT ON (lower(title), coalesce(description, '')) scenario_id, title
      FROM eligible WHERE schedule_type = 'non_scheduled' AND library_key IS DISTINCT FROM 'D005'
      ORDER BY lower(title), coalesce(description, ''), scenario_id
    ) q
  )
  SELECT f.day, f.scenario_id FROM fixed f
  UNION ALL
  SELECT d.day, q.scenario_id FROM open_days d JOIN pool q USING (position)
$$;

CREATE OR REPLACE FUNCTION group_private.build_bill_calendar(s public.group_sessions, household uuid)
RETURNS text LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  DELETE FROM public.group_session_questions WHERE session_id = s.session_id;
  INSERT INTO group_private.bill_occurrences(session_id, expense_id, due_day, name, principal, late_fee)
  SELECT s.session_id, e.expense_id, e.due_day, e.name, e.amount, e.late_fee_amount
  FROM cms_private.draw_bill_schedule(household, s.version_id) e;

  IF EXISTS (
    SELECT 1 FROM group_private.bill_occurrences b
    JOIN public.scenarios q ON q.version_id = s.version_id AND q.default_day = b.due_day
      AND (q.persona_intent = household OR q.persona_intent IS NULL) AND q.schedule_type = 'scheduled'
    WHERE b.session_id = s.session_id
      AND NOT EXISTS (SELECT 1 FROM public.scenario_bill_links l WHERE l.version_id = q.version_id AND l.scenario_id = q.scenario_id)
      AND NOT EXISTS (SELECT 1 FROM public.scenario_library_metadata m
        WHERE m.version_id = q.version_id AND m.scenario_id = q.scenario_id AND (NOT m.enabled OR m.engine <> 'ordinary'))
  ) THEN
    DELETE FROM group_private.bill_occurrences WHERE session_id = s.session_id;
    RETURN 'A scheduled scenario and bill are due on the same day for this household.';
  END IF;

  INSERT INTO public.group_session_questions(session_id, position, scenario_id)
  SELECT s.session_id, q.day, q.scenario_id FROM group_private.edition_scenario_days(s.version_id, household) q
  UNION ALL
  SELECT DISTINCT s.session_id, b.due_day, NULL::uuid
  FROM group_private.bill_occurrences b WHERE b.session_id = s.session_id;

  IF (SELECT count(*) FROM public.group_session_questions WHERE session_id = s.session_id) <> 30 THEN
    DELETE FROM public.group_session_questions WHERE session_id = s.session_id;
    DELETE FROM group_private.bill_occurrences WHERE session_id = s.session_id;
    RETURN 'A complete 30-day schedule is unavailable for the winning household.';
  END IF;
  RETURN NULL;
END
$$;

UPDATE cms_private.publication_runtime_contract
SET definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
WHERE signature IN ('group_private.edition_scenario_days(uuid,uuid)',
  'group_private.build_bill_calendar(public.group_sessions,uuid)');

COMMIT;
