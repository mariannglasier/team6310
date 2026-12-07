begin;

-- Expand display only. Votes and winners still use eligible_group_jobs.
do $migration$
declare
  target constant regprocedure := 'group_private.read_session_state_month(uuid)'::regprocedure;
  definition text := pg_get_functiondef(target);
  catalog constant text := 'from group_private.eligible_group_jobs(s) j';
  income constant text := '''weeklyGrossIncome'', j.weekly_gross_income,';
  tally constant text := 'case when s.round_state in (''results'', ''completed'') then';
begin
  if strpos(definition, catalog) = 0 or strpos(definition, income) = 0
     or strpos(definition, tally) = 0 then
    raise exception 'Group job catalog integration point not found';
  end if;

  definition := replace(definition, catalog, $catalog$
      from public.jobs j
      left join group_private.eligible_group_jobs(s) eligible on eligible.job_id = j.job_id
      where j.version_id = s.version_id and j.is_active and j.is_approved$catalog$);
  definition := replace(definition, income, income || $fields$
        'eligible', eligible.job_id is not null,
        'needsEnglishSkills', j.needs_english_skills,
        'needsComputerSkills', j.needs_computer_skills,$fields$);
  definition := replace(definition, tally,
    'case when eligible.job_id is not null and s.round_state in (''results'', ''completed'') then');
  execute definition;

  update cms_private.publication_runtime_contract
  set definition_hash = md5(pg_get_functiondef(target))
  where to_regprocedure(signature) = target;
end
$migration$;

commit;
