-- Run against a disposable migrated database with at least two published households.
begin;

insert into auth.users(id, is_anonymous) values
  ('63100000-0000-4000-8000-000000000411', true),
  ('63100000-0000-4000-8000-000000000412', true),
  ('63100000-0000-4000-8000-000000000413', true);

do $test$
declare
  host constant text := '{"sub":"63100000-0000-4000-8000-000000000411","is_anonymous":true,"role":"authenticated"}';
  first_player constant text := '{"sub":"63100000-0000-4000-8000-000000000412","is_anonymous":true,"role":"authenticated"}';
  second_player constant text := '{"sub":"63100000-0000-4000-8000-000000000413","is_anonymous":true,"role":"authenticated"}';
  state jsonb;
  sid uuid;
  code text;
  households uuid[];
begin
  perform set_config('request.jwt.claims', host, true);
  state := public.configure_host_group_session(true, 30, false);
  sid := (state->>'sessionId')::uuid;
  code := state->>'joinCode';
  select array(select p.persona_id from public.personas p
    where p.version_id = (state->>'versionId')::uuid order by p.persona_id limit 2)
  into households;
  assert cardinality(households) = 2, 'Two published households are required';

  perform set_config('request.jwt.claims', first_player, true);
  perform public.join_group_session(code);
  perform public.update_group_participant_setup(sid, households[1], true);

  perform set_config('request.jwt.claims', second_player, true);
  perform public.join_group_session(code);
  state := public.update_group_participant_setup(sid, households[2], true);
  assert state->>'ballotRetryReason' = 'tie';
  begin
    perform public.control_group_session(sid, 'reopen');
    raise exception 'A participant reopened the household vote';
  exception when insufficient_privilege then null;
  end;

  perform set_config('request.jwt.claims', host, true);
  assert public.control_group_session(sid, 'start')->>'error' like '%tied%';
  state := public.control_group_session(sid, 'reopen');
  assert state->>'roundState' = 'lobby' and state->>'ballotRevision' = '1';
  assert state->>'readyCount' = '0' and state->>'participantCount' = '2';
  assert public.control_group_session(sid, 'reopen')->>'error' is not null;

  perform set_config('request.jwt.claims', first_player, true);
  assert public.update_group_participant_setup(sid, households[1], true)->>'error' like 'Voting reopened%';
  state := public.submit_group_ballot(sid, 1, 'household', households[2]::text, true);
  assert state->>'householdId' = households[2]::text and state->>'ready' = 'true';

  perform set_config('request.jwt.claims', second_player, true);
  state := public.submit_group_ballot(sid, 1, 'household', households[2]::text, true);
  assert state->>'readyCount' = '2' and state->>'ballotRetryReason' is null;

  -- Isolate the employment ballot from the household's content schedule.
  update public.group_sessions set round_state = 'voting', round_type = 'preparation',
    employment_stage = 'preparation', cac_support_enabled = true,
    round_deadline = clock_timestamp() + interval '30 seconds'
  where session_id = sid;
  perform public.submit_group_ballot(sid, 1, 'employment', 'skip', false);
  perform set_config('request.jwt.claims', first_player, true);
  perform public.submit_group_ballot(sid, 1, 'employment', 'prepare', false);
  perform set_config('request.jwt.claims', host, true);
  state := public.control_group_session(sid, 'end_voting');
  assert state->>'ballotRetryReason' = 'tie';
  assert public.control_group_session(sid, 'next')->>'error' like '%tie%';
  state := public.control_group_session(sid, 'reopen');
  assert state->>'roundType' = 'preparation' and state->>'roundState' = 'voting';
  assert state->>'ballotRevision' = '2' and state->>'voteCount' = '0';
  assert (state->>'roundDeadline')::timestamptz > clock_timestamp();

  perform set_config('request.jwt.claims', first_player, true);
  assert public.submit_group_ballot(sid, 1, 'employment', 'prepare', false)->>'error' like 'Voting reopened%';
  state := public.submit_group_ballot(sid, 2, 'employment', 'skip', false);
  assert state->>'selectedEmploymentOption' = 'skip';
  perform set_config('request.jwt.claims', host, true);
  state := public.control_group_session(sid, 'end_voting');
  assert state->>'ballotRetryReason' is null;
  assert public.control_group_session(sid, 'next')->>'roundType' = 'job';
end
$test$;

rollback;
