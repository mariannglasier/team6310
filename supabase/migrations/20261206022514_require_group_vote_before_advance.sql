begin;

create function group_private.empty_revealed_ballot(s public.group_sessions)
returns boolean language sql stable set search_path = '' as $$
  select case
    when s.status <> 'open' or s.round_state <> 'results'
      or s.active_bill_id is not null or s.popup_awaiting_id is not null then false
    when s.round_type = 'scenario' then s.current_scenario_id is not null
      and not exists (select 1 from public.group_votes v
        where v.session_id = s.session_id and v.scenario_id = s.current_scenario_id)
    when s.round_type = 'job' then not exists (
      select 1 from public.group_job_votes v where v.session_id = s.session_id
        and (s.employment_attempt = 1 or v.job_id <> s.selected_job_id))
    when s.round_type = 'preparation'
      or (s.round_type = 'clothing' and s.employment_stage = 'clothing') then not exists (
      select 1 from public.group_employment_votes v
      where v.session_id = s.session_id and v.stage = s.round_type)
    else false
  end
$$;

revoke all on function group_private.empty_revealed_ballot(public.group_sessions)
from public, anon, authenticated, service_role;

do $migration$
declare
  control_fn constant regprocedure := 'group_private.control_session(uuid,text)'::regprocedure;
  read_fn constant regprocedure := 'group_private.read_session_state(uuid)'::regprocedure;
  legacy_fn constant regprocedure := 'group_private.update_session_state(uuid,text,uuid)'::regprocedure;
  control_anchor constant text := '  elsif p_action=''next'' then';
  read_anchor constant text := '''weeklyIncome'', s.weekly_income,';
  legacy_anchor constant text := '  update public.group_sessions';
  definition text;
begin
  definition := pg_get_functiondef(control_fn);
  if strpos(definition, control_anchor) = 0 then
    raise exception 'Group ballot control integration point not found';
  end if;
  -- This branch runs under the existing host authorization and row lock.
  execute replace(definition, control_anchor, $control$  elsif p_action='reopen' then
    if not group_private.empty_revealed_ballot(s) then
      return jsonb_build_object('error', 'Only an empty revealed ballot can be reopened here.');
    end if;
    update public.group_sessions set round_state='voting',
      round_deadline=clock_timestamp()+make_interval(secs=>s.decision_duration_seconds)
    where session_id=s.session_id;
  elsif p_action='next' then
    if group_private.empty_revealed_ballot(s) then
      return jsonb_build_object('error', 'No votes were cast. Reopen voting to continue.');
    end if;$control$);

  definition := pg_get_functiondef(read_fn);
  if strpos(definition, read_anchor) = 0 then
    raise exception 'Group ballot read integration point not found';
  end if;
  execute replace(definition, read_anchor, read_anchor ||
    ' ''emptyRevealedBallot'', group_private.empty_revealed_ballot(s),');

  definition := pg_get_functiondef(legacy_fn);
  if strpos(definition, legacy_anchor) = 0 then
    raise exception 'Legacy group session update integration point not found';
  end if;
  -- Keep the legacy lobby and close operations, while protecting the active
  -- ballot from being cleared or replaced before advancing.
  execute replace(definition, legacy_anchor, $legacy$  if p_status = 'open'
     and s.round_state <> 'lobby'
     and p_current_scenario_id is distinct from s.current_scenario_id then
    return jsonb_build_object('error', 'Use the active round controls to change the group decision.');
  end if;
$legacy$ || legacy_anchor);

  update cms_private.publication_runtime_contract
  set definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
  where to_regprocedure(signature) in (control_fn, read_fn, legacy_fn);
end
$migration$;

commit;
