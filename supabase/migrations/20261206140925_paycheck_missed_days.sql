BEGIN;
SET LOCAL lock_timeout = '5s';

ALTER TABLE public.group_sessions
  ADD COLUMN last_paycheck_missed_days numeric
  CHECK (last_paycheck_missed_days >= 0 AND last_paycheck_missed_days < 'Infinity'::numeric);

-- Keep the saved payment and its explanation in the same transaction.
DO $migration$
DECLARE
  change record;
  target regprocedure;
  definition text;
  expected_hash text;
BEGIN
  FOR change IN SELECT * FROM (VALUES
    ('public.submit_employment_action(uuid,uuid,integer,jsonb)',
      $old$delta:=popup_private.paycheck((s->>'weeklyIncome')::numeric,r.pending_missed_work_days); r.pending_missed_work_days:=0;$old$,
      $new$delta:=popup_private.paycheck((s->>'weeklyIncome')::numeric,r.pending_missed_work_days);$new$),
    ('public.submit_employment_action(uuid,uuid,integer,jsonb)',
      $old$event:=jsonb_build_object('text','Weekly pay received','jobId',r.current_job_id);$old$,
      $new$event:=jsonb_build_object('text','Weekly pay received','jobId',r.current_job_id,'missedDays',r.pending_missed_work_days);
           r.pending_missed_work_days:=0;$new$),
    ('group_private.open_scenario_day()',
      $old$    new.last_paycheck_amount := popup_private.paycheck(new.weekly_income, new.pending_missed_work_days);$old$,
      $new$    new.last_paycheck_missed_days := new.pending_missed_work_days;
    new.last_paycheck_amount := popup_private.paycheck(new.weekly_income, new.pending_missed_work_days);$new$),
    ('group_private.read_session_state(uuid)',
      $old$    'lastPaycheckAmount', s.last_paycheck_amount,$old$,
      $new$    'lastPaycheckAmount', s.last_paycheck_amount,
    'lastPaycheckMissedDays', s.last_paycheck_missed_days,$new$)
  ) AS changes(signature, anchor, replacement)
  LOOP
    target := change.signature::regprocedure;
    definition := pg_get_functiondef(target);
    SELECT definition_hash INTO expected_hash FROM cms_private.publication_runtime_contract
    WHERE to_regprocedure(signature) = target;
    IF FOUND AND expected_hash IS DISTINCT FROM md5(definition) THEN
      RAISE EXCEPTION 'Paycheck runtime contract differs for %', target;
    END IF;
    IF strpos(definition, change.anchor) = 0 THEN
      RAISE EXCEPTION 'Paycheck integration point missing for %', target;
    END IF;
    EXECUTE replace(definition, change.anchor, change.replacement);
    UPDATE cms_private.publication_runtime_contract
    SET definition_hash = md5(pg_get_functiondef(target))
    WHERE to_regprocedure(signature) = target;
  END LOOP;
END
$migration$;

NOTIFY pgrst, 'reload schema';
COMMIT;
