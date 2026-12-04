BEGIN;
SET LOCAL lock_timeout = '5s';

-- Run IDs supply an independent draw for each new run. Both modes save the
-- selected expense IDs and days as occurrences, so retries keep their draw.
CREATE FUNCTION public.draw_bill_schedule(p_persona uuid, p_version uuid, p_seed uuid)
RETURNS TABLE(expense_id uuid,due_day integer,amount numeric,version_id uuid,name text,late_fee_amount numeric)
LANGUAGE sql STABLE SET search_path = '' AS $$
 WITH pool AS (
  SELECT e.*, EXISTS (
   SELECT 1 FROM public.scenario_bill_links l
   JOIN public.scenario_library_metadata m USING (version_id, scenario_id)
   WHERE l.version_id=e.version_id AND l.expense_id=e.expense_id AND m.library_key='D006'
  ) AS is_rent
  FROM public.persona_expenses e
  WHERE e.persona_id=p_persona AND e.version_id=p_version
 ), rent AS (
  SELECT * FROM pool WHERE is_rent ORDER BY expense_id LIMIT 1
 ), flexible AS (
  SELECT *, row_number() OVER (
   ORDER BY md5(p_seed::text || ':' || expense_id::text), expense_id
  ) AS slot
  FROM pool WHERE NOT is_rent
 ), slots AS (
  SELECT day, slot FROM unnest(ARRAY[4,11,16,23,29]) WITH ORDINALITY AS s(day,slot)
 )
 SELECT r.expense_id,6,r.amount,r.version_id,r.name,r.late_fee_amount FROM rent r
 UNION ALL
 SELECT f.expense_id,s.day,f.amount,f.version_id,f.name,f.late_fee_amount
 FROM flexible f JOIN slots s USING (slot)
$$;
REVOKE ALL ON FUNCTION public.draw_bill_schedule(uuid,uuid,uuid)
 FROM PUBLIC, anon, authenticated, service_role;

-- CMS Review needs a stable representative draw with the same occupied days.
CREATE OR REPLACE FUNCTION public.capped_bill_schedule(p_persona uuid,p_version uuid)
RETURNS TABLE(expense_id uuid,due_day integer,amount numeric,version_id uuid,name text,late_fee_amount numeric)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT * FROM public.draw_bill_schedule(p_persona,p_version,p_persona)
$$;
COMMENT ON FUNCTION public.capped_bill_schedule(uuid,uuid) IS
 'Returns a deterministic representative draw for the CMS calendar. Runtime bills are drawn and saved with the run ID.';

CREATE OR REPLACE FUNCTION public.guard_scenario_bill_collision() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM 1 FROM public.content_versions WHERE version_id=NEW.version_id FOR SHARE;
 IF NEW.schedule_type='scheduled' AND EXISTS (
   SELECT 1 FROM public.capped_bill_schedule(NEW.persona_intent,NEW.version_id) b
   WHERE b.due_day=NEW.default_day
 ) THEN RAISE EXCEPTION 'Bill and ordinary scenario schedule collision'; END IF;
 RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.guard_bill_publication() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF NEW.status='published' AND EXISTS (
   SELECT 1 FROM public.scenarios s
   CROSS JOIN LATERAL public.capped_bill_schedule(s.persona_intent, s.version_id) b
   WHERE s.version_id=NEW.version_id AND s.schedule_type='scheduled' AND b.due_day=s.default_day
 ) THEN RAISE EXCEPTION 'Bill and ordinary scenario schedule collision'; END IF;
 RETURN NEW;
END $$;

DO $migration$
DECLARE
 definition text;
 initializer regprocedure := 'public.initialize_fresh_bill_schedule()'::regprocedure;
 group_builder regprocedure := 'group_private.build_bill_calendar(public.group_sessions,uuid)'::regprocedure;
 group_source constant text := $old$  select s.session_id, e.expense_id, d.day, e.name, e.amount, e.late_fee_amount
  from public.persona_expenses e
  cross join lateral generate_series(e.first_due_day::integer, 30,
    coalesce(e.repeat_interval_days::integer, 31)) d(day)
  where e.version_id = s.version_id and e.persona_id = household;$old$;
 old_review constant text := 'AND e.first_due_day<=default_day AND (e.first_due_day=default_day OR (e.repeat_interval_days IS NOT NULL AND (default_day-e.first_due_day)%nullif(e.repeat_interval_days,0)=0))';
BEGIN
 definition := replace(pg_get_functiondef(initializer), E'\r\n', E'\n');
 IF strpos(definition,'FROM public.capped_bill_schedule(NEW.persona_id,NEW.version_id) e;')=0
 OR strpos(definition,'CROSS JOIN LATERAL generate_series(e.first_due_day::integer,30,')=0 THEN
  RAISE EXCEPTION 'Unexpected individual bill initializer';
 END IF;
 definition := replace(definition,
  $old$   SELECT 1 FROM public.persona_expenses e
   CROSS JOIN LATERAL generate_series(e.first_due_day::integer,30,
     coalesce(e.repeat_interval_days::integer,31)) d(day)
   JOIN public.scenarios s ON s.version_id=e.version_id AND s.persona_intent=e.persona_id
     AND s.schedule_type='scheduled' AND s.default_day=d.day
   WHERE e.persona_id=NEW.persona_id AND e.version_id=NEW.version_id$old$,
  $new$   SELECT 1 FROM public.capped_bill_schedule(NEW.persona_id,NEW.version_id) b
   JOIN public.scenarios s ON s.version_id=b.version_id AND s.persona_intent=NEW.persona_id
     AND s.schedule_type='scheduled' AND s.default_day=b.due_day$new$);
 IF strpos(definition,'d(day)')>0 THEN RAISE EXCEPTION 'Unexpected bill collision check'; END IF;
 EXECUTE replace(definition,'FROM public.capped_bill_schedule(NEW.persona_id,NEW.version_id) e;',
  'FROM public.draw_bill_schedule(NEW.persona_id,NEW.version_id,NEW.playthrough_id) e;');

 definition := replace(pg_get_functiondef(group_builder), E'\r\n', E'\n');
 IF strpos(definition,group_source)=0 THEN RAISE EXCEPTION 'Unexpected group bill calendar'; END IF;
 EXECUTE replace(definition,group_source,
  $new$  select s.session_id, e.expense_id, e.due_day, e.name, e.amount, e.late_fee_amount
  from public.draw_bill_schedule(household,s.version_id,s.session_id) e;$new$);

 definition := pg_get_functiondef('cms_private.content_preflight(uuid)'::regprocedure);
 IF strpos(definition,old_review)=0 THEN RAISE EXCEPTION 'Unexpected CMS bill review'; END IF;
 definition := replace(definition,old_review,
  'AND EXISTS (SELECT 1 FROM public.capped_bill_schedule(e.persona_id,p_version) b WHERE b.due_day=public.scenarios.default_day AND b.expense_id=e.expense_id)');
 definition := replace(definition,
  $old$  IF e.first_due_day>30 THEN f:=f||jsonb_build_array(cms_private.publication_finding('EXP-OUTSIDE-CALENDAR',jsonb_build_array(to_jsonb(e)))); END IF;$old$,'');
 EXECUTE definition;

 UPDATE cms_private.publication_runtime_contract
 SET definition_hash=md5(pg_get_functiondef(to_regprocedure(signature)))
 WHERE to_regprocedure(signature) IN (
  initializer, group_builder, 'public.capped_bill_schedule(uuid,uuid)'::regprocedure,
  'public.guard_bill_publication()'::regprocedure,
  'public.guard_scenario_bill_collision()'::regprocedure
 );
END
$migration$;

COMMIT;
