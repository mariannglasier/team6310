begin;

create schema retention_private;
revoke all on schema retention_private from public, anon, authenticated, service_role;

-- Existing runs and sessions get a full grace period at installation.
alter table public.playthroughs
  add column last_gameplay_at timestamptz not null default now();
alter table public.group_sessions
  add column last_gameplay_at timestamptz not null default now(),
  add column closed_for_debrief_at timestamptz;
update public.group_sessions set closed_for_debrief_at = now() where status = 'closed';

-- Membership history belongs to the session. A detached member has no access.
alter table public.group_participants
  drop constraint group_participants_pkey,
  drop constraint group_participants_user_id_fkey,
  alter column user_id drop not null,
  add primary key (session_id, participant_id),
  add unique (session_id, user_id),
  add foreign key (user_id) references auth.users(id) on delete set null;
create index group_participants_retention_user_idx on public.group_participants(user_id);

create function retention_private.stamp_run() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.owner_user_id is not distinct from old.owner_user_id
    and new.version_id is not distinct from old.version_id then
    new.last_gameplay_at := statement_timestamp();
  end if;
  return new;
end
$$;
create trigger stamp_run_activity before update on public.playthroughs
for each row execute function retention_private.stamp_run();

-- Ownership detachment and a resume heartbeat do not advance gameplay.
create or replace trigger playthroughs_manage_scheduled_scenario_progression
before update on public.playthroughs for each row
when ((to_jsonb(new) - 'owner_user_id' - 'last_gameplay_at')
  is distinct from (to_jsonb(old) - 'owner_user_id' - 'last_gameplay_at'))
execute function public.manage_scheduled_scenario_progression();
create or replace trigger z_bill_advancement
before update on public.playthroughs for each row
when ((to_jsonb(new) - 'owner_user_id' - 'last_gameplay_at')
  is distinct from (to_jsonb(old) - 'owner_user_id' - 'last_gameplay_at'))
execute function public.guard_bill_advancement();

create function retention_private.stamp_group() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.status = 'closed' then
    new.closed_for_debrief_at := coalesce(old.closed_for_debrief_at, statement_timestamp());
  else
    new.last_gameplay_at := statement_timestamp();
    new.closed_for_debrief_at := null;
  end if;
  return new;
end
$$;
create trigger stamp_group_activity before insert or update on public.group_sessions
for each row execute function retention_private.stamp_group();

create function retention_private.touch_group_from_activity() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.group_sessions
  set last_gameplay_at = statement_timestamp()
  where session_id = new.session_id and status in ('waiting', 'open');
  return null;
end
$$;

create trigger stamp_group_on_enrollment after insert on public.group_participants
for each row execute function retention_private.touch_group_from_activity();
create trigger stamp_group_on_scenario_vote after insert or update on public.group_votes
for each row execute function retention_private.touch_group_from_activity();
create trigger stamp_group_on_job_vote after insert or update on public.group_job_votes
for each row execute function retention_private.touch_group_from_activity();
create trigger stamp_group_on_employment_vote after insert or update on public.group_employment_votes
for each row execute function retention_private.touch_group_from_activity();
create trigger stamp_group_on_bill_vote after insert or update on group_private.bill_votes
for each row execute function retention_private.touch_group_from_activity();

create function public.touch_individual_playthrough(p_run_id uuid) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  update public.playthroughs
  set last_gameplay_at = statement_timestamp()
  where playthrough_id = p_run_id and owner_user_id = auth.uid() and session_id is null
    and (exists (select 1 from auth.users where id = auth.uid() and is_anonymous)
         or public.is_cac_staff());
  return found;
end
$$;
revoke all on function public.touch_individual_playthrough(uuid) from public, anon, authenticated, service_role;
grant execute on function public.touch_individual_playthrough(uuid) to authenticated;

-- Keep the protected end-screen contract, including exclusion of the viewer's own replays.
do $$
declare
  definition text := pg_get_functiondef('public.get_individual_result_comparisons(uuid)'::regprocedure);
  previous_filter constant text := 'AND p.session_id IS NULL AND p.owner_user_id IS NOT NULL
        AND p.owner_user_id <> viewer_id';
begin
  if strpos(definition, previous_filter) = 0 then
    raise exception 'Individual comparison population has drifted';
  end if;
  execute replace(definition, previous_filter, 'AND p.session_id IS NULL
        AND p.status IN (''completed'', ''ended'')
        AND p.owner_user_id IS DISTINCT FROM viewer_id');
end
$$;

-- Serialize eligibility with gameplay writes. If a writer already holds a table
-- lock, fail immediately and let the operator or next scheduled run retry.
create function retention_private.cleanup(p_preview boolean default true)
returns jsonb language plpgsql set search_path = '' as $$
declare
  cutoff constant timestamptz := statement_timestamp() - interval '30 days';
  groups_to_delete uuid[];
  expired_debriefs uuid[];
  runs_to_delete uuid[];
  users_to_delete uuid[];
  summary jsonb;
begin
  if p_preview is false then
    -- Coordinate with CMS edition deletion, which can move or delete runs.
    if not pg_try_advisory_xact_lock(6310, 1115) then
      raise exception 'Edition maintenance in progress. Retry cleanup later.'
        using errcode = '55P03';
    end if;
    lock table public.group_sessions, public.playthroughs, public.group_participants,
      public.group_votes, public.group_job_votes, public.group_employment_votes,
      group_private.bill_votes, auth.users in share row exclusive mode nowait;
  end if;

  select array(select session_id from public.group_sessions
    where status in ('waiting', 'open') and last_gameplay_at < cutoff)
    into groups_to_delete;
  select array(select session_id from public.group_sessions
    where status = 'closed' and closed_for_debrief_at < cutoff)
    into expired_debriefs;

  select array(
    select p.playthrough_id
    from public.playthroughs p left join auth.users u on u.id = p.owner_user_id
    where p.session_id = any(groups_to_delete)
       or (p.session_id is null and p.status = 'active' and p.last_gameplay_at < cutoff
           and (p.owner_user_id is null or u.is_anonymous))
  ) into runs_to_delete;

  select array(
    select u.id from auth.users u
    where u.is_anonymous and u.created_at < cutoff
      and not exists (select 1 from public.playthroughs p
        where p.owner_user_id = u.id and p.last_gameplay_at >= cutoff)
      and not exists (
        select 1 from public.group_sessions g
        where not (g.session_id = any(groups_to_delete))
          and not (g.session_id = any(expired_debriefs))
          and (g.host_user_id = u.id or g.facilitator_user_id = u.id
               or exists (select 1 from public.group_participants m
                 where m.session_id = g.session_id and m.user_id = u.id)))
      and not exists (select 1 from public.cac_staff s where s.user_id = u.id)
  ) into users_to_delete;

  select jsonb_build_object(
    'preview', p_preview is not false,
    'accounts_to_delete', cardinality(users_to_delete),
    'groups_to_delete', cardinality(groups_to_delete),
    'playthroughs_to_delete', cardinality(runs_to_delete),
    'responses_to_delete', (select count(*) from public.player_responses
      where playthrough_id = any(runs_to_delete)),
    'expenses_to_delete', (select count(*) from public.playthrough_expenses
      where playthrough_id = any(runs_to_delete)),
    'terminal_individual_runs_to_preserve', (select count(*) from public.playthroughs
      where owner_user_id = any(users_to_delete) and session_id is null and status in ('completed', 'ended')),
    'group_votes_to_delete', (
      select count(*) from (
        select session_id from public.group_votes
        union all select session_id from public.group_job_votes
        union all select session_id from public.group_employment_votes
        union all select session_id from group_private.bill_votes
      ) votes where session_id = any(groups_to_delete || expired_debriefs))
  ) into summary;

  if p_preview is false then
    delete from public.playthroughs where playthrough_id = any(runs_to_delete);
    delete from public.group_sessions where session_id = any(groups_to_delete);
    delete from public.group_votes where session_id = any(expired_debriefs);
    delete from public.group_job_votes where session_id = any(expired_debriefs);
    delete from public.group_employment_votes where session_id = any(expired_debriefs);
    delete from group_private.bill_votes where session_id = any(expired_debriefs);
    delete from auth.users where id = any(users_to_delete) and is_anonymous;
  end if;

  return summary;
end
$$;
revoke all on all functions in schema retention_private from public, anon, authenticated, service_role;

notify pgrst, 'reload schema';
commit;
