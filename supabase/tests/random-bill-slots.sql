-- Run against a disposable Supabase database with the published bill library.
\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
 actor uuid := gen_random_uuid();
 p record;
 run_id uuid;
 group_id uuid;
 session public.group_sessions;
 result text;
 days constant integer[] := ARRAY[4,6,11,16,23,29];
BEGIN
 INSERT INTO auth.users(id,is_anonymous,aud,role) VALUES(actor,true,'authenticated','authenticated');
 PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',actor,'role','authenticated','is_anonymous',true)::text,true);
 group_id := (public.configure_host_group_session(true,60,false)->>'sessionId')::uuid;
 SELECT * INTO STRICT session FROM public.group_sessions WHERE session_id=group_id;
 FOR p IN
  SELECT * FROM public.personas WHERE version_id=session.version_id
 LOOP
  run_id := public.start_individual_playthrough(p.persona_id);
  ASSERT (
   SELECT array_agg(due_day::integer ORDER BY due_day)=days AND count(DISTINCT expense_id)=6
   FROM public.playthrough_expenses WHERE playthrough_id=run_id
  ), 'An individual run must save six distinct bills on the fixed days';
  ASSERT EXISTS (
   SELECT 1 FROM public.playthrough_expenses e
   JOIN public.scenario_bill_links l USING (expense_id,version_id)
   JOIN public.scenario_library_metadata m USING (version_id,scenario_id)
   WHERE e.playthrough_id=run_id AND e.due_day=6 AND m.library_key='D006'
  ), 'Rent must stay on Day 6';
  ASSERT NOT EXISTS (
   (SELECT expense_id,due_day::integer,amount_due,version_id,name_snapshot,late_fee_amount
    FROM public.playthrough_expenses WHERE playthrough_id=run_id)
   EXCEPT ALL
   (SELECT * FROM public.draw_bill_schedule(p.persona_id,p.version_id,run_id))
  ), 'The saved bill IDs, amounts, and fees must match the run draw';
  ASSERT (
   SELECT count(DISTINCT d.expense_id) =
     (SELECT count(*) FROM public.persona_expenses e WHERE e.persona_id=p.persona_id AND e.version_id=p.version_id)
   FROM generate_series(1,128) n
   CROSS JOIN LATERAL public.draw_bill_schedule(p.persona_id,p.version_id,md5(n::text)::uuid) d
  ), 'All configured bills must be reachable across draws';
  result := group_private.build_bill_calendar(session,p.persona_id);
  ASSERT result IS NULL, result;
  ASSERT (
   SELECT array_agg(due_day ORDER BY due_day)=days AND count(DISTINCT expense_id)=6
   FROM group_private.bill_occurrences WHERE session_id=group_id
  ), 'Group play must use the same six slots';
  ASSERT NOT EXISTS (
   (SELECT expense_id,due_day,principal,session.version_id,name,late_fee
    FROM group_private.bill_occurrences WHERE session_id=group_id)
   EXCEPT ALL
   (SELECT * FROM public.draw_bill_schedule(p.persona_id,p.version_id,group_id))
  ), 'The group calendar must save its shared draw';
  DELETE FROM group_private.bill_occurrences WHERE session_id=group_id;
 END LOOP;
 ASSERT NOT has_function_privilege('authenticated','public.draw_bill_schedule(uuid,uuid,uuid)','EXECUTE');
END $test$;
ROLLBACK;
