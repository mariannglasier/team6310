-- Explore Data apparel price statistics from the BLS Consumer Price Index.
--
-- Series (verified against the live BLS Public Data API on December 7, 2026):
--   CUUR0000SAA  CPI-U apparel, U.S. city average, not seasonally adjusted
--                (latest October 2026: 138.437)
--   CUURS35ASAA  CPI-U apparel, Atlanta-Sandy Springs-Roswell, GA, not
--                seasonally adjusted (2026 values returned for March, May,
--                July and September only, so the series is bimonthly)
--
-- The earlier catalog ID for the Atlanta apparel series, CUURA319SAA, does not
-- exist in BLS. It was never stored in the database, so nothing changes for it.
--
-- These define statistics and the BLS source only. They seed NO value: the
-- monthly refresh fetches each one and publishes it automatically
-- (20261118120000_explorer_automatic_publication.sql).
--
-- Depends on 20261117150000_explorer_statistics.sql.

insert into public.explorer_sources
  (source_id, name, title, url, access_method, update_cadence)
values
  ('bls', 'U.S. Bureau of Labor Statistics', 'Consumer Price Index (CPI-U)',
   'https://www.bls.gov/cpi/', 'api', 'Monthly')
on conflict (source_id) do nothing;

insert into public.explorer_statistics (
  statistic_key, category_key, source_id, title, description, context_note,
  unit, geography, visualization_type, visualization_config, source_reference,
  is_derived, derivation_note, display_order
)
values
  (
    'us_apparel_price_change',
    'clothing',
    'bls',
    'Clothing and shoe prices, year over year',
    'How much more (or less) clothing and shoes cost across the United States than they did a year earlier, measured by the Consumer Price Index for apparel.',
    'This tracks the price level of a basket of clothing and footwear. It is not the price of any one garment, and it does not show what a household spends on clothing. The index is not seasonally adjusted, so the figure compares the same month a year apart.',
    'percent_change',
    'United States (city average)',
    'figure',
    '{"signed": true, "decimals": 1}'::jsonb,
    '{"provider": "bls", "series_id": "CUUR0000SAA", "transform": "yoy_percent_change", "base_period": "1982-1984=100"}'::jsonb,
    true,
    'Percent change = (index in the latest month with data / index in the same month one year earlier - 1) x 100, using BLS series CUUR0000SAA (CPI-U apparel, U.S. city average, not seasonally adjusted). Missing months are never filled in.',
    1
  ),
  (
    'atl_apparel_price_change',
    'clothing',
    'bls',
    'Clothing and shoe prices, year over year',
    'How much more (or less) clothing and shoes cost in the Atlanta area than they did a year earlier, measured by the Consumer Price Index for apparel.',
    'This tracks the price level of a basket of clothing and footwear across the metro area. It is not the price of any one garment, and it does not show what a household spends on clothing. The series is collected only in some months, so the figure is for the latest month that has both a current and a prior-year value.',
    'percent_change',
    'Atlanta-Sandy Springs-Roswell, GA (metro area)',
    'figure',
    '{"signed": true, "decimals": 1}'::jsonb,
    '{"provider": "bls", "series_id": "CUURS35ASAA", "transform": "yoy_percent_change", "base_period": "1982-1984=100"}'::jsonb,
    true,
    'Percent change = (index in the latest month with data / index in the same month one year earlier - 1) x 100, using BLS series CUURS35ASAA (CPI-U apparel, Atlanta-Sandy Springs-Roswell, not seasonally adjusted). Missing months are never filled in.',
    2
  )
on conflict (statistic_key) do nothing;
