-- Run in the local database with an authenticated CAC staff test session.
-- Uses the same protected draft operations as the CMS and leaves the draft unpublished.
do $d025$
declare
  draft_name constant text := 'D025 childcare popup test';
  prompt constant text := 'The family friend who usually picks Maya up from her childcare center and watches her while you work is sick and cannot help for the next two days. Because the center closes before your shift ends, your quick solution is to book a last-minute babysitter through an on-demand care app who can drive to pick Maya up and watch her at home.';
  callout constant text := 'Call out of work for two days to watch Maya yourself';
  general_fact constant text := 'A Census Bureau study of U.S. households found that problems finding adequate childcare were accompanied by time away from work.';
  source uuid;
  draft_id uuid;
  draft jsonb;
  scenario jsonb;
  choice_payload jsonb;
  fact_payload jsonb;
  saved_choice uuid;
  result jsonb;
begin
  if public.is_cac_staff() is not true then raise exception 'Active CAC staff session required'; end if;
  select version_id into strict source from public.content_versions
  where status = 'published' order by version_number desc limit 1;
  draft_id := public.cms_create_draft(source, draft_name, md5(source::text || draft_name)::uuid);
  draft := public.cms_read_draft(draft_id);

  select item into strict scenario from jsonb_array_elements(draft->'scenarios') item
  where item->>'title' = 'Childcare falls through';
  if (draft->'workspace'->>'revision')::integer <> 0 then
    if scenario->>'description' = prompt and exists (
      select 1 from jsonb_array_elements(draft->'choices') c
      join jsonb_array_elements(draft->'popup_events') e on e->>'cause_choice_id' = c->>'choice_id'
      where c->>'scenario_id' = scenario->>'scenario_id' and c->>'choice_text' = callout
        and e @> '{"delay_in_days":1,"visible":false,"missed_work_days":2,"weekly_pay_effect":"unchanged","balance_change":0}'
    ) then
      raise notice 'D025 draft already staged: %', draft_id;
      return;
    end if;
    raise exception 'The D025 test draft already has edits. Review it in the CMS.';
  end if;

  -- Keep the two priced options' IDs, amounts, order, and other saved fields.
  select jsonb_agg(c || jsonb_build_object('response_text', case c->>'choice_text'
    when 'Arrange three hours of after-school care on each of the two days'
      then 'You covered both afternoons in full for $129.96. Your work schedule stayed intact without asking for any favors from your manager, at a heavy cost to your balance.'
    when 'Arrange 90 minutes of care each day and agree on earlier shifts with your employer'
      then 'You cut the care bill to $64.98 and worked adjusted hours to make pickup on time. You saved $64.98, though you are nervous about future schedule flexibility at work after using this favor.'
    else c->>'response_text' end) order by position)
  into choice_payload
  from jsonb_array_elements(draft->'choices') with ordinality as choices(c, position)
  where c->>'scenario_id' = scenario->>'scenario_id';
  if jsonb_array_length(choice_payload) is distinct from 2
     or not (choice_payload @> '[{"choice_text":"Arrange three hours of after-school care on each of the two days"}]'
         and choice_payload @> '[{"choice_text":"Arrange 90 minutes of care each day and agree on earlier shifts with your employer"}]') then
    raise exception 'D025 paid-care choices differ from the expected source. Review before editing.';
  end if;
  choice_payload := choice_payload || jsonb_build_array(jsonb_build_object(
    'choice_text', callout, 'balance_change', 0, 'upfront_cost', 0, 'requires_cac', false,
    'response_text', 'You avoided paying a last-minute sitter today, but missing two shifts lowers your upcoming paycheck and puts your standing at work at risk.'
  ));

  -- Retain the current source and provenance and any existing CAC fact.
  select jsonb_agg(jsonb_build_object(
    'original_role', f->>'fact_role', 'fact_role', f->>'fact_role',
    'display_text', case f->>'fact_role' when 'general' then general_fact else f->>'display_text' end,
    'source_url', f->>'source_url', 'reporting_period', f->'reporting_period',
    'copy_kind', f->>'copy_kind', 'verified', f->'verified'
  )) into fact_payload from jsonb_array_elements(draft->'facts') f
  where f->>'scenario_id' = scenario->>'scenario_id';
  if not coalesce(fact_payload @> '[{"fact_role":"general"}]', false) then
    raise exception 'D025 general fact provenance is unavailable in this edition';
  end if;

  result := public.cms_save_scenario_content(
    draft_id, 0, gen_random_uuid(), (scenario->>'scenario_id')::uuid, scenario->>'title',
    prompt, (scenario->>'category_id')::uuid, (scenario->>'persona_intent')::uuid,
    scenario->>'schedule_type', (scenario->>'default_day')::integer, choice_payload, fact_payload
  );
  draft := public.cms_read_draft(draft_id);
  select (c->>'choice_id')::uuid into strict saved_choice from jsonb_array_elements(draft->'choices') c
  where c->>'scenario_id' = scenario->>'scenario_id' and c->>'choice_text' = callout;
  result := public.cms_write_popup_event(
    draft_id, (result->>'revision')::integer, gen_random_uuid(), null,
    jsonb_build_object('cause_choice_id', saved_choice, 'delay_in_days', 1,
      'visible', false, 'missed_work_days', 2, 'weekly_pay_effect', 'unchanged',
      'weekly_pay_change', 0, 'balance_change', 0)
  );
  raise notice 'Saved unpublished D025 draft % at revision %', draft_id, result->>'revision';
end
$d025$;
