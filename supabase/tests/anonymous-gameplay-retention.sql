-- Run after the retention migration on a local database with published content.
begin;

insert into auth.users(id, is_anonymous, created_at) values
  ('63100000-0000-4000-8000-000000000091', true, now() - interval '60 days'),
  ('63100000-0000-4000-8000-000000000092', true, now()),
  ('63100000-0000-4000-8000-000000000093', false, now() - interval '60 days'),
  ('63100000-0000-4000-8000-000000000094', true, now() - interval '60 days');

create temporary table retention_fixture (key text primary key, id uuid not null);
grant select, insert on retention_fixture to authenticated;
do $$
declare
  fixture_persona uuid;
  fixture_edition uuid;
begin
  select p.persona_id, p.version_id into fixture_persona, fixture_edition
  from public.personas p join public.content_versions v using (version_id)
  where v.status = 'published' and v.published_at is not null
    and exists (select 1 from public.persona_expenses e
      where e.persona_id = p.persona_id and e.version_id = p.version_id)
  order by (p.version_id = public.get_live_content_version()) desc,
    v.published_at desc, p.persona_id
  limit 1;
  assert found, 'Choose published content with individual expenses';
  perform cms_private.activate_content_version(fixture_edition, null);
  insert into retention_fixture values ('persona', fixture_persona);
end
$$;

select set_config('request.jwt.claims', '{"sub":"63100000-0000-4000-8000-000000000091","is_anonymous":true,"role":"authenticated"}', true);
set local role authenticated;
insert into retention_fixture values
  ('abandoned', public.start_individual_playthrough((select id from retention_fixture where key='persona'))),
  ('completed', public.start_individual_playthrough((select id from retention_fixture where key='persona'))),
  ('ended', public.start_individual_playthrough((select id from retention_fixture where key='persona')));
reset role;

select set_config('request.jwt.claims', '{"sub":"63100000-0000-4000-8000-000000000092","is_anonymous":true,"role":"authenticated"}', true);
set local role authenticated;
insert into retention_fixture values
  ('viewer', public.start_individual_playthrough((select id from retention_fixture where key='persona'))),
  ('resumed', public.start_individual_playthrough((select id from retention_fixture where key='persona'))),
  ('debrief', (public.configure_host_group_session(true,60,false)->>'sessionId')::uuid);
reset role;

select set_config('request.jwt.claims', '{"sub":"63100000-0000-4000-8000-000000000094","is_anonymous":true,"role":"authenticated"}', true);
set local role authenticated;
insert into retention_fixture values
  ('old_group', (public.configure_host_group_session(true,60,false)->>'sessionId')::uuid);
reset role;

insert into public.group_participants(session_id,user_id)
select id, '63100000-0000-4000-8000-000000000094' from retention_fixture where key='debrief';
insert into public.group_session_questions(session_id,position,scenario_id)
select g.session_id,1,c.scenario_id from public.group_sessions g
cross join lateral (select scenario_id from public.choices where version_id=g.version_id limit 1) c
where g.session_id=(select id from retention_fixture where key='debrief')
on conflict do nothing;
insert into public.group_votes(session_id,scenario_id,participant_id,choice_id)
select q.session_id,q.scenario_id,m.participant_id,
  (select choice_id from public.choices where scenario_id=q.scenario_id limit 1)
from public.group_session_questions q join public.group_participants m using(session_id)
where q.session_id=(select id from retention_fixture where key='debrief') and q.position=1;

update public.group_sessions set status='closed', round_state='completed'
where session_id=(select id from retention_fixture where key='debrief');
update public.playthroughs set status='completed', current_day=30
where playthrough_id in (select id from retention_fixture where key in ('completed','viewer'));
update public.playthroughs set status='ended'
where playthrough_id=(select id from retention_fixture where key='ended');

insert into public.player_responses(response_id,playthrough_id,choice_id,balance_change_applied,balance_after,answered_at,version_id)
select gen_random_uuid(),p.playthrough_id,c.choice_id,0,p.current_balance,now(),p.version_id
from public.playthroughs p
cross join lateral (
  select c.choice_id from public.choices c join public.scenarios s using (scenario_id,version_id)
  where c.version_id=p.version_id and c.requires_cac is not true and s.category_id is not null
  order by c.choice_id limit 1
) c
where p.playthrough_id in (select id from retention_fixture where key in ('abandoned','completed','ended','viewer'));

-- Age fixture rows while preserving FK enforcement.
alter table public.playthroughs disable trigger stamp_run_activity;
update public.playthroughs set last_gameplay_at=now()-interval '31 days'
where playthrough_id in (select id from retention_fixture where key in ('abandoned','completed','ended','resumed'));
alter table public.playthroughs enable trigger stamp_run_activity;
alter table public.group_sessions disable trigger stamp_group_activity;
update public.group_sessions set last_gameplay_at=now()-interval '31 days'
where session_id=(select id from retention_fixture where key='old_group');
alter table public.group_sessions enable trigger stamp_group_activity;

select set_config('request.jwt.claims', '{"sub":"63100000-0000-4000-8000-000000000092","is_anonymous":true,"role":"authenticated"}', true);
set local role authenticated;
do $$
begin
  assert public.touch_individual_playthrough((select id from retention_fixture where key='resumed'));
  assert not public.touch_individual_playthrough((select id from retention_fixture where key='abandoned'));
  begin
    perform retention_private.cleanup(false);
    raise exception 'Participant could invoke maintenance';
  exception when insufficient_privilege then null;
  end;
end
$$;
reset role;

do $$
declare
  retained uuid := (select id from retention_fixture where key='completed');
  abandoned uuid := (select id from retention_fixture where key='abandoned');
  expenses integer := (select count(*) from public.playthrough_expenses where playthrough_id=retained);
  review_session uuid := (select id from retention_fixture where key='debrief');
begin
  assert expenses > 0, 'Choose published content with individual expenses';
  assert exists (select 1 from public.player_responses where playthrough_id=abandoned);
  assert (retention_private.cleanup()->>'playthroughs_to_delete')::integer >= 1;
  assert exists (select 1 from public.playthroughs where playthrough_id=abandoned);
  perform retention_private.cleanup(false);
  assert not exists (select 1 from auth.users where id='63100000-0000-4000-8000-000000000091');
  assert exists (select 1 from auth.users where id='63100000-0000-4000-8000-000000000093');
  assert not exists (select 1 from public.playthroughs where playthrough_id=abandoned);
  assert not exists (select 1 from public.player_responses where playthrough_id=abandoned);
  assert not exists (select 1 from public.playthrough_expenses where playthrough_id=abandoned);
  assert exists (select 1 from public.playthroughs where playthrough_id=retained and owner_user_id is null);
  assert exists (select 1 from public.playthroughs where
    playthrough_id=(select id from retention_fixture where key='ended') and owner_user_id is null);
  assert expenses = (select count(*) from public.playthrough_expenses where playthrough_id=retained);
  assert exists (select 1 from public.playthroughs where playthrough_id=(select id from retention_fixture where key='resumed'));
  assert not exists (select 1 from public.group_sessions where session_id=(select id from retention_fixture where key='old_group'));
  assert exists (select 1 from public.group_votes where session_id=review_session);
  -- Deletion of an Auth identity independently of the cleanup must also preserve the vote.
  delete from auth.users where id='63100000-0000-4000-8000-000000000094';
  assert exists (select 1 from public.group_participants where session_id=review_session and user_id is null);
  assert exists (select 1 from public.group_votes where session_id=review_session);
end
$$;

set local role authenticated;
do $$
declare
  summary jsonb := public.get_individual_result_comparisons((select id from retention_fixture where key='viewer'));
  review jsonb := public.get_group_session_review((select id from retention_fixture where key='debrief'));
begin
  assert (summary->0->>'responses')::integer >= 2, 'Detached terminal answers must still count';
  assert jsonb_array_length(review)=1, 'Retained votes must still appear in the closed debrief';
end
$$;
reset role;

alter table public.group_sessions disable trigger stamp_group_activity;
update public.group_sessions set closed_for_debrief_at=now()-interval '31 days'
where session_id=(select id from retention_fixture where key='debrief');
alter table public.group_sessions enable trigger stamp_group_activity;
select retention_private.cleanup(false);
do $$
begin
  assert exists (select 1 from public.group_sessions where session_id=(select id from retention_fixture where key='debrief'));
  assert not exists (select 1 from public.group_votes where session_id=(select id from retention_fixture where key='debrief'));
  assert (retention_private.cleanup(false)->>'group_votes_to_delete')::integer = 0;
end
$$;

rollback;
