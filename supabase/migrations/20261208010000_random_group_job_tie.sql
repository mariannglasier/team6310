begin;

create or replace function group_private.choose_random_group_job(p_session_id uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  session_row public.group_sessions;
  chosen_job uuid;
begin
  if auth.uid() is null or (auth.jwt()->>'is_anonymous')::boolean is distinct from true then
    raise exception 'Anonymous session required' using errcode = '42501';
  end if;

  select * into session_row from public.group_sessions
  where session_id = p_session_id for update;
  if session_row.session_id is null or session_row.host_user_id is distinct from auth.uid() then
    raise exception 'Session control denied' using errcode = '42501';
  end if;

  if session_row.status = 'open' and session_row.round_type = 'job'
     and session_row.round_state = 'results' and session_row.active_bill_id is null then
    with ranked_jobs as (
      select v.job_id, rank() over (order by count(*) desc) as tally_rank
      from public.group_job_votes v
      where v.session_id = p_session_id
        and v.job_id in (select job_id from group_private.eligible_group_jobs(session_row))
      group by v.job_id
    )
    select job_id into chosen_job from ranked_jobs
    where (select count(*) from ranked_jobs where tally_rank = 1) > 1
    order by random()
    limit 1;
  end if;

  if chosen_job is null then
    return jsonb_build_object('error', 'Random selection is available only for a tied job vote.');
  end if;

  -- Match the confirmed job transition, including clearing old clothing votes.
  delete from public.group_employment_votes
  where session_id = p_session_id and stage = 'clothing';
  update public.group_sessions
  set selected_job_id = chosen_job, employment_stage = 'clothing',
      round_type = 'clothing', round_state = 'voting',
      round_deadline = clock_timestamp() + make_interval(secs => session_row.decision_duration_seconds)
  where session_id = p_session_id;

  return group_private.read_session_state(p_session_id);
end
$$;

revoke all on function group_private.choose_random_group_job(uuid)
from public, anon, authenticated, service_role;
grant execute on function group_private.choose_random_group_job(uuid) to authenticated;

create or replace function public.control_group_session(p_session_id uuid, p_action text)
returns jsonb language sql security invoker set search_path = '' as $$
  select case when p_action = 'random_job'
    then group_private.choose_random_group_job(p_session_id)
    else group_private.control_session(p_session_id, p_action)
  end
$$;

update cms_private.publication_runtime_contract
set definition_hash = md5(pg_get_functiondef('public.control_group_session(uuid,text)'::regprocedure))
where to_regprocedure(signature) = 'public.control_group_session(uuid,text)'::regprocedure;

commit;
