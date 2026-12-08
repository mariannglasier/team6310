begin;

alter table public.group_sessions add column ballot_revision integer not null default 0;

create function group_private.submit_ballot(
  p_session_id uuid, p_revision integer, p_ballot text, p_option text, p_ready boolean
)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare revision integer;
begin
  if auth.uid() is null or (auth.jwt()->>'is_anonymous')::boolean is distinct from true
     or not exists (select 1 from public.group_participants
       where session_id = p_session_id and user_id = auth.uid()) then
    raise exception 'Vote denied' using errcode = '42501';
  end if;
  select ballot_revision into revision from public.group_sessions
  where session_id = p_session_id for update;
  if revision is null or revision is distinct from p_revision then
    return jsonb_build_object('error', 'Voting reopened. Refresh the ballot and vote again.');
  end if;
  case p_ballot
    when 'scenario' then return group_private.submit_vote(p_session_id, p_option::uuid);
    when 'job' then return group_private.submit_job_vote(p_session_id, p_option::uuid);
    when 'employment' then return group_private.submit_employment_vote(p_session_id, p_option);
    when 'household' then
      return group_private.update_participant_setup(p_session_id, p_option::uuid, p_ready is true);
    else return jsonb_build_object('error', 'Unknown ballot.');
  end case;
end
$$;

create function public.submit_group_ballot(
  p_session_id uuid, p_revision integer, p_ballot text, p_option text, p_ready boolean
)
returns jsonb language sql set search_path = '' as $$
  select group_private.submit_ballot(p_session_id, p_revision, p_ballot, p_option, p_ready)
$$;

revoke all on function group_private.submit_ballot(uuid,integer,text,text,boolean),
  public.submit_group_ballot(uuid,integer,text,text,boolean) from public, anon, authenticated, service_role;
grant execute on function group_private.submit_ballot(uuid,integer,text,text,boolean),
  public.submit_group_ballot(uuid,integer,text,text,boolean) to authenticated;

-- Older clients can still submit to ballots that have never reopened.
create or replace function public.submit_group_vote(p_session_id uuid, p_choice_id uuid)
returns jsonb language sql set search_path = '' as $$
  select group_private.submit_ballot(p_session_id, 0, 'scenario', p_choice_id::text, false)
$$;
create or replace function public.submit_group_job_vote(p_session_id uuid, p_job_id uuid)
returns jsonb language sql set search_path = '' as $$
  select group_private.submit_ballot(p_session_id, 0, 'job', p_job_id::text, false)
$$;
create or replace function public.submit_group_employment_vote(p_session_id uuid, p_option_id text)
returns jsonb language sql set search_path = '' as $$
  select group_private.submit_ballot(p_session_id, 0, 'employment', p_option_id, false)
$$;
create or replace function public.update_group_participant_setup(
  p_session_id uuid, p_persona_id uuid, p_ready boolean
)
returns jsonb language sql set search_path = '' as $$
  select group_private.submit_ballot(p_session_id, 0, 'household', p_persona_id::text, p_ready)
$$;

create function group_private.ballot_retry_reason(s public.group_sessions)
returns text language sql stable set search_path = '' as $$
  with votes as (
    select p.persona_id::text as option_id from public.group_participants p
    where s.round_state = 'lobby' and p.session_id = s.session_id
      and p.is_ready and p.persona_id is not null
    union all
    select v.choice_id::text from public.group_votes v
    join public.choices c on c.choice_id = v.choice_id
    where s.round_state = 'results' and s.round_type = 'scenario'
      and v.session_id = s.session_id and v.scenario_id = s.current_scenario_id
      and c.scenario_id = s.current_scenario_id and c.version_id = s.version_id
      and (not c.requires_cac or s.cac_support_enabled)
    union all
    select v.job_id::text from public.group_job_votes v
    where s.round_state = 'results' and s.round_type = 'job'
      and v.session_id = s.session_id
      and v.job_id in (select job_id from group_private.eligible_group_jobs(s))
    union all
    select v.option_id from public.group_employment_votes v
    where s.round_state = 'results' and s.round_type in ('preparation', 'clothing')
      and v.session_id = s.session_id and v.stage = s.round_type
  ), tallies as (
    select count(*) as total from votes group by option_id
  )
  select case
    when s.status <> 'open' then null
    when s.round_state = 'lobby' then
      case when not exists (
        select 1 from public.group_participants p
        where p.session_id = s.session_id and (not p.is_ready or p.persona_id is null)
      ) and (select count(*) from tallies where total = (select max(total) from tallies)) > 1
      then 'tie' end
    when s.round_state <> 'results' or s.job_intro_pending or s.active_bill_id is not null
      or s.popup_awaiting_id is not null then null
    when not (
      (s.round_type = 'scenario' and s.current_scenario_id is not null
        and s.scenario_receipt->>'scenarioId' is distinct from s.current_scenario_id::text)
      or s.round_type in ('preparation', 'job')
      or (s.round_type = 'clothing' and s.employment_stage = 'clothing')
    ) then null
    when not exists (select 1 from tallies) then 'empty'
    when (select count(*) from tallies where total = (select max(total) from tallies)) > 1 then 'tie'
  end
$$;

revoke all on function group_private.ballot_retry_reason(public.group_sessions)
from public, anon, authenticated, service_role;

do $migration$
declare
  control_fn constant regprocedure := 'group_private.control_session(uuid,text)'::regprocedure;
  read_fn constant regprocedure := 'group_private.read_session_state(uuid)'::regprocedure;
  confirm_fn constant regprocedure := 'group_private.confirm_scenario(public.group_sessions,text)'::regprocedure;
  job_read_fn constant regprocedure := 'group_private.read_session_state_month(uuid)'::regprocedure;
  reopen_anchor constant text := '  elsif p_action=''reopen'' then';
  confirm_action constant text := '  elsif p_action like ''confirm_scenario:%'' then';
  start_anchor constant text := '    select persona_id into winner_persona';
  next_anchor constant text := '    if group_private.empty_revealed_ballot(s) then';
  read_anchor constant text := '''emptyRevealedBallot'', group_private.empty_revealed_ballot(s),';
  choice_anchor constant text := '  select c.* into choice';
  job_anchor constant text := 'then (select job_id from public.group_job_votes where session_id = p_session_id';
  definition text;
  branch_start integer;
  branch_end integer;
begin
  definition := pg_get_functiondef(control_fn);
  branch_start := strpos(definition, reopen_anchor);
  branch_end := strpos(definition, confirm_action);
  if branch_start = 0 or branch_end <= branch_start or strpos(definition, start_anchor) = 0
      or strpos(definition, next_anchor) = 0 then
    raise exception 'Group revote control integration points not found';
  end if;
  definition := overlay(definition placing $reopen$  elsif p_action='reopen' then
    if group_private.ballot_retry_reason(s) is null then
      return jsonb_build_object('error', 'Only an unresolved ballot can be reopened.');
    end if;
    update public.group_sessions set ballot_revision = ballot_revision + 1
    where session_id = s.session_id;
    if s.round_state = 'lobby' then
      update public.group_participants set persona_id = null, is_ready = false
      where session_id = s.session_id;
    else
      if s.round_type = 'scenario' then
        delete from public.group_votes
        where session_id = s.session_id and scenario_id = s.current_scenario_id;
      elsif s.round_type = 'job' then
        delete from public.group_job_votes where session_id = s.session_id;
      else
        delete from public.group_employment_votes
        where session_id = s.session_id and stage = s.round_type;
      end if;
      update public.group_sessions set round_state = 'voting',
        round_deadline = clock_timestamp() + make_interval(secs => s.decision_duration_seconds)
      where session_id = s.session_id;
    end if;
$reopen$ from branch_start for branch_end - branch_start);
  definition := replace(definition, start_anchor, $start$
    if group_private.ballot_retry_reason(s) = 'tie' then
      return jsonb_build_object('error', 'The household vote is tied. Reopen voting to continue.');
    end if;
$start$ || start_anchor);
  execute replace(definition, next_anchor, $next$
    if group_private.ballot_retry_reason(s) = 'tie' then
      return jsonb_build_object('error', 'Voting ended in a tie. Reopen voting to continue.');
    end if;
    if group_private.ballot_retry_reason(s) = 'empty' then$next$);

  definition := pg_get_functiondef(confirm_fn);
  if strpos(definition, choice_anchor) = 0 then
    raise exception 'Group revote confirmation integration point not found';
  end if;
  execute replace(definition, choice_anchor, $confirm$
  if group_private.ballot_retry_reason(s) = 'tie' then
    return jsonb_build_object('error', 'Voting ended in a tie. Reopen voting to continue.');
  end if;
$confirm$ || choice_anchor);

  definition := pg_get_functiondef(read_fn);
  if strpos(definition, read_anchor) = 0 then
    raise exception 'Group revote read integration point not found';
  end if;
  execute replace(definition, read_anchor, read_anchor ||
    ' ''ballotRetryReason'', group_private.ballot_retry_reason(s), ''ballotRevision'', s.ballot_revision,');

  definition := pg_get_functiondef(job_read_fn);
  if strpos(definition, job_anchor) = 0 then
    raise exception 'Group revote job winner integration point not found';
  end if;
  execute replace(definition, job_anchor,
    job_anchor || ' and group_private.ballot_retry_reason(s) is null');

  update cms_private.publication_runtime_contract
  set definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
  where to_regprocedure(signature) in (control_fn, read_fn, confirm_fn, job_read_fn);
end
$migration$;

commit;
