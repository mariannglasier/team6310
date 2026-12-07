begin;

alter table public.group_sessions add column scenario_receipt jsonb;

-- The caller has authorized the facilitator and locked the session row.
create function group_private.confirm_scenario(s public.group_sessions, requested_scenario text)
returns jsonb language plpgsql set search_path = '' as $$
declare
  choice public.choices;
  change_amount numeric;
  balance_after numeric;
  cannot_afford boolean;
begin
  if s.scenario_receipt->>'scenarioId' = requested_scenario then
    return group_private.read_session_state(s.session_id);
  end if;
  if s.status <> 'open' or s.round_state <> 'results'
     or s.round_type <> 'scenario' or s.current_scenario_id is null
     or s.current_scenario_id::text <> requested_scenario
     or s.shared_balance is null then
    return jsonb_build_object('error', 'This group decision is unavailable.');
  end if;

  select c.* into choice
  from public.group_votes v join public.choices c on c.choice_id = v.choice_id
  where v.session_id = s.session_id and v.scenario_id = s.current_scenario_id
    and c.scenario_id = s.current_scenario_id and c.version_id = s.version_id
    and (not c.requires_cac or s.cac_support_enabled)
  group by c.choice_id order by count(*) desc, c.choice_id limit 1;
  if choice.choice_id is null then
    return jsonb_build_object('error', 'No votes were cast. Reopen voting to continue.');
  end if;
  if (s.interview_hired is not true or s.selected_job_id is null)
     and popup_private.scenario_requires_job(s.version_id, s.current_scenario_id) then
    raise exception 'This scenario requires employment';
  end if;

  change_amount := coalesce(group_private.choice_balance_change(choice), 0);
  cannot_afford := s.shared_balance < choice.upfront_cost
    or s.shared_balance + change_amount < 0;
  if cannot_afford then
    change_amount := 0;
    balance_after := 0;
  else
    balance_after := s.shared_balance + change_amount;
    perform popup_private.schedule_group_choice(s.session_id, s.version_id,
      choice.choice_id, s.current_question_number);
  end if;

  update public.group_sessions
  set shared_balance = balance_after,
      income_received = income_received + greatest(change_amount, 0),
      expenses_charged = expenses_charged + greatest(-change_amount, 0),
      scenario_receipt = jsonb_build_object(
        'scenarioId', s.current_scenario_id, 'day', s.current_question_number,
        'choiceId', choice.choice_id, 'choice', choice.choice_text,
        'change', change_amount, 'balanceAfter', balance_after, 'endsRun', cannot_afford,
        'outcome', case when cannot_afford then 'Your household could not afford this choice.'
          else choice.response_text end
      )
  where session_id = s.session_id;
  return group_private.read_session_state(s.session_id);
end
$$;

revoke all on function group_private.confirm_scenario(public.group_sessions,text)
from public, anon, authenticated, service_role;

do $migration$
declare
  control_fn constant regprocedure := 'group_private.control_session(uuid,text)'::regprocedure;
  read_fn constant regprocedure := 'group_private.read_session_state(uuid)'::regprocedure;
  bill_fn constant regprocedure := 'group_private.control_bill(uuid,uuid,integer,text)'::regprocedure;
  definition text;
  start_at integer;
  advance_at integer;
  choice_anchor constant text := '      select c.* into winning_choice from public.group_votes';
  advance_anchor constant text := '      select position,scenario_id into next_position,next_scenario from public.group_session_questions';
  next_anchor constant text := '  elsif p_action=''next'' then';
  read_anchor constant text := '''sharedBalance'', s.shared_balance,';
  fact_anchor constant text := '''role'', f.fact_role, ''text'', f.display_text,';
  bill_anchor constant text := $pattern$\mp_action\s*=\s*'open_overdue'\s+then\M$pattern$;
begin
  definition := pg_get_functiondef(control_fn);
  start_at := strpos(definition, choice_anchor);
  if start_at = 0 or strpos(definition, next_anchor) = 0 then
    raise exception 'Group choice confirmation integration point not found';
  end if;
  advance_at := strpos(substr(definition, start_at), advance_anchor) + start_at - 1;
  if advance_at <= start_at then
    raise exception 'Group scenario advancement integration point not found';
  end if;
  definition := overlay(definition placing $advance$
      if s.current_scenario_id is not null then
        if s.scenario_receipt->>'scenarioId' is distinct from s.current_scenario_id::text then
          return jsonb_build_object('error', 'Confirm the group decision before continuing.');
        end if;
        if (s.scenario_receipt->>'endsRun')::boolean then
          update public.group_sessions set status='closed',round_state='completed',round_deadline=null
          where session_id=s.session_id;
          return group_private.read_session_state(p_session_id);
        end if;
      end if;
$advance$ from start_at for advance_at - start_at);
  definition := replace(definition, '; winning_choice public.choices;', ';');
  execute replace(definition, next_anchor, $confirm$  elsif p_action like 'confirm_scenario:%' then
    return group_private.confirm_scenario(s, substr(p_action, length('confirm_scenario:')+1));
  elsif p_action='next' then$confirm$);

  definition := pg_get_functiondef(read_fn);
  if strpos(definition, read_anchor) = 0 or strpos(definition, fact_anchor) = 0 then
    raise exception 'Group receipt or fact snapshot integration point not found';
  end if;
  definition := replace(definition, fact_anchor, fact_anchor || ' ''semanticKey'', f.semantic_key,');
  execute replace(definition, read_anchor, read_anchor || $read$
    'scenarioReceipt', case when s.round_state='results' and s.active_bill_id is null
      and s.scenario_receipt->>'scenarioId'=s.current_scenario_id::text
      then s.scenario_receipt end,$read$);

  definition := pg_get_functiondef(bill_fn);
  if definition !~* bill_anchor then
    raise exception 'Group receipt bill guard integration point not found';
  end if;
  execute regexp_replace(definition, bill_anchor, $bill$\&
    if s.scenario_receipt->>'scenarioId'=s.current_scenario_id::text
       and (s.scenario_receipt->>'endsRun')::boolean then
      return jsonb_build_object('error', 'This household has reached the end of the run.');
    end if;$bill$, 'i');

  update cms_private.publication_runtime_contract
  set definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
  where to_regprocedure(signature) in (control_fn, read_fn, bill_fn);
end
$migration$;

commit;
