begin;

alter table public.group_sessions
  add column job_intro_pending boolean not null default false,
  add column starting_balance numeric,
  add column income_received numeric,
  add column expenses_charged numeric;

-- Count each applied popup separately. Several invisible effects and a payday
-- can occur in the same transition, so the net balance change is insufficient.
alter type popup_private.day_effects
  add attribute income_received numeric,
  add attribute expenses_charged numeric;

do $migration$
declare
  change record;
  target regprocedure;
  definition text;
begin
  for change in
    select * from (values
      ('group_private.control_session(uuid,text)',
        'round_state=''voting'',current_question_number=0,current_scenario_id=null,' || chr(10)
          || '      round_deadline=clock_timestamp()+make_interval(secs=>decision_duration_seconds)',
        'round_state=''results'',current_question_number=0,current_scenario_id=null,job_intro_pending=true,income_received=0,expenses_charged=0,round_deadline=null'),
      ('group_private.control_session(uuid,text)',
        'shared_balance=(select general_starting_balance from public.personas where persona_id=winner_persona),',
        'shared_balance=(select general_starting_balance from public.personas where persona_id=winner_persona),starting_balance=(select general_starting_balance from public.personas where persona_id=winner_persona),'),
      ('group_private.control_session(uuid,text)',
        '  if p_action=''start'' then',
        $intro$  if p_action='start_job_search' then
    if s.status='open' and s.job_intro_pending then
      update public.group_sessions set job_intro_pending=false,round_state='voting',
        round_deadline=clock_timestamp()+make_interval(secs=>decision_duration_seconds)
      where session_id=s.session_id;
    end if;
    return group_private.read_session_state(p_session_id);
  end if;
  if s.job_intro_pending and p_action <> 'close' then
    return jsonb_build_object('error', 'Continue from the job search introduction first.');
  end if;
  if p_action='start' then$intro$),
      ('group_private.control_session(uuid,text)',
        '        clothing_choice=case when winner_option=',
        '        expenses_charged=expenses_charged+case when winner_option=''purchase'' then public.edition_clothing_cost(s.version_id) else 0 end,' || chr(10)
          || '        clothing_choice=case when winner_option='),
      ('group_private.control_session(uuid,text)',
        'update public.group_sessions set shared_balance=shared_balance+coalesce(group_private.choice_balance_change(winning_choice),0)',
        $choice$update public.group_sessions set shared_balance=shared_balance+coalesce(group_private.choice_balance_change(winning_choice),0),
          income_received=income_received+greatest(0,coalesce(group_private.choice_balance_change(winning_choice),0)),
          expenses_charged=expenses_charged+greatest(0,-coalesce(group_private.choice_balance_change(winning_choice),0))$choice$),
      ('group_private.control_bill(uuid,uuid,integer,text)',
        'set shared_balance = s.shared_balance, active_bill_id = next_bill,',
        $bill$set shared_balance = s.shared_balance,
      expenses_charged = expenses_charged + coalesce(settlement,0),
      active_bill_id = next_bill,$bill$),
      ('popup_private.process_day(uuid,uuid,uuid,integer,numeric,numeric,numeric)',
        'row(prior_balance, prior_pay, prior_missed_days, null, null, false);',
        'row(prior_balance, prior_pay, prior_missed_days, null, null, false, 0, 0);'),
      ('popup_private.process_day(uuid,uuid,uuid,integer,numeric,numeric,numeric)',
        '    effects.balance := greatest(0, effects.balance + item.balance_change);',
        $popup$    effects.income_received := effects.income_received + greatest(0,item.balance_change);
    effects.expenses_charged := effects.expenses_charged + least(effects.balance,greatest(0,-item.balance_change));
    effects.balance := greatest(0, effects.balance + item.balance_change);$popup$),
      ('group_private.open_scenario_day()',
        '  new.shared_balance := effects.balance;',
        $day$  new.shared_balance := effects.balance;
  new.income_received := new.income_received + effects.income_received;
  new.expenses_charged := new.expenses_charged + effects.expenses_charged;$day$),
      ('group_private.open_scenario_day()',
        '    new.shared_balance := new.shared_balance + new.last_paycheck_amount;',
        $pay$    new.shared_balance := new.shared_balance + new.last_paycheck_amount;
    new.income_received := new.income_received + new.last_paycheck_amount;$pay$),
      ('group_private.read_session_state(uuid)',
        '''sharedBalance'', s.shared_balance,',
        $read$'sharedBalance', s.shared_balance,
    'startingBalance', coalesce(s.starting_balance, (
      select p.general_starting_balance from public.personas p
      where p.persona_id=s.selected_persona_id and p.version_id=s.version_id
    )),
    'incomeReceived', s.income_received,
    'expensesCharged', s.expenses_charged,
    'jobIntroPending', s.status='open' and s.job_intro_pending,$read$)
    ) as changes(signature, anchor, replacement)
  loop
    target := change.signature::regprocedure;
    definition := replace(pg_get_functiondef(target), chr(13) || chr(10), chr(10));
    if strpos(definition, change.anchor) = 0 then
      raise exception 'Group intro or budget integration point not found in %: %',
        target, change.anchor;
    end if;
    execute replace(definition, change.anchor, change.replacement);

    update cms_private.publication_runtime_contract
    set definition_hash = md5(pg_get_functiondef(target))
    where to_regprocedure(signature) = target;
  end loop;
end
$migration$;

commit;
