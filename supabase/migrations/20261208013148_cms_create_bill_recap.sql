begin;

create function public.cms_create_bill_recap(
  p_version uuid, p_revision integer, p_request uuid, p_expense uuid,
  p_title text, p_description text, p_category uuid, p_choices jsonb,
  p_facts jsonb, p_image_path text default null
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  saved jsonb;
  scenario uuid;
  household uuid;
begin
  perform cms_private.require_staff();
  perform 1 from cms_private.workspaces where version_id = p_version for update;

  select persona_id into household from public.persona_expenses
  where version_id = p_version and expense_id = p_expense;
  if not found then
    raise exception 'Choose a saved expense from this draft';
  end if;
  if exists (select 1 from public.scenario_bill_links where expense_id = p_expense) then
    raise exception 'This expense already has a linked scenario. Reload the draft to open it.';
  end if;

  if p_image_path is null then
    saved := public.cms_save_scenario_content(
      p_version, p_revision, p_request, null, p_title, p_description,
      p_category, household, 'non_scheduled', null, p_choices, p_facts
    );
  else
    saved := public.cms_save_scenario_with_image(
      p_version, p_revision, p_request, null, p_title, p_description,
      p_category, household, 'non_scheduled', null, p_choices, p_facts, p_image_path
    );
  end if;

  scenario := (saved->>'scenario_id')::uuid;
  update public.scenario_library_metadata set engine = 'bill'
  where scenario_id = scenario and version_id = p_version;
  if not found then
    raise exception 'Bill recap library metadata is missing';
  end if;
  insert into public.scenario_bill_links (expense_id, scenario_id, version_id)
  values (p_expense, scenario, p_version);

  return saved;
end
$$;

revoke all on function public.cms_create_bill_recap(uuid,integer,uuid,uuid,text,text,uuid,jsonb,jsonb,text)
  from public, anon, authenticated, service_role;
grant execute on function public.cms_create_bill_recap(uuid,integer,uuid,uuid,text,text,uuid,jsonb,jsonb,text)
  to authenticated;
notify pgrst, 'reload schema';

commit;
