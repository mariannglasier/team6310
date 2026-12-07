-- Explore Data: U.S. unemployment rate from FRED UNRATE.
--
-- Series verified against the live FRED API on December 7, 2026:
--   UNRATE  Civilian Unemployment Rate, monthly, seasonally adjusted
--
-- Defines the statistic only. Seeds NO value: the monthly refresh fetches
-- and publishes it automatically
-- (20261118120000_explorer_automatic_publication.sql).
--
-- Depends on 20261117150000_explorer_statistics.sql.

insert into public.explorer_statistics (
  statistic_key, category_key, source_id, title, description, context_note,
  unit, geography, visualization_type, visualization_config, source_reference,
  is_derived, derivation_note, display_order
)
values
(
  'us_unemployment_rate',
  'employment',
  'fred',
  'Unemployment rate, United States',
  'The share of people in the U.S. labor force who are out of work and looking for a job.',
  'This counts people actively looking for work, not everyone without a job. It is adjusted for the season, so month-to-month changes are not driven by the time of year alone. It is published about a month after the period it covers.',
  'percent',
  'United States',
  'meter',
  '{"decimals": 1}'::jsonb,
  '{"provider": "fred", "series_id": "UNRATE", "transform": "level"}'::jsonb,
  false,
  null,
  2
)
on conflict (statistic_key) do nothing;
