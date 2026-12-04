begin;
set local lock_timeout = '5s';
-- 20261203000000_popup_event_storage.sql
-- The edition is part of each trigger reference, even when the trigger's UUID
-- is globally unique. A draft must refer to its own copy of the cause.
create unique index choices_popup_trigger_edition
  on public.choices (version_id, choice_id);
create unique index expenses_popup_trigger_edition
  on public.persona_expenses (version_id, expense_id);

create table public.popup_events (
  version_id uuid not null references public.content_versions(version_id) on delete cascade,
  popup_event_id uuid not null default gen_random_uuid(),
  cause_choice_id uuid,
  cause_bill_expense_id uuid,
  delay_in_days integer not null check (delay_in_days >= 1),
  visible boolean not null default false,
  description text,
  missed_work_days numeric not null default 0
    check (missed_work_days >= 0 and missed_work_days < 'Infinity'::numeric),
  weekly_pay_effect text not null default 'unchanged'
    check (weekly_pay_effect in ('unchanged', 'zero', 'add', 'percent')),
  weekly_pay_change numeric(12,2) not null default 0,
  balance_change numeric(12,2) not null default 0,
  primary key (version_id, popup_event_id),
  constraint popup_events_choice_or_bill check (num_nonnulls(cause_choice_id, cause_bill_expense_id) = 1),
  constraint popup_events_visible_description check (not visible or nullif(btrim(description), '') is not null),
  constraint popup_events_pay_change check (
    weekly_pay_change <> 'NaN'::numeric and (weekly_pay_effect in ('add', 'percent') or weekly_pay_change = 0)
  ),
  constraint popup_events_balance_change check (balance_change <> 'NaN'::numeric),
  constraint popup_events_cause_choice foreign key (version_id, cause_choice_id)
    references public.choices(version_id, choice_id) deferrable initially deferred,
  -- A bill reference always means the committed Ignore action.
  constraint popup_events_cause_bill foreign key (version_id, cause_bill_expense_id)
    references public.persona_expenses(version_id, expense_id) deferrable initially deferred
);

create index popup_events_choice_lookup on public.popup_events (version_id, cause_choice_id)
  where cause_choice_id is not null;
create index popup_events_bill_lookup on public.popup_events (version_id, cause_bill_expense_id)
  where cause_bill_expense_id is not null;

alter table public.popup_events enable row level security;
revoke all on public.popup_events from public, anon, authenticated;

alter table public.playthroughs add column pending_missed_work_days numeric not null default 0
  check (pending_missed_work_days >= 0 and pending_missed_work_days < 'Infinity'::numeric);
alter table public.group_sessions add column pending_missed_work_days numeric not null default 0
  check (pending_missed_work_days >= 0 and pending_missed_work_days < 'Infinity'::numeric);

create schema if not exists popup_private;
revoke all on schema popup_private from public, anon, authenticated;

create function popup_private.initialize_missed_work_days()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.pending_missed_work_days := 0;
  return new;
end
$$;
create trigger initialize_individual_missed_work_days before insert on public.playthroughs
for each row execute function popup_private.initialize_missed_work_days();
create trigger initialize_group_missed_work_days before insert on public.group_sessions
for each row execute function popup_private.initialize_missed_work_days();
revoke all on function popup_private.initialize_missed_work_days()
  from public, anon, authenticated, service_role;

create unique index playthrough_expenses_popup_owner
  on public.playthrough_expenses (playthrough_id, playthrough_expense_id);

create table popup_private.instances (
  instance_id uuid primary key default gen_random_uuid(),
  version_id uuid not null,
  popup_event_id uuid not null,
  playthrough_id uuid references public.playthroughs(playthrough_id) on delete cascade,
  group_session_id uuid references public.group_sessions(session_id) on delete cascade,
  individual_bill_id uuid,
  group_bill_id uuid,
  trigger_day integer not null check (trigger_day between 1 and 30),
  due_day bigint not null check (due_day > trigger_day),
  applied_at timestamptz,
  canceled_at timestamptz,
  continued_at timestamptz,
  foreign key (version_id, popup_event_id) references public.popup_events(version_id, popup_event_id),
  check (num_nonnulls(playthrough_id, group_session_id) = 1),
  check (individual_bill_id is null or playthrough_id is not null),
  check (group_bill_id is null or group_session_id is not null),
  foreign key (group_session_id, group_bill_id)
    references group_private.bill_occurrences(session_id, bill_id),
  foreign key (playthrough_id, individual_bill_id)
    references public.playthrough_expenses(playthrough_id, playthrough_expense_id),
  check (num_nonnulls(applied_at, canceled_at) <= 1),
  check (continued_at is null or applied_at is not null)
);

-- A scenario may occur again on a later day. Bill events are limited to once
-- per occurrence, even when an Ignore submission is retried on another day.
create unique index popup_individual_choice_once
  on popup_private.instances (playthrough_id, popup_event_id, trigger_day)
  where playthrough_id is not null and individual_bill_id is null;
create unique index popup_group_choice_once
  on popup_private.instances (group_session_id, popup_event_id, trigger_day)
  where group_session_id is not null and group_bill_id is null;
create unique index popup_individual_bill_once
  on popup_private.instances (individual_bill_id, popup_event_id)
  where individual_bill_id is not null;
create unique index popup_group_bill_once
  on popup_private.instances (group_bill_id, popup_event_id)
  where group_bill_id is not null;
create index popup_individual_due
  on popup_private.instances (playthrough_id, due_day)
  where playthrough_id is not null and applied_at is null and canceled_at is null;
create index popup_group_due
  on popup_private.instances (group_session_id, due_day)
  where group_session_id is not null and applied_at is null and canceled_at is null;

alter table popup_private.instances enable row level security;
revoke all on popup_private.instances from public, anon, authenticated;

create function popup_private.paycheck(weekly_pay numeric, missed_days numeric)
returns numeric
language sql immutable strict
set search_path = ''
as $$
  select greatest(0, weekly_pay - round(weekly_pay * missed_days / 5, 2))
$$;

revoke all on function popup_private.paycheck(numeric, numeric) from public, anon, authenticated;

-- 20261203001000_popup_event_authoring.sql
create trigger cms_content_guard before insert or update or delete on public.popup_events
for each row execute function cms_private.content_guard();

-- Popup IDs are stable within the content lineage. The cause IDs belong to
-- the destination edition and are remapped using its existing CMS lineage.
create function cms_private.remap_popup_event(item jsonb, target_version uuid)
returns jsonb language plpgsql stable set search_path = '' as $$
declare
  field_name text;
  mapped_id uuid;
begin
  foreach field_name in array array['cause_choice_id', 'cause_bill_expense_id'] loop
    if item->>field_name is not null then
      select draft_id into strict mapped_id
      from cms_private.lineage
      where version_id = target_version and source_id = (item->>field_name)::uuid
        and table_name = case field_name when 'cause_choice_id' then 'choices' else 'persona_expenses' end;
      item := jsonb_set(item, array[field_name], to_jsonb(mapped_id));
    end if;
  end loop;
  return jsonb_set(item, '{version_id}', to_jsonb(target_version));
end
$$;

-- Register the new relation with existing catalogue-based CMS operations.
-- Check the expected source expressions so migration drift fails atomically.
do $integrate$
declare
  proc regprocedure;
  definition text;
  before_text text;
  after_text text;
  patch record;
begin
  for patch in select * from (values
    ('cms_private.create_content_draft(uuid,text,uuid)', $a$'scenario_edition_prices'];$a$, $b$'scenario_edition_prices','popup_events'];$b$),
    ('cms_private.content_snapshot(uuid)', $a$'scenario_edition_prices']) t;$a$, $b$'scenario_edition_prices','popup_events']) t;$b$),
    ('cms_private.copy_content_graph(uuid,uuid,jsonb)', $a$'scenario_edition_prices'];$a$, $b$'scenario_edition_prices','popup_events'];$b$),
    ('cms_private.copy_content_graph(uuid,uuid,jsonb)', $a$AND NOT (n.nspname='group_private'$a$, $b$AND NOT (n.nspname='popup_private' AND r.relname='instances') AND NOT (n.nspname='group_private'$b$),
    ('cms_private.copy_content_graph(uuid,uuid,jsonb)', $a$item:=jsonb_set(item,'{version_id}',to_jsonb(v));$a$, $b$item:=CASE WHEN t='popup_events' THEN cms_private.remap_popup_event(item,v) ELSE jsonb_set(item,'{version_id}',to_jsonb(v)) END;$b$),
    ('cms_private.verify_numerical_graph(jsonb,uuid)', $a$'scenario_edition_prices'] LOOP$a$, $b$'scenario_edition_prices','popup_events'] LOOP$b$),
    ('cms_private.verify_numerical_graph(jsonb,uuid)', $a$item:=jsonb_set(item,'{version_id}',to_jsonb(p_target));$a$, $b$item:=CASE WHEN t='popup_events' THEN cms_private.remap_popup_event(item,p_target) ELSE jsonb_set(item,'{version_id}',to_jsonb(p_target)) END;$b$),
    ('cms_private.content_preflight(uuid)', $a$'scenario_edition_prices'];$a$, $b$'scenario_edition_prices','popup_events'];$b$),
    ('cms_private.publish_content_draft(uuid,integer,uuid,text,jsonb)', $a$'public.scenario_edition_prices'::regclass];$a$, $b$'public.scenario_edition_prices'::regclass,'public.popup_events'::regclass];$b$),
    ('public.cms_delete_draft(uuid,integer)', $a$'cms_private.choice_order'::regclass,$a$, $b$'public.popup_events'::regclass,'cms_private.choice_order'::regclass,$b$),
    ('public.cms_delete_draft(uuid,integer)', $a$FOREACH t IN ARRAY ARRAY[$a$, $b$FOREACH t IN ARRAY ARRAY['public.popup_events',$b$)
  ) as changes(signature, needle, replacement)
  loop
    proc := patch.signature::regprocedure;
    definition := pg_get_functiondef(proc);
    before_text := patch.needle;
    after_text := patch.replacement;
    if strpos(definition, before_text) = 0 then
      raise exception 'Popup CMS integration requires review of %', proc;
    end if;
    execute replace(definition, before_text, after_text);
  end loop;
end
$integrate$;

alter function public.cms_read_draft(uuid) rename to cms_read_draft_before_popup_events;
revoke all on function public.cms_read_draft_before_popup_events(uuid)
  from public, anon, authenticated, service_role;

create function public.cms_read_draft(p_version uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  return public.cms_read_draft_before_popup_events(p_version) || jsonb_build_object('popup_events', coalesce(
    (select jsonb_agg(to_jsonb(e) order by e.popup_event_id)
     from public.popup_events e where e.version_id = p_version), '[]'::jsonb
  ));
end
$$;

create function public.cms_write_popup_event(
  p_version uuid, p_revision integer, p_request uuid, p_event uuid, p_fields jsonb
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  workspace cms_private.workspaces;
  prior cms_private.receipts;
  event public.popup_events;
  payload jsonb := jsonb_build_array('popup_event', p_revision, p_event, p_fields);
  result jsonb;
begin
  perform cms_private.require_staff();
  select * into strict workspace
  from cms_private.workspaces where version_id = p_version for update;
  if not exists (select 1 from public.content_versions where version_id = p_version
                 and cms_managed and status = 'draft' and published_at is null) then
    raise exception 'Editable CMS draft required';
  end if;
  if p_request is null then raise exception 'Request ID required'; end if;
  select * into prior from cms_private.receipts
  where version_id = p_version and request_id = p_request;
  if found then
    if prior.actor is distinct from auth.uid() or prior.payload is distinct from payload then
      raise exception 'Request reused with different input';
    end if;
    return prior.result;
  end if;
  if workspace.revision is distinct from p_revision then
    raise exception 'Draft changed. Reload before saving.' using errcode = '40001';
  end if;

  if p_event is not null and not exists (
    select 1 from public.popup_events where version_id = p_version and popup_event_id = p_event
  ) then raise exception 'Popup event does not belong to this draft'; end if;
  if p_fields is null then
    if p_event is null then raise exception 'Popup event required for deletion'; end if;
    delete from public.popup_events where version_id = p_version and popup_event_id = p_event;
  else
    if jsonb_typeof(p_fields) <> 'object' then raise exception 'Popup fields must be an object'; end if;
    if (p_fields->>'weekly_pay_change')::numeric <> round((p_fields->>'weekly_pay_change')::numeric, 2)
       or (p_fields->>'balance_change')::numeric <> round((p_fields->>'balance_change')::numeric, 2)
    then raise exception 'Popup money amounts must have at most two decimal places'; end if;
    event := jsonb_populate_record(null::public.popup_events, p_fields);
    event.version_id := p_version;
    event.popup_event_id := coalesce(p_event, gen_random_uuid());
    insert into public.popup_events values (event.*)
    on conflict (version_id, popup_event_id) do update set
      cause_choice_id = excluded.cause_choice_id,
      cause_bill_expense_id = excluded.cause_bill_expense_id,
      delay_in_days = excluded.delay_in_days,
      visible = excluded.visible,
      description = excluded.description,
      missed_work_days = excluded.missed_work_days,
      weekly_pay_effect = excluded.weekly_pay_effect,
      weekly_pay_change = excluded.weekly_pay_change,
      balance_change = excluded.balance_change;
    p_event := event.popup_event_id;
  end if;
  update cms_private.workspaces set revision = revision + 1, updated_at = now()
  where version_id = p_version returning revision into workspace.revision;
  result := jsonb_build_object('popup_event_id', p_event, 'revision', workspace.revision);
  insert into cms_private.receipts(version_id, request_id, actor, payload, result)
  values (p_version, p_request, auth.uid(), payload, result);
  return result;
end
$$;

create function cms_private.prevent_popup_cause_removal()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  cause_id uuid;
  dependent_ids text;
begin
  if tg_table_name = 'choices' then cause_id := old.choice_id;
  else cause_id := old.expense_id;
  end if;
  select string_agg(popup_event_id::text, ', ' order by popup_event_id) into dependent_ids
  from public.popup_events where version_id = old.version_id
    and case tg_table_name when 'choices' then cause_choice_id = cause_id
                           else cause_bill_expense_id = cause_id end;
  if dependent_ids is not null then
    raise exception 'This trigger has dependent popup events. Update or remove them first.'
      using detail = dependent_ids;
  end if;
  return old;
end
$$;

create trigger protect_popup_choice before delete on public.choices
for each row execute function cms_private.prevent_popup_cause_removal();
create trigger protect_popup_bill before delete on public.persona_expenses
for each row execute function cms_private.prevent_popup_cause_removal();

revoke all on function cms_private.remap_popup_event(jsonb,uuid),
  cms_private.prevent_popup_cause_removal(),
  public.cms_read_draft(uuid), public.cms_write_popup_event(uuid,integer,uuid,uuid,jsonb)
  from public, anon, authenticated, service_role;
grant execute on function public.cms_read_draft(uuid),
  public.cms_write_popup_event(uuid,integer,uuid,uuid,jsonb) to authenticated;

notify pgrst, 'reload schema';

-- 20261203002000_popup_event_scheduling.sql
create function popup_private.schedule_individual_choice()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  -- The protected scenario submission already holds the run lock.
  insert into popup_private.instances(
    version_id, popup_event_id, playthrough_id, trigger_day, due_day
  )
  select e.version_id, e.popup_event_id, r.playthrough_id, r.current_day,
         r.current_day::bigint + e.delay_in_days
  from public.playthroughs r
  join public.popup_events e on e.version_id = r.version_id and e.cause_choice_id = new.choice_id
  where r.playthrough_id = new.playthrough_id and r.version_id = new.version_id
    and r.session_id is null and r.status = 'active'
  on conflict do nothing;
  return new;
end
$$;

create trigger schedule_choice_popups after insert on public.player_responses
for each row execute function popup_private.schedule_individual_choice();

create function popup_private.schedule_group_choice(
  session_id uuid, edition uuid, choice_id uuid, day integer
) returns void language sql set search_path = '' as $$
  insert into popup_private.instances(
    version_id, popup_event_id, group_session_id, trigger_day, due_day
  )
  select e.version_id, e.popup_event_id, session_id, day, day::bigint + e.delay_in_days
  from public.popup_events e
  where e.version_id = edition and e.cause_choice_id = choice_id
  on conflict do nothing
$$;

do $hook$
declare
  definition text := pg_get_functiondef('group_private.control_session(uuid,text)'::regprocedure);
  anchor constant text := 'update public.group_sessions set shared_balance=shared_balance+coalesce(group_private.choice_balance_change(winning_choice),0)';
begin
  if strpos(definition, anchor) = 0 then
    raise exception 'Group popup integration requires the committed-choice transition';
  end if;
  execute replace(definition, anchor,
    'perform popup_private.schedule_group_choice(s.session_id,s.version_id,winning_choice.choice_id,s.current_question_number); '
    || anchor);
  update cms_private.publication_runtime_contract
  set definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
  where to_regprocedure(signature) = 'group_private.control_session(uuid,text)'::regprocedure;
end
$hook$;

create function popup_private.track_individual_bill()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  -- Ignore, direct payment, and CAC settlement hold the same run row lock.
  if old.paid_at is null and new.paid_at is not null then
    update popup_private.instances set canceled_at = clock_timestamp()
    where individual_bill_id = new.playthrough_expense_id
      and applied_at is null and canceled_at is null;
  elsif old.ignored_at is null and new.ignored_at is not null and new.paid_at is null then
    insert into popup_private.instances(
      version_id, popup_event_id, playthrough_id, individual_bill_id, trigger_day, due_day
    )
    select e.version_id, e.popup_event_id, r.playthrough_id, new.playthrough_expense_id,
           r.current_day, r.current_day::bigint + e.delay_in_days
    from public.playthroughs r
    join public.popup_events e on e.version_id = r.version_id and e.cause_bill_expense_id = new.expense_id
    where r.playthrough_id = new.playthrough_id and r.version_id = new.version_id
      and r.status = 'active' and r.session_id is null
    on conflict do nothing;
  end if;
  return new;
end
$$;

create trigger track_individual_bill_popups after update of ignored_at, paid_at on public.playthrough_expenses
for each row execute function popup_private.track_individual_bill();

create function popup_private.track_group_bill()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  -- Only the host's committed resolution writes the occurrence.
  if old.paid_day is null and new.paid_day is not null then
    update popup_private.instances set canceled_at = clock_timestamp()
    where group_bill_id = new.bill_id and applied_at is null and canceled_at is null;
  elsif old.ignored_at is null and new.ignored_at is not null and new.paid_day is null then
    insert into popup_private.instances(
      version_id, popup_event_id, group_session_id, group_bill_id, trigger_day, due_day
    )
    select e.version_id, e.popup_event_id, s.session_id, new.bill_id,
           s.current_question_number, s.current_question_number::bigint + e.delay_in_days
    from public.group_sessions s
    join public.popup_events e on e.version_id = s.version_id and e.cause_bill_expense_id = new.expense_id
    where s.session_id = new.session_id and s.status = 'open'
    on conflict do nothing;
  end if;
  return new;
end
$$;

create trigger track_group_bill_popups after update of ignored_at, paid_day on group_private.bill_occurrences
for each row execute function popup_private.track_group_bill();

revoke all on function popup_private.schedule_individual_choice(),
  popup_private.schedule_group_choice(uuid,uuid,uuid,integer),
  popup_private.track_individual_bill(), popup_private.track_group_bill()
  from public, anon, authenticated, service_role;

-- 20261203003000_popup_event_individual_progression.sql
create type popup_private.day_effects as (
  balance numeric,
  weekly_pay numeric,
  missed_days numeric,
  awaiting_id uuid,
  description text,
  ended boolean
);

-- Called only inside a protected transition holding the playthrough or group
-- session lock. Bill settlement and popup processing serialize on that lock.
create function popup_private.process_day(
  p_run_id uuid, p_session_id uuid, edition uuid, day_number integer,
  prior_balance numeric, prior_pay numeric, prior_missed_days numeric
) returns popup_private.day_effects language plpgsql set search_path = '' as $$
declare
  effects popup_private.day_effects := row(prior_balance, prior_pay, prior_missed_days, null, null, false);
  item record;
  employed boolean;
begin
  if p_run_id is not null then
    select current_job_id is not null into employed
    from public.playthroughs where playthrough_id = p_run_id and version_id = edition;
  else
    select interview_hired is true and selected_job_id is not null into employed
    from public.group_sessions where session_id = p_session_id and version_id = edition;
  end if;
  for item in
    select i.instance_id, i.individual_bill_id, i.group_bill_id,
           e.visible, e.description, e.balance_change, e.weekly_pay_effect,
           e.weekly_pay_change, e.missed_work_days
    from popup_private.instances i
    join public.popup_events e using (version_id, popup_event_id)
    where i.version_id = edition and i.due_day <= day_number
      and ((p_run_id is not null and i.playthrough_id = p_run_id)
        or (p_session_id is not null and i.group_session_id = p_session_id))
      and i.applied_at is null and i.canceled_at is null
    order by i.due_day, i.trigger_day, i.popup_event_id, i.instance_id
  loop
    if (item.missed_work_days > 0 or item.weekly_pay_effect <> 'unchanged')
       and employed is not true then
      update popup_private.instances set canceled_at = clock_timestamp() where instance_id = item.instance_id;
      continue;
    end if;
    if (item.individual_bill_id is not null and not exists (
          select 1 from public.playthrough_expenses b
          where b.playthrough_expense_id = item.individual_bill_id and b.playthrough_id = p_run_id and b.paid_at is null
        )) or (item.group_bill_id is not null and not exists (
          select 1 from group_private.bill_occurrences b
          where b.bill_id = item.group_bill_id and b.session_id = p_session_id and b.paid_day is null
        )) then
      update popup_private.instances set canceled_at = clock_timestamp() where instance_id = item.instance_id;
      continue;
    end if;

    effects.balance := greatest(0, effects.balance + item.balance_change);
    effects.weekly_pay := case item.weekly_pay_effect
      when 'zero' then 0
      when 'add' then greatest(0, effects.weekly_pay + item.weekly_pay_change)
      when 'percent' then greatest(0, round(effects.weekly_pay * (1 + item.weekly_pay_change / 100), 2))
      else effects.weekly_pay end;
    effects.missed_days := effects.missed_days + item.missed_work_days;
    effects.ended := item.balance_change < 0 and effects.balance = 0;
    update popup_private.instances set applied_at = clock_timestamp() where instance_id = item.instance_id;

    if item.visible then
      effects.awaiting_id := item.instance_id;
      effects.description := item.description;
      return effects;
    end if;
    if effects.ended then return effects; end if;
  end loop;
  return effects;
end
$$;

revoke all on function popup_private.process_day(uuid,uuid,uuid,integer,numeric,numeric,numeric)
  from public, anon, authenticated, service_role;

do $individual$
declare
  validator regprocedure := 'public.valid_employment_document(jsonb)'::regprocedure;
  action_fn regprocedure := 'public.submit_employment_action(uuid,uuid,integer,jsonb)'::regprocedure;
  definition text;
  stages constant text := '''reapply-result'',''income''';
  stage_case constant text := 'when ''income'' then ''day'' when ''day'' then ''day''';
  day_transition constant text := $old$     if st='day' then
       if day=30 then next_stage:='complete';r.status:='completed';
       else
         day:=day+1;
$old$;
  popup_transition constant text := $new$     if st in ('day','popup') then
       if st='day' and day=30 then next_stage:='complete';r.status:='completed';
       else
         if st='popup' then
           update popup_private.instances set continued_at=clock_timestamp()
           where instance_id=(s->'popup'->>'id')::uuid and playthrough_id=r.playthrough_id
             and applied_at is not null and continued_at is null;
           if not found then raise exception 'Popup already continued or unavailable'; end if;
           if (s->'popup'->>'endsRun')::boolean then
             next_stage:='ended'; r.status:='ended';
           end if;
           s:=s-'popup';
         else
           day:=day+1;
         end if;
         if r.status='active' then
           popup_state:=popup_private.process_day(r.playthrough_id,null,r.version_id,day,
             r.current_balance,(s->>'weeklyIncome')::numeric,r.pending_missed_work_days);
           r.current_balance:=popup_state.balance;
           r.pending_missed_work_days:=popup_state.missed_days;
           s:=jsonb_set(s,'{weeklyIncome}',to_jsonb(round(popup_state.weekly_pay,2)::text));
           if popup_state.awaiting_id is not null then
             s:=s||jsonb_build_object('popup',jsonb_build_object('id',popup_state.awaiting_id,
               'description',popup_state.description,'endsRun',popup_state.ended));
             next_stage:='popup';
           elsif popup_state.ended then
             next_stage:='ended';r.status:='ended';
           end if;
         end if;
$new$;
  payday constant text := 'if s->>''hiredDay'' is not null and day>(s->>''hiredDay'')::integer';
  credit constant text := 'delta:=(s->>''weeklyIncome'')::numeric;';
  interview constant text := 'elsif day=2 or (day=3 and s->>''hiredDay'' is null) then';
  persist constant text := 'current_job_id=r.current_job_id,cac_support_enabledabled=r.cac_support_enabledabled,status=r.status';
begin
  definition:=pg_get_functiondef(validator);
  if strpos(definition,stages)=0 then raise exception 'Popup stage validation integration drift'; end if;
  definition:=replace(definition,stages,stages||',''popup''');
  definition:=replace(definition,'''creditedDays'',''reason''','''creditedDays'',''reason'',''popup''');
  -- Optional popup data is required only while that stage is active.
  definition:=replace(definition,' foreach k in array',
    $check$ if s->>'stage'='popup' and (
      jsonb_typeof(s->'popup'->'id') is distinct from 'string'
      or jsonb_typeof(s->'popup'->'description') is distinct from 'string'
      or jsonb_typeof(s->'popup'->'endsRun') is distinct from 'boolean'
    ) then return false; end if;
 foreach k in array$check$);
  -- Keep the legacy required-key list unchanged.
  definition:=replace(definition,'''history'',''creditedDays'',''reason'',''popup''])',
    '''history'',''creditedDays'',''reason''])');
  execute definition;

  definition:=replace(pg_get_functiondef(action_fn), E'\r\n', E'\n');
  if strpos(definition,day_transition)=0 or strpos(definition,stage_case)=0
     or strpos(definition,payday)=0 or strpos(definition,credit)=0
     or strpos(definition,interview)=0 or strpos(definition,persist)=0 then
    raise exception 'Individual popup progression integration drift';
  end if;
  definition:=replace(definition,'next_stage text;','next_stage text; popup_state popup_private.day_effects;');
  definition:=replace(definition,stages,stages||',''popup''');
  definition:=replace(definition,'''assistanceUsed'',''history'',''creditedDays'',''reason'')',
    '''assistanceUsed'',''history'',''creditedDays'',''reason'',''popup'')');
  -- Some editions include a clothing price extension after reason.
  definition:=replace(definition,'''creditedDays'',''reason'',''clothingCost''',
    '''creditedDays'',''reason'',''popup'',''clothingCost''');
  definition:=replace(definition,stage_case,stage_case||' when ''popup'' then ''day''');
  definition:=replace(definition,day_transition,popup_transition);
  definition:=replace(definition,payday,'if next_stage=''day'' and '||substr(payday,4));
  definition:=replace(definition,credit,
    'delta:=popup_private.paycheck((s->>''weeklyIncome'')::numeric,r.pending_missed_work_days); r.pending_missed_work_days:=0;');
  definition:=replace(definition,interview,'elsif next_stage=''day'' and (day=2 or (day=3 and s->>''hiredDay'' is null)) then');
  definition:=replace(definition,persist,persist||',pending_missed_work_days=r.pending_missed_work_days');
  execute definition;

  update cms_private.publication_runtime_contract
  set definition_hash=md5(pg_get_functiondef(to_regprocedure(signature)))
  where to_regprocedure(signature)=action_fn;
end
$individual$;

-- 20261203004000_popup_event_group_progression.sql
alter table public.group_sessions
  add column popup_awaiting_id uuid,
  add column popup_ends_run boolean not null default false,
  add column last_paycheck_amount numeric(12,2);

create function group_private.initialize_popup_fields()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.popup_awaiting_id := null;
  new.popup_ends_run := false;
  new.last_paycheck_amount := null;
  return new;
end
$$;
create trigger initialize_group_popup_fields before insert on public.group_sessions
for each row execute function group_private.initialize_popup_fields();
revoke all on function group_private.initialize_popup_fields()
from public, anon, authenticated, service_role;

-- One trigger owns the day boundary so a visible popup can postpone both
-- payday and opening bills without rerunning the committed previous choice.
drop trigger group_sessions_credit_paycheck on public.group_sessions;
drop trigger group_sessions_open_due_bill on public.group_sessions;

create function group_private.open_scenario_day()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  effects popup_private.day_effects;
begin
  if new.status <> 'open' or new.round_type <> 'scenario'
     or new.round_state <> 'voting'
     or not (new.current_question_number > old.current_question_number
             or (old.popup_awaiting_id is not null and new.popup_awaiting_id is null)) then
    return new;
  end if;

  effects := popup_private.process_day(null, new.session_id, new.version_id,
    new.current_question_number, new.shared_balance, new.weekly_income, new.pending_missed_work_days);
  new.shared_balance := effects.balance;
  new.weekly_income := effects.weekly_pay;
  new.pending_missed_work_days := effects.missed_days;
  if effects.awaiting_id is not null then
    new.popup_awaiting_id := effects.awaiting_id;
    new.popup_ends_run := effects.ended;
    new.round_state := 'results';
    new.round_deadline := null;
    new.active_bill_id := null;
    return new;
  end if;
  if effects.ended then
    new.status := 'closed';
    new.round_state := 'completed';
    new.round_deadline := null;
    new.active_bill_id := null;
    new.current_scenario_id := null;
    return new;
  end if;

  if new.current_question_number in (7, 14, 21, 28)
     and new.employment_stage = 'complete' and new.interview_hired is true
     and new.current_question_number > coalesce(old.last_payday, 0) then
    new.last_paycheck_amount := popup_private.paycheck(new.weekly_income, new.pending_missed_work_days);
    new.shared_balance := new.shared_balance + new.last_paycheck_amount;
    new.last_payday := new.current_question_number;
    new.pending_missed_work_days := 0;
  end if;
  new.bill_vote_round := old.bill_vote_round + 1;
  select b.bill_id into new.active_bill_id
  from group_private.bill_occurrences b
  where b.session_id = new.session_id and b.due_day = new.current_question_number
    and b.paid_day is null and b.ignored_at is null
  order by b.name, b.bill_id limit 1;
  return new;
end
$$;

create trigger group_sessions_open_scenario_day
before update of current_question_number, popup_awaiting_id on public.group_sessions
for each row execute function group_private.open_scenario_day();

revoke all on function group_private.open_scenario_day()
from public, anon, authenticated, service_role;

do $group$
declare
  control_fn regprocedure := 'group_private.control_session(uuid,text)'::regprocedure;
  bill_fn regprocedure := 'group_private.control_bill(uuid,uuid,integer,text)'::regprocedure;
  read_fn regprocedure := 'group_private.read_session_state(uuid)'::regprocedure;
  definition text;
  control_anchor constant text := '  if s.active_bill_id is not null and p_action <> ''close'' then';
  bill_anchor constant text := '  if s.status <> ''open'' or s.round_type <> ''scenario'' then';
  read_anchor constant text := '''weeklyIncome'', s.weekly_income,';
begin
  definition := pg_get_functiondef(control_fn);
  if strpos(definition, control_anchor) = 0 then raise exception 'Group popup control integration drift'; end if;
  execute replace(definition, control_anchor, $control$
  if p_action like 'popup:%' then
    -- This branch runs after the existing host check and session row lock.
    -- A retried acknowledgement cannot acknowledge a different popup.
    if s.status='open' and s.popup_awaiting_id::text=substr(p_action,7) then
      update popup_private.instances set continued_at=clock_timestamp()
      where instance_id=s.popup_awaiting_id and group_session_id=s.session_id
        and applied_at is not null and continued_at is null;
      if not found then raise exception 'Popup unavailable'; end if;
      if s.popup_ends_run then
        update public.group_sessions set popup_awaiting_id=null,popup_ends_run=false,
          status='closed',round_state='completed',round_deadline=null,current_scenario_id=null
        where session_id=s.session_id;
      else
        update public.group_sessions set popup_awaiting_id=null,popup_ends_run=false,
          round_state='voting',round_deadline=clock_timestamp()+make_interval(secs=>decision_duration_seconds)
        where session_id=s.session_id;
      end if;
    end if;
    return group_private.read_session_state(p_session_id);
  end if;
  if s.popup_awaiting_id is not null and p_action <> 'close' then
    return jsonb_build_object('error','Continue the popup event first.');
  end if;
$control$ || control_anchor);

  definition := pg_get_functiondef(bill_fn);
  if strpos(definition, bill_anchor) = 0 then raise exception 'Group popup bill integration drift'; end if;
  execute replace(definition, bill_anchor,
    '  if s.popup_awaiting_id is not null or s.status <> ''open'' or s.round_type <> ''scenario'' then');

  definition := pg_get_functiondef(read_fn);
  if strpos(definition, read_anchor) = 0 then raise exception 'Group popup snapshot integration drift'; end if;
  execute replace(definition, read_anchor, read_anchor || $read$
    'lastPaycheckAmount', s.last_paycheck_amount,
    'popup', (select jsonb_build_object('id', i.instance_id, 'description', e.description)
      from popup_private.instances i join public.popup_events e using(version_id,popup_event_id)
      where i.instance_id=s.popup_awaiting_id and i.group_session_id=s.session_id and s.status='open'),
$read$);

  update cms_private.publication_runtime_contract
  set definition_hash=md5(pg_get_functiondef(to_regprocedure(signature)))
  where to_regprocedure(signature) in (control_fn, read_fn);
end
$group$;

-- 20261203005000_popup_employment_eligibility.sql
create function popup_private.job_only_card(card_key text)
returns boolean language sql immutable set search_path = '' as $$
  select coalesce(card_key in ('D021','D025','D027','D029','D046','D051'), false)
$$;

create function popup_private.scenario_requires_job(edition uuid, scenario uuid)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select 1 from public.scenario_library_metadata m
    where m.version_id = edition and m.scenario_id = scenario
      and (m.requires_employment or popup_private.job_only_card(m.library_key))
  )
$$;

-- Legacy editions retain their stored rows. New edition writes persist the
-- requirement explicitly, and runtime also recognizes older edition copies.
create function popup_private.mark_job_only_card()
returns trigger language plpgsql set search_path = '' as $$
begin
  if popup_private.job_only_card(new.library_key) then new.requires_employment := true; end if;
  return new;
end
$$;
create trigger set_job_only_card before insert or update on public.scenario_library_metadata
for each row execute function popup_private.mark_job_only_card();

create or replace function public.individual_scenario_candidates(v uuid,p uuid,d integer,employed boolean)
returns table(scenario_id uuid,scheduled boolean)
language sql stable set search_path = '' as $$
  select s.scenario_id,s.schedule_type='scheduled'
  from public.scenarios s
  left join public.scenario_library_metadata m using(scenario_id,version_id)
  where s.version_id=v and s.persona_intent=p
    and (m.scenario_id is null or (m.enabled and m.engine='ordinary'
      and (not (m.requires_employment or popup_private.job_only_card(m.library_key)) or employed is true)))
    and ((s.schedule_type='scheduled' and s.default_day=d)
      or (s.schedule_type='non_scheduled' and m.library_key<>'D005'))
$$;

create function popup_private.group_vote_requires_job()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  session public.group_sessions;
begin
  select * into session from public.group_sessions
  where session_id = new.session_id for update;
  if popup_private.scenario_requires_job(session.version_id, new.scenario_id)
     and (session.interview_hired is not true or session.selected_job_id is null) then
    raise exception 'This scenario requires employment';
  end if;
  return new;
end
$$;
create trigger group_vote_requires_job before insert or update on public.group_votes
for each row execute function popup_private.group_vote_requires_job();

create or replace function public.bill_description(p_occurrence uuid)
returns text language sql stable security definer set search_path = '' as $$
  select case when m.library_key = 'D013' and p.current_job_id is null
    then null
    else s.description end
  from public.playthrough_expenses e
  join public.playthroughs p using(playthrough_id,version_id)
  join public.scenario_bill_links l using(expense_id,version_id)
  join public.scenarios s on s.scenario_id=l.scenario_id and s.version_id=l.version_id
  left join public.scenario_library_metadata m on m.scenario_id=s.scenario_id and m.version_id=s.version_id
  where e.playthrough_expense_id=p_occurrence and p.owner_user_id=auth.uid()
    and p.session_id is null and public.is_individual_player()
$$;

do $integrate$
declare
  patch record;
  original text;
begin
  for patch in select * from (values
    ('public.submit_scenario_decision(uuid,uuid,uuid)',
      ' SELECT * INTO c FROM public.choices',
      $new$ IF r.current_job_id IS NULL AND popup_private.scenario_requires_job(r.version_id,p_scenario_id)
      THEN RAISE EXCEPTION 'This scenario requires employment'; END IF;
 SELECT * INTO c FROM public.choices$new$),
    ('group_private.open_scenario_day()',
      '  effects := popup_private.process_day',
      $new$  if (new.interview_hired is not true or new.selected_job_id is null)
     and popup_private.scenario_requires_job(new.version_id, new.current_scenario_id) then
    new.current_scenario_id := null;
  end if;
  effects := popup_private.process_day$new$),
    ('group_private.control_session(uuid,text)',
      '      if winning_choice.choice_id is not null then',
      $new$      if winning_choice.choice_id is not null and
        (s.interview_hired is not true or s.selected_job_id is null) and
        popup_private.scenario_requires_job(s.version_id,s.current_scenario_id) then
        raise exception 'This scenario requires employment';
      end if;
      if winning_choice.choice_id is not null then$new$),
    ('cms_private.verify_numerical_graph(jsonb,uuid)',
      $old$ FOR effect IN SELECT a.row_id$old$,
      $new$ IF t='scenario_library_metadata' AND popup_private.job_only_card(item->>'library_key') THEN
   item:=jsonb_set(item,'{requires_employment}','true'::jsonb);
 END IF;
 FOR effect IN SELECT a.row_id$new$)
  ) as patches(signature, anchor, replacement)
  loop
    original := pg_get_functiondef(patch.signature::regprocedure);
    if strpos(original,patch.anchor)=0 then raise exception 'Employment eligibility integration drift in %',patch.signature; end if;
    execute replace(original,patch.anchor,patch.replacement);
  end loop;
  update cms_private.publication_runtime_contract
  set definition_hash = md5(pg_get_functiondef(to_regprocedure(signature)))
  where to_regprocedure(signature) in (
    'public.submit_scenario_decision(uuid,uuid,uuid)'::regprocedure,
    'group_private.control_session(uuid,text)'::regprocedure,
    'public.individual_scenario_candidates(uuid,uuid,integer,boolean)'::regprocedure
  );
end
$integrate$;

revoke all on function popup_private.job_only_card(text),
  popup_private.scenario_requires_job(uuid,uuid), popup_private.mark_job_only_card(),
  popup_private.group_vote_requires_job()
from public, anon, authenticated, service_role;
commit;
