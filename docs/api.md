# External data integrations

This document describes repository code for external data retrieval and processing. Fetching a provider value is separate from recording an observation and publishing a database edition. It does not confirm that functions, secrets, or schedules are deployed in hosted Supabase.

## Scenario numerical refresh

`supabase/functions/refresh-game-data/index.ts` is the server-side orchestrator for game-data refresh. It authenticates maintenance requests, reads the latest published snapshot and CMS/database records, loads provider secrets from the Edge Function environment, invokes shared refresh logic, records refresh status, and calls protected database RPCs for validation and publication.

### The JSON simulation catalog is still an active dependency

`supabase/functions/_shared/game-data-catalog.json` is imported directly by `refresh-game-data`. The refresh uses its cards/fact templates, source bindings and baselines, household/rent parameters, starting-value policy, source hash, and refresh policy. Census facts are applied using authored catalog templates. `tools/build-library-edition.mjs` builds edition SQL from the authored scenario library and writes a compiled catalog; `tools/build-scenario-inventory.mjs` reads the compiled catalog to produce an inventory. These tools therefore also depend on the catalog or its generated contents. The build script's write targets mean review its generated artifacts before running it.

The catalog supplies calculation definitions and provider inputs; it is neither merely an obsolete publisher nor the final publication authority. Provider adapters in `game-data.mjs` and related modules fetch and validate external responses, then apply defined derivations. Examples include CPI-based price changes, weighted RentCast rents, EIA electricity cost per customer, and wage refresh. The calculation code and catalog configuration are separate responsibilities: the catalog names/configures inputs and targets, while executable adapter logic performs fetching, parsing, and calculations.

### Associations, observations, and publication

CMS/database numerical associations constrain which scenario fields and source relationships may be updated. They do not make the CMS the owner of formulas or provider definitions. Provider retrieval creates candidate values; refresh records retain run status and source results, with provider observations/cache records where applicable. The Edge Function submits a candidate snapshot to `publish_scenario_source_edition`. Protected database logic validates the candidate and its bindings/edition data, records the resulting edition, and publishes it for new games. Existing playthroughs remain pinned to their original edition.

In short:

1. **Calculation definitions and provider inputs:** catalog plus versioned adapter code.
2. **CMS/database numerical associations:** approved target/source links constraining eligible updates.
3. **Numerical observations:** fetched source values and provenance/cache or refresh records.
4. **Published numerical editions:** database-validated immutable content versions and snapshots.

Not all behavior is CMS-managed. Provider calculations and endpoint rules live in Edge Function modules; scenario/gameplay rules and several fixed defaults live in SQL migrations, application code, or catalog configuration. Do not claim CMS editing currently manages all formulas, provider inputs, or game rules.

## Explore Data refresh

`refresh-explorer-statistics/index.ts` delegates to shared refresh modules for FRED, EIA, Census, and Fulton County Socrata data. The adapters load active statistic definitions and `source_reference`, fetch and validate provider responses, and derive configured values. The shared runner records results through `record_explorer_observation`; database functions govern observation status and publication. Missing provider credentials or provider-specific failures are reported for that provider/statistic and do not necessarily stop unrelated providers. The exact automatic-publication behavior is defined by the corresponding database migrations.

## Providers and processing

- **BLS:** CPI observations for scenario prices/facts and wage observations for configured jobs. CPI ratios and wage series interpretation are implemented in shared refresh logic.
- **RentCast:** rental market observations by configured ZIP and bedroom count; the refresh uses listing-weighted bedroom averages and configured household shares. A database-backed monthly request/cache control is present.
- **EIA:** Georgia residential electricity revenue and customer observations, converted to a per-customer amount after population/unit validation.
- **Census:** ACS values used for scenario facts and Explore Data; geography, variable, release, and suppression validation are implemented in Census modules.
- **FRED:** configured Explore Data series, including level and year-over-year transforms.
- **Fulton County open data:** Socrata monthly eviction filing observations, validated against the configured dataset/fields.

Provider support and configured statistics can change. The catalog and adapter modules are the implementation sources; [game-data setup](supabase-game-data-setup.md) and [Explore Data catalog](explorer-statistics-catalog.md) provide operational and statistic-specific detail.

## Scheduling, errors, and secrets

Supabase Cron migrations define scheduled refresh requests. Cron initiates work; Edge Functions perform server-side retrieval/orchestration; database RPCs validate and record/publish. A checked-in schedule migration is not evidence that a hosted Cron job is installed or active.

Refresh code validates provider response shape, units, geography, periods, and required values. Invalid or unavailable source data can block a candidate publication or retain prior usable values according to the refresh path. Errors are returned with bounded diagnostics and private run status; secrets are not returned. See the specific adapter and SQL function for behavior before changing error handling.

Provider credential names and setup locations are documented in `supabase/functions/.env.example` and [the setup guide](supabase-game-data-setup.md). Values belong in Supabase Edge Function Secrets or other approved server-side configuration. Never place actual values in docs, logs, Git, or browser `VITE_*` variables. The frontend uses only the Supabase publishable key.

## Separate BLS wage importer

The repository also has `integrations/bls_oews/` and a manual GitHub Actions workflow for draft wage synchronization. This is distinct from the scheduled game-data Edge Function. Consult its implementation and workflow before running it; it can write database drafts and is not a read-only diagnostic.
