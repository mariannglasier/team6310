-- Run on a disposable local CMS database whose latest published edition
-- has at least one household with more than six configured bill occurrences.
\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
 actor uuid := gen_random_uuid();
 p record;
 run_id uuid;
 checked_uncapped boolean := false;
BEGIN
 INSERT INTO auth.users(id,is_anonymous,aud,role) VALUES(actor,true,'authenticated','authenticated');
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',actor,'role','authenticated','is_anonymous',true)::text,true);
 FOR p IN
  SELECT * FROM public.personas WHERE version_id=(
   SELECT version_id FROM public.content_versions WHERE status='published' ORDER BY version_number DESC LIMIT 1
  )
 LOOP
  run_id := public.start_individual_playthrough(p.persona_id);
  ASSERT NOT EXISTS (
   WITH expected AS MATERIALIZED (
    SELECT e.expense_id,d.day,e.amount,e.version_id,e.name,e.late_fee_amount
    FROM public.persona_expenses e
    CROSS JOIN LATERAL generate_series(e.first_due_day::integer,30,coalesce(e.repeat_interval_days::integer,31)) d(day)
    WHERE e.persona_id=p.persona_id AND e.version_id=p.version_id
   ), actual AS MATERIALIZED (
    SELECT expense_id,due_day::integer,amount_due,version_id,name_snapshot,late_fee_amount
    FROM public.playthrough_expenses WHERE playthrough_id=run_id
   )
   (TABLE expected EXCEPT ALL TABLE actual)
   UNION ALL
   (TABLE actual EXCEPT ALL TABLE expected)
  ), 'New run must receive the full configured schedule, including amounts and fees';
  checked_uncapped := checked_uncapped OR (
   SELECT count(*)>6 FROM public.playthrough_expenses WHERE playthrough_id=run_id
  );
 END LOOP;
 ASSERT checked_uncapped, 'Fixture must exercise a new run receiving more than six bills';
 ASSERT NOT has_function_privilege('authenticated','public.capped_bill_schedule(uuid,uuid)','EXECUTE');
END $test$;
ROLLBACK;
