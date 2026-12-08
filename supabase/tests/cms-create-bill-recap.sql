-- Local only. Use an active staff fixture and a published edition with personas.
begin;

do $$
declare
  staff uuid;
  draft uuid;
  household uuid;
  expense uuid;
  category uuid;
  scenario uuid;
  saved jsonb;
begin
  select user_id into strict staff from public.cac_staff where active limit 1;
  perform set_config('request.jwt.claims', jsonb_build_object(
    'sub', staff, 'role', 'authenticated', 'is_anonymous', false)::text, true);
  draft := public.cms_create_draft(public.get_live_content_version(), 'Bill recap test', gen_random_uuid());
  select persona_id into strict household from public.personas where version_id=draft limit 1;
  select category_id into strict category from public.categories limit 1;
  insert into public.persona_expenses(persona_id,version_id,name,amount,first_due_day,late_fee_amount)
  values(household,draft,'Bill under test',25,8,5) returning expense_id into expense;

  execute 'set local role authenticated';
  begin
    perform public.cms_create_bill_recap(draft,-1,gen_random_uuid(),expense,
      'Stale recap','Stale description.',category,'[]','[]');
    raise exception 'A stale revision created a recap';
  exception when serialization_failure then null;
  end;
  saved := public.cms_create_bill_recap(draft,0,gen_random_uuid(),expense,
    'Bill recap test','Reflect on this bill.',category,'[]','[]');
  scenario := (saved->>'scenario_id')::uuid;
  assert (saved->>'revision')::integer = 1;
  assert public.cms_read_draft(draft)->'bill_links' @> jsonb_build_array(
    jsonb_build_object('expense_id',expense,'scenario_id',scenario,'version_id',draft));
  begin
    perform public.cms_create_bill_recap(draft,1,gen_random_uuid(),expense,
      'Duplicate','Duplicate.',category,'[]','[]');
    raise exception 'Duplicate creation succeeded';
  exception when raise_exception then
    assert sqlerrm like 'This expense already has a linked scenario%';
  end;
  saved := public.cms_save_scenario_content(draft,1,gen_random_uuid(),scenario,
    'Updated bill recap','Reflect on this bill.',category,household,'non_scheduled',null,'[]','[]');
  assert (saved->>'revision')::integer = 2;
  perform set_config('request.jwt.claims', jsonb_build_object(
    'sub', gen_random_uuid(), 'role', 'authenticated', 'is_anonymous', true)::text, true);
  begin
    perform public.cms_create_bill_recap(draft,1,gen_random_uuid(),expense,
      'Unauthorized','Unauthorized.',category,'[]','[]');
    raise exception 'Nonstaff creation succeeded';
  exception when insufficient_privilege then null;
  end;
  execute 'reset role';

  assert exists(select from public.scenario_library_metadata
    where scenario_id=scenario and version_id=draft and engine='bill');
  assert exists(select from public.scenarios
    where scenario_id=scenario and persona_intent=household and schedule_type='non_scheduled'
      and title='Updated bill recap');
  assert exists(select from public.persona_expenses
    where expense_id=expense and first_due_day=8 and amount=25 and late_fee_amount=5);
end
$$;

rollback;
