BEGIN;
SET LOCAL lock_timeout = '5s';

ALTER TABLE public.personas ADD COLUMN cac_financial_assistance_amount numeric;

-- Assistance funding does not change wage or bill input associations.
DO $numerical$
DECLARE
  definition text := pg_get_functiondef('cms_private.invalidate_household_associations()'::regprocedure);
  context_fields constant text := 'ARRAY[''name'',''persona_id'',''version_id'']';
BEGIN
  IF strpos(definition, context_fields) = 0 THEN
    RAISE EXCEPTION 'Numerical household context integration point missing';
  END IF;
  EXECUTE replace(definition, context_fields,
    'ARRAY[''name'',''persona_id'',''version_id'',''cac_financial_assistance_amount'']');
END
$numerical$;

-- Seed only the new field while holding the table lock for this migration.
ALTER TABLE public.personas DISABLE TRIGGER personas_library_immutable;
ALTER TABLE public.personas DISABLE TRIGGER cms_content_guard;
UPDATE public.personas SET cac_financial_assistance_amount = CASE lower(btrim(name))
  WHEN 'alex' THEN 900 WHEN 'jordan' THEN 1300
  WHEN 'patricia' THEN 900 WHEN 'sofia' THEN 800 ELSE 0 END;
ALTER TABLE public.personas ENABLE TRIGGER cms_content_guard;
ALTER TABLE public.personas ENABLE TRIGGER personas_library_immutable;

ALTER TABLE public.personas
  ALTER COLUMN cac_financial_assistance_amount SET DEFAULT 0,
  ALTER COLUMN cac_financial_assistance_amount SET NOT NULL,
  ADD CHECK (cac_financial_assistance_amount >= 0
    AND cac_financial_assistance_amount < 10000000000
    AND cac_financial_assistance_amount = round(cac_financial_assistance_amount, 2));
ALTER TABLE public.playthroughs ADD COLUMN cac_assistance_balance numeric
  CHECK (cac_assistance_balance IS NULL OR (cac_assistance_balance >= 0 AND cac_support_enabledabled IS TRUE));
ALTER TABLE public.group_sessions ADD COLUMN cac_assistance_balance numeric
  CHECK (cac_assistance_balance IS NULL OR (cac_assistance_balance >= 0 AND cac_support_enabled IS TRUE));
ALTER TABLE public.playthrough_expenses ADD COLUMN cac_assistance_used numeric
  CHECK (cac_assistance_used IS NULL OR (cac_assistance_used >= 0 AND paid_with_cac AND paid_at IS NOT NULL));
ALTER TABLE group_private.bill_occurrences ADD COLUMN cac_assistance_used numeric
  CHECK (cac_assistance_used IS NULL OR (cac_assistance_used >= 0 AND paid_day IS NOT NULL));
ALTER TABLE group_private.bill_votes DROP CONSTRAINT bill_votes_choice_check,
  ADD CONSTRAINT bill_votes_choice_check CHECK (choice IN ('pay', 'ignore', 'cac'));

-- NULL on a started CAC game identifies sessions using the original rules.
CREATE FUNCTION public.initialize_individual_cac_assistance() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.cac_assistance_balance := NULL;
  ELSIF OLD.cac_support_enabledabled IS NULL AND NEW.cac_support_enabledabled IS TRUE THEN
    SELECT p.cac_financial_assistance_amount INTO STRICT NEW.cac_assistance_balance
    FROM public.personas p WHERE p.persona_id = NEW.persona_id AND p.version_id = NEW.version_id;
  END IF;
  RETURN NEW;
END
$$;

CREATE FUNCTION group_private.initialize_cac_assistance() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.cac_assistance_balance := CASE WHEN NEW.cac_support_enabled THEN 0 END;
  ELSIF OLD.cac_assistance_balance IS NOT NULL
    AND OLD.selected_persona_id IS NULL AND NEW.selected_persona_id IS NOT NULL THEN
    SELECT p.cac_financial_assistance_amount INTO STRICT NEW.cac_assistance_balance
    FROM public.personas p WHERE p.persona_id = NEW.selected_persona_id AND p.version_id = NEW.version_id;
  END IF;
  RETURN NEW;
END
$$;

CREATE TRIGGER initialize_individual_cac_assistance
BEFORE INSERT OR UPDATE OF cac_support_enabledabled ON public.playthroughs
FOR EACH ROW EXECUTE FUNCTION public.initialize_individual_cac_assistance();

CREATE TRIGGER initialize_group_cac_assistance
BEFORE INSERT OR UPDATE OF selected_persona_id ON public.group_sessions
FOR EACH ROW EXECUTE FUNCTION group_private.initialize_cac_assistance();

REVOKE ALL ON FUNCTION public.initialize_individual_cac_assistance(),
  group_private.initialize_cac_assistance() FROM PUBLIC, anon, authenticated, service_role;

DO $migration$
DECLARE
  change record;
  target regprocedure;
  definition text;
BEGIN
  FOR change IN SELECT * FROM (VALUES
    ('public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)',
      '(''name'',''description'',''general_starting_balance'',''has_english_skills'',''has_computer_skills''))',
      '(''name'',''description'',''general_starting_balance'',''has_english_skills'',''has_computer_skills'',''cac_financial_assistance_amount''))'),
    ('public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)',
      '  updated := jsonb_populate_record(prior, p_fields);',
      $field$  IF p_fields ? 'cac_financial_assistance_amount' THEN
    PERFORM cms_private.persona_money(p_fields->'cac_financial_assistance_amount');
  END IF;
  updated := jsonb_populate_record(prior, p_fields);$field$),
    ('public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)',
      'weekly_income,starting_job_id,has_english_skills,has_computer_skills)',
      'weekly_income,starting_job_id,has_english_skills,has_computer_skills,cac_financial_assistance_amount)'),
    ('public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)',
      '0,NULL,updated.has_english_skills,updated.has_computer_skills);',
      '0,NULL,updated.has_english_skills,updated.has_computer_skills,coalesce(updated.cac_financial_assistance_amount,0));'),
    ('public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)',
      'general_starting_balance = updated.general_starting_balance,',
      'general_starting_balance = updated.general_starting_balance, cac_financial_assistance_amount = updated.cac_financial_assistance_amount,'),
    ('public.guard_bill_occurrence_snapshot()',
      'NEW.payment_balance_after,NEW.ignored_at)',
      'NEW.payment_balance_after,NEW.ignored_at,NEW.paid_with_cac,NEW.cac_assistance_used)'),
    ('public.guard_bill_occurrence_snapshot()',
      'OLD.payment_balance_after,OLD.ignored_at)',
      'OLD.payment_balance_after,OLD.ignored_at,OLD.paid_with_cac,OLD.cac_assistance_used)')
  ) changes(signature, anchor, replacement)
  LOOP
    target := change.signature::regprocedure;
    definition := pg_get_functiondef(target);
    IF strpos(definition, change.anchor) = 0 THEN
      RAISE EXCEPTION 'CAC assistance integration point missing for %: %', target, change.anchor;
    END IF;
    EXECUTE replace(definition, change.anchor, change.replacement);
  END LOOP;
END
$migration$;

CREATE OR REPLACE FUNCTION public.pay_bill_with_cac(p_run_id uuid, p_occurrence_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  run public.playthroughs%ROWTYPE;
  bill public.playthrough_expenses%ROWTYPE;
  total_due numeric;
  assistance_used numeric;
  cash_due numeric := 0;
BEGIN
  IF auth.uid() IS NULL OR NOT (
    coalesce((auth.jwt()->>'is_anonymous')::boolean, false) OR public.is_cac_staff()
  ) THEN
    RAISE EXCEPTION 'Participant authentication required';
  END IF;

  SELECT * INTO run FROM public.playthroughs
    WHERE playthrough_id = p_run_id AND owner_user_id = auth.uid() FOR UPDATE;
  IF NOT FOUND OR run.session_id IS NOT NULL OR run.cac_support_enabledabled IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'CAC bill assistance unavailable';
  END IF;

  SELECT * INTO bill FROM public.playthrough_expenses
    WHERE playthrough_expense_id = p_occurrence_id
      AND playthrough_id = run.playthrough_id AND version_id = run.version_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Bill unavailable';
  END IF;
  IF bill.paid_at IS NOT NULL THEN
    RETURN jsonb_build_object('run', to_jsonb(run), 'bill', to_jsonb(bill));
  END IF;
  IF run.status IS DISTINCT FROM 'active' OR run.employment_state->>'stage' IS DISTINCT FROM 'day'
    OR run.current_day IS NULL OR run.current_day NOT BETWEEN bill.due_day AND 30
    OR run.current_balance IS NULL OR run.current_balance < 0
    OR run.current_balance >= 'Infinity'::numeric
    OR run.current_balance <> round(run.current_balance, 2) THEN
    RAISE EXCEPTION 'Bill payment unavailable';
  END IF;

  IF run.cac_assistance_balance IS NOT NULL THEN
    IF run.cac_assistance_balance = 0 THEN
      RAISE EXCEPTION 'CAC financial assistance is exhausted';
    END IF;
    total_due := bill.amount_due + CASE WHEN bill.ignored_at IS NULL THEN 0 ELSE bill.late_fee_amount END;
    assistance_used := least(run.cac_assistance_balance, total_due);
    cash_due := total_due - assistance_used;
    IF run.current_balance < cash_due THEN
      RAISE EXCEPTION 'Insufficient funds to pay this bill in full';
    END IF;
  END IF;

  UPDATE public.playthrough_expenses
    SET paid_at = clock_timestamp(), paid_day = run.current_day,
        payment_balance_after = run.current_balance - cash_due,
        paid_with_cac = true, cac_assistance_used = assistance_used
    WHERE playthrough_expense_id = bill.playthrough_expense_id
    RETURNING * INTO bill;

  UPDATE public.playthroughs
    SET current_balance = run.current_balance - cash_due,
        cac_assistance_balance = run.cac_assistance_balance - assistance_used,
        employment_state = jsonb_set(employment_state, '{assistanceUsed}', 'true'::jsonb)
    WHERE playthrough_id = run.playthrough_id
    RETURNING * INTO run;

  RETURN jsonb_build_object('run', to_jsonb(run), 'bill', to_jsonb(bill));
END;
$function$;

CREATE OR REPLACE FUNCTION group_private.vote_bill(p_session_id uuid, p_bill_id uuid, p_round integer, p_choice text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  s public.group_sessions;
  member_id uuid;
begin
  if auth.uid() is null or coalesce((auth.jwt()->>'is_anonymous')::boolean, false) is not true then
    raise exception 'Anonymous session required' using errcode = '42501';
  end if;
  select * into s from public.group_sessions where session_id = p_session_id for update;
  select participant_id into member_id from public.group_participants
    where session_id = p_session_id and user_id = auth.uid();
  if member_id is null then raise exception 'Vote denied' using errcode = '42501'; end if;
  if s.status <> 'open' or s.round_state <> 'voting'
     or s.round_deadline is null or s.round_deadline <= clock_timestamp()
     or s.active_bill_id is distinct from p_bill_id or s.active_bill_id is null
     or s.bill_vote_round is distinct from p_round
     or p_choice is null or (p_choice not in ('pay', 'ignore')
       and not (p_choice = 'cac' and coalesce(s.cac_assistance_balance, 0) > 0)) then
    return jsonb_build_object('error', 'This bill vote is unavailable.');
  end if;
  insert into group_private.bill_votes(session_id, bill_id, participant_id, choice)
  values (p_session_id, p_bill_id, member_id, p_choice)
  on conflict (session_id, bill_id, participant_id) do update set choice = excluded.choice;
  return group_private.read_session_state(p_session_id);
end
$function$;

CREATE OR REPLACE FUNCTION group_private.control_bill(p_session_id uuid, p_bill_id uuid, p_round integer, p_action text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  s public.group_sessions;
  b group_private.bill_occurrences;
  next_bill uuid;
  pay_votes integer;
  ignore_votes integer;
  cac_votes integer;
  assistance_used numeric;
  settlement numeric;
  starts_vote boolean := false;
begin
  if auth.uid() is null or coalesce((auth.jwt()->>'is_anonymous')::boolean, false) is not true then
    raise exception 'Anonymous session required' using errcode = '42501';
  end if;
  select * into s from public.group_sessions where session_id = p_session_id for update;
  if s.session_id is null or s.host_user_id is distinct from auth.uid() then
    raise exception 'Session control denied' using errcode = '42501';
  end if;
  if s.popup_awaiting_id is not null or s.status <> 'open' or s.round_type <> 'scenario' then
    return jsonb_build_object('error', 'Bills are unavailable right now.');
  end if;
  select * into b from group_private.bill_occurrences where bill_id = p_bill_id and session_id = p_session_id;
  if b.bill_id is null or b.paid_day is not null then
    return jsonb_build_object('error', 'This bill is unavailable.');
  end if;
  if p_action = 'open_overdue' then
    if s.scenario_receipt->>'scenarioId'=s.current_scenario_id::text
       and (s.scenario_receipt->>'endsRun')::boolean then
      return jsonb_build_object('error', 'This household has reached the end of the run.');
    end if;
    if s.active_bill_id is not null or s.round_state <> 'results'
       or s.bill_vote_round is distinct from p_round
       or b.ignored_at is null or b.due_day >= s.current_question_number then
      return jsonb_build_object('error', 'This overdue bill cannot be opened right now.');
    end if;
    delete from group_private.bill_votes where bill_id = b.bill_id;
    next_bill := b.bill_id;
    starts_vote := true;
  elsif s.active_bill_id is distinct from p_bill_id or s.bill_vote_round is distinct from p_round then
    return jsonb_build_object('error', 'This bill vote has changed. Refresh the session and try again.');
  elsif p_action = 'end_voting' and s.round_state = 'voting' then
    update public.group_sessions set round_state = 'results', round_deadline = null where session_id = p_session_id;
    return group_private.read_session_state(p_session_id);
  elsif p_action = 'reopen' and s.round_state = 'results' then
    delete from group_private.bill_votes where bill_id = b.bill_id;
    next_bill := b.bill_id;
    starts_vote := true;
  elsif p_action = 'confirm' and s.round_state = 'results' then
    select count(*) filter (where choice = 'pay'), count(*) filter (where choice = 'ignore'),
           count(*) filter (where choice = 'cac')
    into pay_votes, ignore_votes, cac_votes from group_private.bill_votes where bill_id = b.bill_id;
    if (pay_votes = ignore_votes and pay_votes >= cac_votes)
       or (pay_votes = cac_votes and pay_votes >= ignore_votes)
       or (ignore_votes = cac_votes and ignore_votes >= pay_votes) then
      return jsonb_build_object('error', 'There is no winning option. Reopen voting to try again.');
    end if;
    if greatest(pay_votes, cac_votes) > ignore_votes then
      settlement := b.principal + case when b.ignored_at is null then 0 else b.late_fee end;
      if cac_votes > pay_votes then
        if coalesce(s.cac_assistance_balance, 0) = 0 then
          return jsonb_build_object('error', 'CAC financial assistance is exhausted. Reopen voting.');
        end if;
        assistance_used := least(s.cac_assistance_balance, settlement);
        settlement := settlement - assistance_used;
      end if;
      if s.shared_balance is null or s.shared_balance < settlement then
        return jsonb_build_object('error', 'The household cannot afford this bill. Reopen voting to consider Ignore.');
      end if;
      s.shared_balance := s.shared_balance - settlement;
      s.cac_assistance_balance := s.cac_assistance_balance - coalesce(assistance_used, 0);
      update group_private.bill_occurrences
      set paid_day = s.current_question_number, cac_assistance_used = assistance_used
      where bill_id = b.bill_id;
    else
      update group_private.bill_occurrences set ignored_at = coalesce(ignored_at, now()) where bill_id = b.bill_id;
    end if;
    if b.due_day = s.current_question_number then
      select bill_id into next_bill from group_private.bill_occurrences
      where session_id = p_session_id and due_day = s.current_question_number
        and paid_day is null and ignored_at is null order by name, bill_id limit 1;
      starts_vote := next_bill is not null;
    end if;
  else
    return jsonb_build_object('error', 'This bill action is unavailable.');
  end if;

  update public.group_sessions
  set shared_balance = s.shared_balance,
      cac_assistance_balance = s.cac_assistance_balance,
      expenses_charged = expenses_charged + coalesce(settlement,0),
      active_bill_id = next_bill,
      bill_vote_round = bill_vote_round + case when starts_vote then 1 else 0 end,
      round_state = case when starts_vote then 'voting' else 'results' end,
      round_deadline = case when starts_vote then clock_timestamp() + make_interval(secs => s.decision_duration_seconds) end
  where session_id = p_session_id;
  return group_private.read_session_state(p_session_id);
end
$function$;

CREATE OR REPLACE FUNCTION group_private.bill_snapshot(s public.group_sessions)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'cacAssistanceBalance', s.cac_assistance_balance,

    'upcomingBills', coalesce((
      select jsonb_agg(jsonb_build_object(
        'billId', b.bill_id, 'name', b.name, 'amount', b.principal, 'dueDay', b.due_day
      ) order by b.due_day, b.name, b.bill_id)
      from (
        select bill_id, name, principal, due_day
        from group_private.bill_occurrences
        where session_id = s.session_id and due_day >= s.current_question_number
          and paid_day is null and ignored_at is null
        order by due_day, name, bill_id
        limit 3
      ) b
    ), '[]'::jsonb),
    'isBillDay', exists (select 1 from group_private.bill_occurrences b
      where b.session_id = s.session_id and b.due_day = s.current_question_number),
    'resolvedBills', coalesce((
      select jsonb_agg(jsonb_build_object('billId', b.bill_id, 'name', b.name,
        'paid', b.paid_day is not null, 'dueDay', b.due_day,
        'cacAssistanceUsed', b.cac_assistance_used,
        'total', b.principal + case when b.ignored_at is null then 0 else b.late_fee end)
        order by b.name, b.bill_id)
      from group_private.bill_occurrences b where b.session_id = s.session_id
        and (b.paid_day = s.current_question_number
          or (b.due_day = s.current_question_number and b.ignored_at is not null))
    ), '[]'::jsonb),
    'activeBill', (
      select jsonb_build_object(
        'billId', b.bill_id, 'name', b.name, 'dueDay', b.due_day,
        'principal', b.principal, 'lateFee', b.late_fee,
        'total', b.principal + case when b.ignored_at is null then 0 else b.late_fee end,
        'round', s.bill_vote_round,
        'payVotes', case when s.round_state = 'results' then
          (select count(*) from group_private.bill_votes v where v.bill_id = b.bill_id and v.choice = 'pay') end,
        'cacVotes', case when s.round_state = 'results' and s.cac_assistance_balance is not null then
          (select count(*) from group_private.bill_votes v where v.bill_id = b.bill_id and v.choice = 'cac') end,
        'ignoreVotes', case when s.round_state = 'results' then
          (select count(*) from group_private.bill_votes v where v.bill_id = b.bill_id and v.choice = 'ignore') end,
        'selectedChoice', (select v.choice from group_private.bill_votes v
          join public.group_participants p using (session_id, participant_id)
          where v.bill_id = b.bill_id and p.user_id = auth.uid()),
        'voteCount', (select count(*) from group_private.bill_votes v where v.bill_id = b.bill_id))
      from group_private.bill_occurrences b where b.bill_id = s.active_bill_id and s.status = 'open'
    ),
    'overdueBills', coalesce((
      select jsonb_agg(jsonb_build_object('billId', b.bill_id, 'name', b.name,
        'dueDay', b.due_day, 'principal', b.principal, 'lateFee', b.late_fee,
        'total', b.principal + b.late_fee) order by b.due_day, b.name, b.bill_id)
      from group_private.bill_occurrences b where b.session_id = s.session_id
        and b.paid_day is null and b.ignored_at is not null and b.due_day < s.current_question_number
    ), '[]'::jsonb),
    'unpaidBillTotal', coalesce((
      select sum(b.principal + case when b.ignored_at is null then 0 else b.late_fee end)
      from group_private.bill_occurrences b where b.session_id = s.session_id
        and b.paid_day is null and b.due_day <= s.current_question_number
    ), 0)
  )
$function$;

UPDATE cms_private.publication_runtime_contract
SET definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
WHERE to_regprocedure(signature) IN (
  'public.cms_save_persona_bundle(uuid,integer,uuid,uuid,jsonb,jsonb)'::regprocedure,
  'public.guard_bill_occurrence_snapshot()'::regprocedure,
  'cms_private.invalidate_household_associations()'::regprocedure,
  'public.pay_bill_with_cac(uuid,uuid)'::regprocedure,
  'group_private.vote_bill(uuid,uuid,integer,text)'::regprocedure,
  'group_private.control_bill(uuid,uuid,integer,text)'::regprocedure,
  'group_private.bill_snapshot(public.group_sessions)'::regprocedure
);

NOTIFY pgrst, 'reload schema';
COMMIT;
