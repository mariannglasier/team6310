# Numerical game-data refresh operations

This guide describes recurring numerical refresh work in the repository. It is not the database installation procedure. The authoritative four-stage manual CMS/database installation instructions are [docs/sql/cms-installation/README.md](sql/cms-installation/README.md); follow those materials for installation. Do not infer that hosted installation or deployment is complete from repository files or historical run notes.

For system boundaries see [architecture](architecture.md), [database model](data-model.md), and [external integrations](api.md). This scenario game-data pipeline is separate from the Explore Data statistics pipeline documented in [the Explorer guide](data-explorer.md).

## Responsibility boundaries

A successful numerical refresh crosses several components:

1. **Definitions and inputs:** `supabase/functions/_shared/game-data-catalog.json` is an active input. It supplies authored card/fact definitions, numerical binding targets, baseline amounts and periods, household/rent parameters, refresh policy, and provider configuration. It is not merely a retired legacy publisher.
2. **Provider retrieval and derivation:** `refresh-game-data/index.ts` orchestrates the run. `game-data.mjs` and provider modules request and validate BLS, RentCast, EIA, and Census inputs and calculate candidates such as CPI-adjusted values, listing-weighted rents, electricity cost per customer, facts, and job wages. Some transforms and defaults are executable code or SQL, not CMS settings.
3. **CMS/database associations:** edition-scoped numerical associations and content records constrain which targets and source relationships can be updated. They do not define every formula or endpoint. The CMS does not currently manage all catalog inputs, provider adapters, formulas, or gameplay rules.
4. **Observation and run records:** refresh-run records capture period/status/results; provider-specific records/cache (including monthly RentCast ZIP cache) preserve request results and control retries. These are operational evidence, not a published game edition.
5. **Database validation and publication:** the Edge Function submits a candidate snapshot to protected database RPCs, including `publish_scenario_source_edition`. Database functions validate the candidate/associations, create an immutable edition snapshot, and publish values for new playthroughs. Existing runs retain their original `version_id`.

The build tooling also consumes the catalog: `tools/build-library-edition.mjs` compiles the authored library and writes SQL/catalog artifacts; `tools/build-scenario-inventory.mjs` reads the compiled catalog for an inventory. Review generated-file targets before running these tools. See [API integrations](api.md#scenario-numerical-refresh) for more catalog detail.

## Prerequisites

Before running a refresh, confirm the staged database installation has been completed in the intended environment, the required migrations/RPCs and Edge Function version are present, numerical associations and source definitions are valid, provider access is configured, and the authorized operator has the maintenance token. These are prerequisites to verify with the project maintainer; this document does not confirm hosted state or grant authorization to write there.

The refresh function uses server-side Supabase credentials and provider secrets. Variable names are listed in `supabase/functions/.env.example`; set real values only in Supabase Edge Function Secrets or approved ignored local configuration. Never put privileged or provider keys in frontend variables, committed files, or logs. The browser publishable key is not a refresh credential.

Provider set includes BLS, RentCast, EIA, and Census. BLS API access may be used without a registered key for small requests, but `BLS_API_KEY` raises limits. RentCast uses configured ZIPs and a database-backed monthly attempt/cache policy. Census keys must be activated. `GAME_DATA_REFRESH_TOKEN` authorizes manual requests when configured; scheduled calls use the database-held Vault token and a verification RPC. Never print or copy token values into documentation.

## Recurring refresh flow

The scheduled path is defined by `20261117011151_schedule_game_data_refresh.sql`: Supabase Cron initiates a request to `refresh-game-data`; the Edge Function authenticates the maintenance request, claims a period/policy run, reads the latest published snapshot and applicable database records, obtains provider inputs, and invokes the shared calculations. It stores refresh status/result, returns a dry-run candidate when requested, or submits a ready candidate to the publication RPC. Cron schedules in migration files are not proof the job is installed or running in the hosted project.

For a permitted manual diagnostic, the function accepts POST requests with a refresh token and a JSON body. `{"dryRun":true}` fetches/derives and validates without publishing; `{"dryRun":false}` requests publication when the result is ready. Do not call hosted endpoints or perform publication unless separately authorized. Errors return bounded messages; detailed run results and logs are private. A completed published run for the same period/policy is idempotently returned rather than published again.

### Provider failures and carry-forward

The refresh can publish a complete candidate when one source fails if a previously published usable value exists for the affected binding. The candidate retains that prior value and its last successful verification metadata and marks it carried forward. Rent allocation is retained as a complete prior allocation if a required ZIP result is unavailable; unavailable job wages retain prior wage/year/sync metadata. Successful components can update in the same edition. If neither a valid new value nor a valid prior value exists for a required target, candidate validation blocks publication. Check the specific adapter and `20261117061147_monthly_carry_forward.sql` before relying on any individual fallback rule.

Some operational details are source-specific: RentCast limits attempts per configured ZIP per UTC month and caches responses; CPI-derived prices use configured baselines; wages update source metadata while preserving job requirements/approval fields. These rules live across catalog configuration, adapter code, and SQL rather than a single CMS screen.

## Verification and records

Use the authorized local/test workflow and the manual installation materials for database checks. Relevant repository tests include `supabase/tests/scenario-source-refresh.sql`, `supabase/tests/monthly-carry-forward.sql`, and provider/compiler tests under `supabase/functions/_shared/` and `integrations/`. A successful frontend test or local SQL test does not establish hosted behavior. Historical verification prose in this file’s prior version has been removed from the operating instructions; retain dated deployment records elsewhere as evidence with their original date and scope.

The database exposes edition-scoped price update metadata through a read-only RPC used by the application’s Last updated view. Refresh status and RentCast cache records are private operational data. Do not expose service-role results or source internals through public APIs.

## Do not confuse the pipelines

- **CMS content publication** manages edition-scoped authored content and staff-facing content views.
- **Scenario numerical refresh** uses the JSON catalog, providers, numerical associations, source/run records, and database edition publication described above.
- **Explore Data refresh** has separate statistic definitions and observations, its own Edge Function/adapters, and public read RPCs. Its automatic observation publication policy is documented in [the statistics catalog](explorer-statistics-catalog.md).

Each workflow has different inputs, database records, access rules, and publication behavior. Follow the matching operational instructions and verify target environment state before maintenance.
