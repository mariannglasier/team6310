-- Run against a Supabase test database with a published CAC household and bill definitions.
-- The simulated users, session, bills, and votes all roll back.
BEGIN;
SET LOCAL lock_timeout = '3s';
DO $smoke$
DECLARE
  host uuid := gen_random_uuid();
  player uuid := gen_random_uuid();
  gid uuid;
  bid uuid := gen_random_uuid();
  household public.personas;
  bill_expense uuid;
  ballot integer;
  result jsonb;
BEGIN
  INSERT INTO auth.users(id,is_anonymous,aud,role) VALUES
    (host,true,'authenticated','authenticated'),(player,true,'authenticated','authenticated');
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',host,'role','authenticated','is_anonymous',true)::text,true);
  result := public.configure_host_group_session(true,60,true);
  gid := (result->>'sessionId')::uuid;
  ASSERT gid IS NOT NULL;
  SELECT p.* INTO STRICT household FROM public.personas p JOIN public.group_sessions s USING(version_id)
    WHERE s.session_id=gid AND p.cac_financial_assistance_amount > 0 ORDER BY p.persona_id LIMIT 1;
  SELECT expense_id INTO STRICT bill_expense FROM public.persona_expenses
    WHERE persona_id=household.persona_id AND version_id=household.version_id LIMIT 1;
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',player,'role','authenticated','is_anonymous',true)::text,true);
  ASSERT public.join_group_session(result->>'joinCode')->>'sessionId'=gid::text;
  UPDATE public.group_participants SET persona_id=household.persona_id,is_ready=true
    WHERE session_id=gid AND user_id=player;
  -- Put the fixture at an overdue bill vote with $1 less than the cash required.
  UPDATE public.group_sessions SET selected_persona_id=household.persona_id, current_question_number=7
    WHERE session_id=gid;
  INSERT INTO group_private.bill_occurrences(bill_id,session_id,expense_id,due_day,name,principal,late_fee,ignored_at)
    VALUES (bid,gid,bill_expense,6,'Verification bill',household.cac_financial_assistance_amount+10,10,now());
  UPDATE public.group_sessions SET status='open',round_type='scenario',round_state='voting',
    round_deadline=now()+interval '1 minute',active_bill_id=bid,shared_balance=19,expenses_charged=0
    WHERE session_id=gid RETURNING bill_vote_round INTO ballot;
  result := public.vote_group_bill(gid,bid,ballot,'cac');
  ASSERT result->'activeBill'->>'selectedChoice'='cac';
  BEGIN
    PERFORM public.control_group_bill(gid,bid,ballot,'confirm');
    ASSERT false, 'Participants cannot confirm group payments';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',host,'role','authenticated','is_anonymous',true)::text,true);
  result := public.control_group_bill(gid,bid,ballot,'end_voting');
  ASSERT result->'activeBill'->>'cacVotes'='1';
  ASSERT public.control_group_bill(gid,bid,ballot,'confirm')->>'error' LIKE '%Reopen voting%';
  ASSERT (SELECT shared_balance=19 AND cac_assistance_balance=household.cac_financial_assistance_amount FROM public.group_sessions WHERE session_id=gid);
  ASSERT (SELECT paid_day IS NULL FROM group_private.bill_occurrences WHERE bill_id=bid);

  UPDATE public.group_sessions SET shared_balance=20 WHERE session_id=gid;
  result := public.control_group_bill(gid,bid,ballot,'confirm');
  ASSERT (result->>'sharedBalance')::numeric=0 AND (result->>'cacAssistanceBalance')::numeric=0;
  ASSERT (result->>'expensesCharged')::numeric=20;
  ASSERT (result->'resolvedBills'->0->>'cacAssistanceUsed')::numeric=household.cac_financial_assistance_amount;
  ASSERT public.control_group_bill(gid,bid,ballot,'confirm')->>'error' IS NOT NULL;
END
$smoke$;
ROLLBACK;
