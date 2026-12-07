-- Opt-in edition calendars. Legacy editions continue using configured recurrence.
BEGIN;
SET LOCAL lock_timeout = '5s';

CREATE TABLE public.edition_bill_days (
  version_id uuid NOT NULL REFERENCES public.content_versions(version_id) ON DELETE CASCADE,
  day smallint NOT NULL CHECK (day BETWEEN 1 AND 30),
  PRIMARY KEY (version_id, day)
);
ALTER TABLE public.edition_bill_days ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.edition_bill_days FROM PUBLIC, anon, authenticated, service_role;
GRANT SELECT ON public.edition_bill_days, public.scenario_bill_links TO authenticated;
CREATE POLICY edition_bill_days_staff_read ON public.edition_bill_days
  FOR SELECT TO authenticated USING ((SELECT public.is_cac_staff()));
CREATE POLICY scenario_bill_links_staff_read ON public.scenario_bill_links
  FOR SELECT TO authenticated USING ((SELECT public.is_cac_staff()));
CREATE TRIGGER cms_content_guard BEFORE INSERT OR UPDATE OR DELETE ON public.edition_bill_days
  FOR EACH ROW EXECUTE FUNCTION cms_private.content_guard();

ALTER TABLE public.persona_expenses
  ADD COLUMN scheduled_bill_day smallint,
  ADD CONSTRAINT expense_reserved_day FOREIGN KEY (version_id, scheduled_bill_day)
    REFERENCES public.edition_bill_days(version_id, day),
  ADD CONSTRAINT expense_household_reserved_day UNIQUE (version_id, persona_id, scheduled_bill_day)
    DEFERRABLE INITIALLY IMMEDIATE;

CREATE FUNCTION cms_private.has_bill_calendar(p_version uuid) RETURNS boolean
LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT EXISTS (SELECT 1 FROM public.edition_bill_days WHERE version_id = p_version)
$$;

-- Both setup transactions materialize this result into their existing bill records.
CREATE FUNCTION cms_private.draw_bill_schedule(p_persona uuid, p_version uuid)
RETURNS TABLE(expense_id uuid, due_day integer, amount numeric, version_id uuid, name text, late_fee_amount numeric)
LANGUAGE plpgsql VOLATILE SET search_path = '' AS $$
DECLARE
  slot_count integer;
  saved_count integer;
BEGIN
  SELECT count(*) INTO slot_count FROM public.edition_bill_days WHERE edition_bill_days.version_id = p_version;
  IF slot_count = 0 THEN
    RETURN QUERY SELECT * FROM public.capped_bill_schedule(p_persona, p_version);
    RETURN;
  END IF;
  IF slot_count <> 6 THEN
    RAISE EXCEPTION 'Edition % must have six reserved bill days', p_version;
  END IF;

  RETURN QUERY
  WITH bills AS MATERIALIZED (
    SELECT e.* FROM public.persona_expenses e
    WHERE e.version_id = p_version AND e.persona_id = p_persona
  ), open_days AS (
    SELECT d.day, row_number() OVER (ORDER BY d.day) AS position
    FROM public.edition_bill_days d
    WHERE d.version_id = p_version
      AND NOT EXISTS (SELECT 1 FROM bills b WHERE b.scheduled_bill_day = d.day)
  ), draw AS (
    SELECT b.*, row_number() OVER (ORDER BY random()) AS position
    FROM bills b WHERE b.scheduled_bill_day IS NULL
  )
  SELECT b.expense_id, b.scheduled_bill_day::integer, b.amount, b.version_id, b.name, b.late_fee_amount
  FROM bills b WHERE b.scheduled_bill_day IS NOT NULL
  UNION ALL
  SELECT b.expense_id, d.day::integer, b.amount, b.version_id, b.name, b.late_fee_amount
  FROM draw b JOIN open_days d USING (position);

  GET DIAGNOSTICS saved_count = ROW_COUNT;
  IF saved_count <> 6 THEN
    RAISE EXCEPTION 'Household % needs six distinct bills on the edition calendar', p_persona;
  END IF;
END $$;

-- Deterministic Review input. A random bill can be eligible for each open day.
CREATE FUNCTION cms_private.bill_recap_days(p_persona uuid, p_version uuid)
RETURNS TABLE(expense_id uuid, due_day integer)
LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT e.expense_id, e.due_day FROM public.capped_bill_schedule(p_persona, p_version) e
  WHERE NOT cms_private.has_bill_calendar(p_version)
  UNION ALL
  SELECT e.expense_id, d.day::integer
  FROM public.persona_expenses e
  JOIN public.edition_bill_days d ON d.version_id = e.version_id
  WHERE e.persona_id = p_persona AND e.version_id = p_version
    AND (e.scheduled_bill_day = d.day OR
      (e.scheduled_bill_day IS NULL AND NOT EXISTS (
        SELECT 1 FROM public.persona_expenses pinned
        WHERE pinned.version_id = p_version AND pinned.persona_id = p_persona
          AND pinned.scheduled_bill_day = d.day
      )))
$$;

-- New group calendars honor authored ordinary dates and retain the existing
-- one-question-per-day deck for the remaining days.
CREATE FUNCTION group_private.edition_scenario_days(p_version uuid, p_persona uuid)
RETURNS TABLE(day integer, scenario_id uuid)
LANGUAGE sql STABLE SET search_path = '' AS $$
  WITH available AS (
    SELECT d.day FROM generate_series(1, 30) AS d(day)
    WHERE NOT EXISTS (SELECT 1 FROM public.edition_bill_days b WHERE b.version_id = p_version AND b.day = d.day)
  ), eligible AS (
    SELECT q.scenario_id, q.title, q.description, q.schedule_type, q.default_day
    FROM public.scenarios q
    LEFT JOIN public.scenario_library_metadata m ON m.scenario_id = q.scenario_id AND m.version_id = q.version_id
    WHERE q.version_id = p_version AND (q.persona_intent = p_persona OR q.persona_intent IS NULL)
      AND (m.scenario_id IS NULL OR (m.enabled AND m.engine = 'ordinary'))
      AND NOT EXISTS (SELECT 1 FROM public.scenario_bill_links l WHERE l.version_id = p_version AND l.scenario_id = q.scenario_id)
      AND EXISTS (SELECT 1 FROM public.choices c WHERE c.version_id = p_version AND c.scenario_id = q.scenario_id)
  ), fixed AS (
    SELECT DISTINCT ON (d.day) d.day, q.scenario_id
    FROM available d JOIN eligible q ON q.schedule_type = 'scheduled' AND q.default_day = d.day
    ORDER BY d.day, lower(q.title), q.scenario_id
  ), open_days AS (
    SELECT d.day, row_number() OVER (ORDER BY d.day) AS position
    FROM available d WHERE NOT EXISTS (SELECT 1 FROM fixed f WHERE f.day = d.day)
  ), pool AS (
    SELECT q.scenario_id, row_number() OVER (ORDER BY lower(q.title), q.scenario_id) AS position
    FROM (
      SELECT DISTINCT ON (lower(title), coalesce(description, '')) scenario_id, title
      FROM eligible WHERE schedule_type = 'non_scheduled'
      ORDER BY lower(title), coalesce(description, ''), scenario_id
    ) q
  )
  SELECT f.day, f.scenario_id FROM fixed f
  UNION ALL
  SELECT d.day, q.scenario_id FROM open_days d JOIN pool q USING (position)
$$;

CREATE FUNCTION cms_private.bill_calendar_issues(p_version uuid)
RETURNS TABLE(code text, message text, affected jsonb)
LANGUAGE sql STABLE SET search_path = '' AS $$
  WITH calendar AS (
    SELECT count(*) AS slots FROM public.edition_bill_days d WHERE d.version_id = p_version
  ), households AS (
    SELECT p.persona_id, p.name, count(e.expense_id) AS total, count(e.scheduled_bill_day) AS scheduled
    FROM public.personas p LEFT JOIN public.persona_expenses e USING (version_id, persona_id)
    WHERE p.version_id = p_version GROUP BY p.persona_id, p.name
  )
  SELECT 'EXP-CALENDAR-SIZE', 'Choose six distinct bill days between Day 1 and Day 30.',
    jsonb_build_object('version_id', p_version)
  FROM calendar WHERE slots NOT IN (0, 6)
  UNION ALL
  SELECT 'EXP-CALENDAR-POOL',
    format('%s needs %s random bills for its open slots and has %s.', h.name, c.slots - h.scheduled, h.total - h.scheduled),
    jsonb_build_object('persona_id', h.persona_id, 'name', h.name)
  FROM households h CROSS JOIN calendar c WHERE c.slots > 0 AND h.total < c.slots
  UNION ALL
  SELECT 'EXP-CALENDAR-GROUP-COVERAGE',
    format('%s needs %s more playable group scenarios to fill its non-bill days.', h.name, 30 - c.slots - q.days),
    jsonb_build_object('persona_id', h.persona_id, 'name', h.name)
  FROM households h CROSS JOIN calendar c
  CROSS JOIN LATERAL (SELECT count(*) AS days FROM group_private.edition_scenario_days(p_version, h.persona_id)) q
  WHERE c.slots = 6 AND q.days < 30 - c.slots
  UNION ALL
  SELECT 'EXP-SCENARIO-COLLISION', format('%s is scheduled on reserved bill Day %s.', s.title, d.day),
    jsonb_build_object('scenario_id', s.scenario_id, 'title', s.title, 'day', d.day)
  FROM public.scenarios s JOIN public.edition_bill_days d ON d.version_id = s.version_id AND d.day = s.default_day
  WHERE s.version_id = p_version AND s.schedule_type = 'scheduled'
    AND NOT EXISTS (SELECT 1 FROM public.scenario_bill_links l WHERE l.version_id = p_version AND l.scenario_id = s.scenario_id)
    AND NOT EXISTS (SELECT 1 FROM public.scenario_library_metadata m
      WHERE m.version_id = p_version AND m.scenario_id = s.scenario_id AND m.engine <> 'ordinary')
$$;

REVOKE ALL ON FUNCTION cms_private.has_bill_calendar(uuid), cms_private.draw_bill_schedule(uuid,uuid),
  cms_private.bill_recap_days(uuid,uuid), cms_private.bill_calendar_issues(uuid),
  group_private.edition_scenario_days(uuid,uuid)
FROM PUBLIC, anon, authenticated, service_role;

CREATE FUNCTION public.cms_set_bill_calendar(p_version uuid, p_revision integer, p_days integer[]) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  w cms_private.workspaces;
  blocking_day smallint;
BEGIN
  PERFORM cms_private.require_staff();
  SELECT * INTO STRICT w FROM cms_private.workspaces WHERE version_id = p_version FOR UPDATE;
  IF NOT EXISTS (SELECT 1 FROM public.content_versions
    WHERE version_id = p_version AND cms_managed AND status = 'draft' AND published_at IS NULL) THEN
    RAISE EXCEPTION 'Editable CMS draft required';
  END IF;
  IF w.revision IS DISTINCT FROM p_revision THEN
    RAISE EXCEPTION 'Draft changed. Reload before saving.' USING ERRCODE = '40001';
  END IF;
  IF coalesce(cardinality(p_days), 0) <> 6 OR
    (SELECT count(DISTINCT day) FROM unnest(p_days) AS d(day) WHERE day BETWEEN 1 AND 30) <> 6 THEN
    RAISE EXCEPTION 'Choose six distinct bill days between Day 1 and Day 30.';
  END IF;

  SELECT min(scheduled_bill_day) INTO blocking_day FROM public.persona_expenses
    WHERE version_id = p_version AND scheduled_bill_day <> ALL(p_days);
  IF blocking_day IS NOT NULL THEN
    RAISE EXCEPTION 'Reassign bills scheduled for Day % before removing it.', blocking_day;
  END IF;

  INSERT INTO public.edition_bill_days(version_id, day)
    SELECT p_version, day FROM unnest(p_days) AS d(day) ON CONFLICT DO NOTHING;
  DELETE FROM public.edition_bill_days WHERE version_id = p_version AND day <> ALL(p_days);
  UPDATE cms_private.workspaces SET revision = revision + 1, updated_at = now() WHERE version_id = p_version;
  RETURN w.revision + 1;
END $$;
REVOKE ALL ON FUNCTION public.cms_set_bill_calendar(uuid,integer,integer[]) FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.cms_set_bill_calendar(uuid,integer,integer[]) TO authenticated;

-- Integrate with the installed edition graph and preserve legacy branches of
-- existing entry points. Require each anchor to match exactly once.
DO $integration$
DECLARE
  edit record;
  body text;
  target regprocedure;
  definitions jsonb := '{}'::jsonb;
BEGIN
  FOR edit IN SELECT * FROM (VALUES
    ('cms_private.create_content_draft(uuid,text,uuid)', $a$'choices','persona_expenses'$a$, $b$'choices','edition_bill_days','persona_expenses'$b$),
    ('cms_private.content_snapshot(uuid)', $a$'choices','persona_expenses'$a$, $b$'choices','edition_bill_days','persona_expenses'$b$),
    ('cms_private.copy_content_graph(uuid,uuid,jsonb)', $a$'choices','persona_expenses','statistics','cac_support_effects','scenario_statistics'$a$, $b$'choices','edition_bill_days','persona_expenses','statistics','cac_support_effects','scenario_statistics'$b$),
    ('cms_private.verify_numerical_graph(jsonb,uuid,jsonb)', $a$'scenario_edition_prices','popup_events','cac_edition_facts']$a$, $b$'scenario_edition_prices','popup_events','cac_edition_facts','edition_bill_days']$b$),
    ('cms_private.content_preflight(uuid)', $a$'scenario_edition_prices','popup_events','cac_edition_facts']$a$, $b$'scenario_edition_prices','popup_events','cac_edition_facts','edition_bill_days']$b$),
    ('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)', $a$'public.cac_edition_facts'::regclass]$a$, $b$'public.cac_edition_facts'::regclass,'public.edition_bill_days'::regclass]$b$),
    ('public.cms_delete_draft(uuid,integer)', $a$'public.cac_edition_facts'::regclass,'cms_private.numerical_associations'::regclass]$a$, $b$'public.cac_edition_facts'::regclass,'public.edition_bill_days'::regclass,'cms_private.numerical_associations'::regclass]$b$),
    ('public.cms_delete_draft(uuid,integer)', $a$'public.persona_expenses','public.scenarios'$a$, $b$'public.persona_expenses','public.edition_bill_days','public.scenarios'$b$),
    ('public.cms_read_draft(uuid)', $a$'cac_facts', facts,$a$, $b$'bill_days', ARRAY(SELECT day FROM public.edition_bill_days WHERE version_id = p_version ORDER BY day),
    'cac_facts', facts,$b$),
    ('public.initialize_fresh_bill_schedule()', $a$FROM public.capped_bill_schedule(NEW.persona_id,NEW.version_id) e;$a$,
      $b$FROM cms_private.draw_bill_schedule(NEW.persona_id,NEW.version_id) e;$b$),
    ('public.initialize_fresh_bill_schedule()', $a$IF EXISTS (
   SELECT 1 FROM public.persona_expenses e$a$, $b$IF NOT cms_private.has_bill_calendar(NEW.version_id) AND EXISTS (
   SELECT 1 FROM public.persona_expenses e$b$),
    ('group_private.build_bill_calendar(public.group_sessions,uuid)', $a$select s.session_id, e.expense_id, d.day, e.name, e.amount, e.late_fee_amount
  from public.persona_expenses e
  cross join lateral generate_series(e.first_due_day::integer, 30,
    coalesce(e.repeat_interval_days::integer, 31)) d(day)
  where e.version_id = s.version_id and e.persona_id = household;$a$, $b$select s.session_id, e.expense_id, e.due_day, e.name, e.amount, e.late_fee_amount
  from cms_private.draw_bill_schedule(household, s.version_id) e;$b$),
    ('group_private.build_bill_calendar(public.group_sessions,uuid)', $a$if exists (
    select 1 from group_private.bill_occurrences b$a$, $b$if not cms_private.has_bill_calendar(s.version_id) and exists (
    select 1 from group_private.bill_occurrences b$b$),
    ('group_private.build_bill_calendar(public.group_sessions,uuid)', $a$  insert into public.group_session_questions(session_id, position, scenario_id)
  with bill_days as ($a$, $b$  if cms_private.has_bill_calendar(s.version_id) then
    insert into public.group_session_questions(session_id, position, scenario_id)
    select s.session_id, q.day, q.scenario_id from group_private.edition_scenario_days(s.version_id, household) q
    union all
    select s.session_id, b.due_day, null::uuid from group_private.bill_occurrences b where b.session_id = s.session_id;
  else
  insert into public.group_session_questions(session_id, position, scenario_id)
  with bill_days as ($b$),
    ('group_private.build_bill_calendar(public.group_sessions,uuid)', $a$select s.session_id, due_day, null::uuid from bill_days;$a$,
      $b$select s.session_id, due_day, null::uuid from bill_days;
  end if;$b$),
    ('public.guard_scenario_bill_collision()', $a$IF NEW.schedule_type=$a$,
      $b$IF NOT cms_private.has_bill_calendar(NEW.version_id) AND NEW.schedule_type=$b$),
    ('public.guard_bill_publication()', $a$IF NEW.status='published' AND EXISTS($a$, $b$IF NEW.status='published' AND cms_private.has_bill_calendar(NEW.version_id) THEN
   DECLARE issue record;
   BEGIN
     SELECT * INTO issue FROM cms_private.bill_calendar_issues(NEW.version_id) ORDER BY code, affected::text LIMIT 1;
     IF FOUND THEN RAISE EXCEPTION '%', issue.message; END IF;
   END;
   RETURN NEW;
 END IF;
 IF NEW.status='published' AND EXISTS($b$),
    ('public.individual_scenario_candidates(uuid,uuid,integer,boolean)',
      $a$where s.version_id=v and s.persona_intent=p$a$,
      $b$where s.version_id=v and s.persona_intent=p
    and (not cms_private.has_bill_calendar(v) or not exists (
      select 1 from public.scenario_bill_links l where l.version_id=v and l.scenario_id=s.scenario_id
    ))$b$),
    ('cms_private.publication_route(uuid,uuid,integer)', $a$SELECT 1 FROM public.capped_bill_schedule(p,v) e WHERE e.due_day=d$a$,
      $b$SELECT 1 FROM public.edition_bill_days b WHERE b.version_id=v AND b.day=d
 UNION ALL SELECT 1 FROM public.capped_bill_schedule(p,v) e WHERE NOT cms_private.has_bill_calendar(v) AND e.due_day=d$b$),
    ('cms_private.publication_events(uuid,jsonb)', $a$public.capped_bill_schedule(p.persona_id,v)$a$, $b$cms_private.bill_recap_days(p.persona_id,v)$b$),
    ('cms_private.content_preflight(uuid)', $a$route_snapshot := cms_private.publication_route_snapshot(p_version);$a$,
      $b$FOR x IN SELECT * FROM cms_private.bill_calendar_issues(p_version) LOOP
   f:=f||jsonb_build_array(jsonb_build_object('code',x.code,'severity','blocker',
     'message',x.message,'description',x.message,'basis','Edition calendar',
     'affected',jsonb_build_array(x.affected),'origin','content'));
 END LOOP;
 route_snapshot := cms_private.publication_route_snapshot(p_version);$b$),
    ('cms_private.content_preflight(uuid)', $a$IF e.first_due_day>30 THEN$a$,
      $b$IF NOT cms_private.has_bill_calendar(p_version) AND e.first_due_day>30 THEN$b$),
    ('cms_private.content_preflight(uuid)', $a$AND e.first_due_day<=default_day$a$,
      $b$AND NOT cms_private.has_bill_calendar(p_version) AND e.first_due_day<=default_day$b$),
    ('cms_private.content_preflight(uuid)', $a$AND cardinality(a.days)>1$a$,
      $b$AND NOT cms_private.has_bill_calendar(p_version) AND cardinality(a.days)>1$b$),
    ('public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)',
      $a$'repeat_interval_days','late_fee_amount'))$a$, $b$'repeat_interval_days','late_fee_amount','scheduled_bill_day'))$b$),
    ('public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)',
      $a$FOR entry IN SELECT value FROM jsonb_array_elements(p_expenses) LOOP
    expense := (entry->>'expense_id')::uuid;
    IF expense IS NULL THEN
      expense := gen_random_uuid();$a$,
      $b$SET CONSTRAINTS public.expense_household_reserved_day DEFERRED;
  FOR entry IN SELECT value FROM jsonb_array_elements(p_expenses) LOOP
    expense := (entry->>'expense_id')::uuid;
    IF expense IS NULL THEN
      expense := gen_random_uuid();$b$),
    ('public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)',
      $a$  END LOOP;
  -- Existing copied collisions$a$, $b$    IF entry ? 'scheduled_bill_day' THEN
      UPDATE public.persona_expenses SET scheduled_bill_day = (entry->>'scheduled_bill_day')::smallint
      WHERE expense_id = expense AND persona_id = pid AND version_id = p_version
        AND scheduled_bill_day IS DISTINCT FROM (entry->>'scheduled_bill_day')::smallint;
    END IF;
  END LOOP;
  SET CONSTRAINTS public.expense_household_reserved_day IMMEDIATE;
  -- Existing copied collisions$b$),
    ('public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)',
      $a$IF EXISTS (SELECT 1 FROM public.persona_expenses e JOIN public.scenarios s$a$,
      $b$IF NOT cms_private.has_bill_calendar(p_version) AND EXISTS (SELECT 1 FROM public.persona_expenses e JOIN public.scenarios s$b$)
  ) AS edits(signature, old_text, new_text)
  LOOP
    body := definitions->>edit.signature;
    IF body IS NULL THEN
      target := to_regprocedure(edit.signature);
      body := pg_get_functiondef(target);
      IF EXISTS (SELECT 1 FROM cms_private.publication_runtime_contract
        WHERE to_regprocedure(signature) = target AND definition_hash IS DISTINCT FROM md5(body)) THEN
        RAISE EXCEPTION 'Bill calendar integration requires the reviewed runtime definition of %', edit.signature;
      END IF;
      body := replace(body, E'\r\n', E'\n');
    END IF;
    IF body IS NULL OR (length(body) - length(replace(body, edit.old_text, ''))) <> length(edit.old_text) THEN
      RAISE EXCEPTION 'Review bill calendar integration for % (anchor: %)', edit.signature, left(edit.old_text, 90);
    END IF;
    definitions := definitions || jsonb_build_object(edit.signature, replace(body, edit.old_text, edit.new_text));
  END LOOP;
  FOR body IN SELECT value FROM jsonb_each_text(definitions) LOOP
    EXECUTE body;
  END LOOP;
END $integration$;

UPDATE cms_private.publication_runtime_contract
SET definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
WHERE to_regprocedure(signature) IN ('public.guard_bill_publication()'::regprocedure,
  'public.initialize_fresh_bill_schedule()'::regprocedure, 'public.cms_read_draft(uuid)'::regprocedure,
  'public.guard_scenario_bill_collision()'::regprocedure, 'group_private.build_bill_calendar(public.group_sessions,uuid)'::regprocedure,
  'public.individual_scenario_candidates(uuid,uuid,integer,boolean)'::regprocedure,
  'public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)'::regprocedure);

INSERT INTO cms_private.publication_runtime_contract(signature, definition_hash)
SELECT signature, md5(pg_get_functiondef(signature::regprocedure))
FROM unnest(ARRAY[
  'cms_private.draw_bill_schedule(uuid,uuid)',
  'group_private.edition_scenario_days(uuid,uuid)'
]) AS reviewed(signature);

NOTIFY pgrst, 'reload schema';
COMMIT;
