# Explore Data statistics catalog

Technical reference for the database-backed community statistics used by Explore Data. Definitions are seeded by migrations, not created through the staff dashboard. Values are retrieved by server-side adapters and recorded as observations. The public page reads only published observations through two RPCs. See [Data Explorer](data-explorer.md) for frontend behavior and [architecture](architecture.md) for system boundaries.

## Current publication behavior

The Explorer has separate definition, source, and observation tables from gameplay content. `record_explorer_observation` is service-role-only. As changed by `20261118120000_explorer_automatic_publication.sql`, a valid first observation publishes automatically. A repeat for the same statistic, period, and revision is idempotent. Newer-period values and revisions at the same period publish automatically; older-period values are retained as staged and do not replace the current page value. Automatic values have no staff publisher. Staff-only publication/restore functions remain available for maintenance, but routine refresh does not require an approval step. Provider errors or invalid inputs do not overwrite the last published observation.

Definitions are not universally self-configuring: provider adapters must support the provider and its source-reference shape; frontend schemas/scenes must support the unit, visualization, and any custom use. A definition migration alone cannot create a new adapter or bespoke visualization.

## Units and presentation types

Units supported by the frontend parser: `percent`, `percent_change`, `usd`, `cents_per_kwh`, `index`, and `count`. Metadata presentation types include `meter`, `pictogram`, `trend`, `comparison`, and `figure`. The actual page scene may use a specialized rendering; some declared types do not yet imply historical series support. Percent ranges use `value` and optional `value_high`; geography, period, source, and derivation metadata accompany published values.

## Statistics by topic

The entries below reflect statistic definition migrations and adapter code. Historical sample API values are dated examples, not current values. Current values change as providers publish new releases. “Defined” means present in repository definitions; it does not prove hosted installation or a currently available observation.

### Housing

| Key | Source / calculation | Measure and interpretation | Current implementation notes |
|---|---|---|---|
| `ga_residential_electricity_price` | EIA retail-sales API; `stateid=GA`, `sectorid=RES`, monthly `price` | Average Georgia residential retail price, cents/kWh; not a household bill | Adapter validates state, sector, period, and units. Current display is a latest-value figure; historical trend retrieval is not implemented. Requires EIA key. |
| `sandy_springs_renter_cost_burden` | Census ACS 5-year DP04 place 68516; sums `DP04_0141PE` and `DP04_0142PE`; combines MOEs by root-sum-square | Renting households spending at least 30% of income on rent, percent | Census adapter validates geography and estimate/MOE cells. Estimate is local to Sandy Springs. |
| `fulton_eviction_filings` | Fulton County Socrata dataset `cbu2-qs5w`; latest valid monthly row | Monthly eviction filings, count, Fulton County | Allowlisted host/dataset and field validation; missing/noninteger counts are skipped; malformed/ambiguous data fails. Displays latest figure, not a trend. County filing count is not completed evictions and is not Sandy Springs-only. |
| `us_renter_cost_burden` | Census ACS 1-year DP04, U.S.; sum of renter cost-burden categories | U.S. renting households spending at least 30% of income on rent, percent | Added by `20261118130000_explorer_education_local_and_us_statistics.sql`; relies on Census ACS 1-year support in the Census adapter. |
| `us_electricity_price_change` | FRED CPI series configured in the statistic source reference; year-over-year transform | Change in U.S. electricity price index, percent change | Added in the November 18 definition migration. Historical detail lives in that migration and source reference; this is an index change, not cents/kWh or a utility bill. |

### Food

| Key | Source / calculation | Measure and interpretation | Current implementation notes |
|---|---|---|---|
| `atl_food_beverage_cpi_change` | FRED `CUURA319SAF`; compare latest available month with same month one year earlier | Atlanta MSA food and beverage CPI change, percent | Series has missing months; adapter selects a comparable month pair, not necessarily the latest calendar month. Figure only. Requires FRED key. |
| `us_food_at_home_price_change` | FRED `CUUR0000SAF11`; year-over-year transform | U.S. food-at-home CPI change, percent | Missing values are skipped by the FRED adapter; latest valid comparable pair is used. Figure only. |
| `sandy_springs_snap_households` | Census ACS 5-year subject `S2201_C04_001E`, MOE `S2201_C04_001M`, Sandy Springs place 68516/state 13 | Households receiving SNAP, percent | Exact definition in `20261118130000`; ACS 5-year, not ACS 1-year. |
| `atl_unemployment_rate` | FRED `ATLA013URN` | Atlanta-Sandy Springs-Roswell MSA unemployment rate, percent | Monthly, not seasonally adjusted; FRED level transform. |

### Employment

| Key | Source / calculation | Measure and interpretation | Current implementation notes |
|---|---|---|---|
| `atl_msa_unemployment_rate` | FRED `ATLA013URN` | Atlanta-Sandy Springs-Roswell MSA unemployment rate, percent | Monthly, not seasonally adjusted. FRED level transform. |
| `sandy_springs_language_other_than_english` | Census ACS 5-year S1601 `S1601_C02_003E` with MOE `S1601_C02_003M`, place 68516/state 13 | Residents age 5+ speaking a language other than English at home, percent | Census estimate and MOE; do not interpret as limited English proficiency. |
| `sandy_springs_poverty_rate` | Census ACS 5-year S1701 `S1701_C03_001E`, place 68516/state 13 | Residents below poverty line, percent | Estimate and MOE are handled by Census adapter. |
| `us_unemployment_less_than_high_school`, `us_unemployment_high_school_graduates`, `us_unemployment_bachelors_degree` | FRED monthly seasonally adjusted series `LNS14027659`, `LNS14027660`, `LNS14027662` | U.S. unemployment rate by education, percent | Exact keys/series in `20261118130000`. “Some college” `LNS14027689` is not defined. |
| `us_weekly_earnings_less_than_high_school`, `us_weekly_earnings_high_school_graduates`, `us_weekly_earnings_bachelors_degree` | FRED quarterly series `LEU0252916700Q`, `LEU0252917300Q`, `LEU0252918500Q` | Median usual weekly earnings by education, USD/week | Exact keys/series in `20261118130000`. Describes the series' U.S. worker population, not an individual job offer. |
| `sandy_springs_high_school_graduates`, `sandy_springs_no_computer`, `sandy_springs_limited_english` | Census ACS 5-year subject: `S1501_C02_014E`, `S2801_C02_011E`, `S1601_C06_003E`, with corresponding MOEs; place 68516/state 13 | Education attainment, households without a computer, and limited English among non-English speakers, percent | Exact definitions in `20261118130000`. Denominators differ; none are job eligibility rules. |

### Clothing

No database-backed clothing statistic is currently defined in the Explorer migrations inspected. The clothing scene is illustrative. CAC outcome totals displayed elsewhere in the topic are local CSV content, not an Explorer observation. Future source/data status is unresolved.

### Youth

| Key | Source / calculation | Measure and interpretation | Current implementation notes |
|---|---|---|---|
| `fulton_child_poverty_rate`, `dekalb_child_poverty_rate` | Census SAIPE county estimates `SAEPOVRT0_17_PT` and 90% bounds `SAEPOVRT0_17_LB90` / `SAEPOVRT0_17_UB90` | Children under 18 below poverty line, percent, with interval | County geography only: Fulton and DeKalb, not Sandy Springs or Dunwoody. Adapter uses prior release only for recognized not-yet-published responses. |
| `sandy_springs_child_poverty_rate` | Census ACS 5-year S1701 `S1701_C03_002E` and MOE, place 68516/state 13 | Children below poverty line, percent | Estimate and MOE; replaces the earlier derived child-count estimate. |
| `us_child_poverty_rate` | Census ACS 1-year S1701, U.S. | U.S. children below poverty line, percent | Added November 18. Verify variable and annual release in the definition migration. |
| `us_poverty_rate` | Census ACS 1-year S1701 `S1701_C03_001E` with MOE `S1701_C03_001M`, U.S. | U.S. residents below poverty line, percent | Exact definition in `20261118130000`; annual ACS 1-year release. |

### Finances

| Key | Source / calculation | Measure and interpretation | Current implementation notes |
|---|---|---|---|
| `us_personal_saving_rate` | FRED `PSAVERT` | U.S. personal saving as share of disposable income, percent | Monthly, seasonally adjusted annual rate; use source definition, not household savings rate. |
| `us_consumer_loan_delinquency_rate` | FRED `DRCLACBS` | Share of U.S. consumer loans delinquent, percent | Quarterly, seasonally adjusted. Period is a quarter, not a monthly reading. |

The Explorer definitions do not include the previously proposed FINRA emergency-fund measure. File-based FINRA, Eviction Lab, and CAC clothing imports are not implemented in the inspected refresh adapters.

## Provider and derivation behavior

`supabase/functions/_shared/explorer-refresh.mjs` loads active statistic keys and `source_reference`, dispatching to FRED, EIA, Census, or Socrata adapters. Each adapter validates its provider response and returns a value, period, revision key, and retrieval method for database recording. FRED supports configured level and year-over-year transforms, including frequency-aware series. EIA validates requested facets and units. Census validates variable/geography/release and rejects suppressed or malformed estimates. Socrata is restricted to an allowlisted host and dataset. Provider-specific credentials are server-side; Fulton County open data requires no key.

FRED, EIA, and Census require their named API keys in Supabase Edge Function secrets. Missing credentials or failed source validation are errors for affected statistics; independent provider groups may still run. The adapter modules and migrations are authoritative for exact variable mappings and formula inputs. Historical “live on date X” values elsewhere are not a substitute for those definitions.

## Definitions, presentation, and dependencies

- Definitions and provider references: `supabase/migrations/20261117150000_explorer_statistics.sql` plus the topic-specific migrations through `20261118130000_explorer_education_local_and_us_statistics.sql`.
- Refresh orchestration and provider adapters: `supabase/functions/refresh-explorer-statistics/` and `supabase/functions/_shared/explorer-*.mjs`.
- Database read and record/publication RPCs: Explorer migrations; public reads are `get_explorer_categories` and `get_explorer_category_statistics`.
- Frontend parser and supported metadata: `frontend/src/services/explorerService.ts`.
- Bespoke topic wiring: `frontend/src/pages/public/data/dataExplorerContent.ts` and scene components.

Adding a statistic requires a definition/source configuration and compatible adapter transform. A new provider requires code. A new or changed visualization may require frontend work. Older candidate lists and deployment records in the prior version of this document were planning or dated evidence; they are not current instructions or independent proof of hosted state.
