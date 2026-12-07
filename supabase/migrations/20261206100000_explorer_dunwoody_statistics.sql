-- Explore Data statistic definitions for Dunwoody, GA.
--
-- CAC serves Sandy Springs and Dunwoody, so every Sandy Springs ACS 5-year
-- statistic gets a Dunwoody twin read from the same Census table and variables
-- for Dunwoody city (place 24768, state 13). Verified against the live Census
-- API on December 6, 2026: the 2020-2024 ACS 5-year returns every variable for
-- "Dunwoody city, Georgia" (for example poverty 6.1% +/-1.9).
--
-- Each row is built from its Sandy Springs counterpart, changing only the key,
-- place, expected name, geography and the city named in the text. These define
-- statistics only. They seed NO value: the monthly refresh fetches each one and
-- publishes it automatically (20261118120000_explorer_automatic_publication.sql).
--
-- Depends on 20261117180000_explorer_census_statistics.sql,
-- 20261117200000_explorer_additional_statistics.sql and
-- 20261118130000_explorer_education_local_and_us_statistics.sql.

do $$
declare
  missing text[];
begin
  select array_agg(k) into missing
  from unnest(array[
    'sandy_springs_poverty_rate', 'sandy_springs_child_poverty_rate',
    'sandy_springs_renter_cost_burden', 'sandy_springs_snap_households',
    'sandy_springs_high_school_graduates', 'sandy_springs_language_other_than_english',
    'sandy_springs_limited_english', 'sandy_springs_no_computer'
  ]) k
  where not exists (
    select 1 from public.explorer_statistics s
    where s.statistic_key = k
      and s.source_id = 'census_acs'
      and s.source_reference #>> '{geography,for}' = 'place:68516'
      and s.source_reference ->> 'expected_name' = 'Sandy Springs city, Georgia'
  );
  if missing is not null then
    raise exception 'Sandy Springs statistics to copy are missing or changed: %', missing;
  end if;
end $$;

insert into public.explorer_statistics (
  statistic_key, category_key, source_id, title, description, context_note,
  unit, geography, visualization_type, visualization_config, source_reference,
  is_derived, derivation_note, display_order
)
select
  replace(s.statistic_key, 'sandy_springs_', 'dunwoody_'),
  s.category_key,
  s.source_id,
  case
    when s.title like '%Sandy Springs%' then replace(s.title, 'Sandy Springs', 'Dunwoody')
    else s.title || ', Dunwoody'
  end,
  replace(s.description, 'Sandy Springs', 'Dunwoody'),
  replace(s.context_note, 'Sandy Springs', 'Dunwoody'),
  s.unit,
  'Dunwoody, GA (city)',
  s.visualization_type,
  s.visualization_config,
  jsonb_set(
    jsonb_set(s.source_reference, '{geography,for}', '"place:24768"'),
    '{expected_name}', '"Dunwoody city, Georgia"'
  ),
  s.is_derived,
  replace(s.derivation_note, 'Sandy Springs', 'Dunwoody'),
  s.display_order
from public.explorer_statistics s
where s.statistic_key in (
  'sandy_springs_poverty_rate', 'sandy_springs_child_poverty_rate',
  'sandy_springs_renter_cost_burden', 'sandy_springs_snap_households',
  'sandy_springs_high_school_graduates', 'sandy_springs_language_other_than_english',
  'sandy_springs_limited_english', 'sandy_springs_no_computer'
)
on conflict (statistic_key) do nothing;
