# Numerical game-data refresh operations

This guide describes recurring numerical refresh work in the repository. It is not the database installation procedure. The authoritative four-stage manual CMS/database installation instructions are [docs/sql/cms-installation/README.md](sql/cms-installation/README.md); follow those materials for installation. Do not infer that hosted installation or deployment is complete from repository files or historical run notes.

For system boundaries see [architecture](architecture.md), [database model](data-model.md), and [external integrations](api.md). This scenario game-data pipeline is separate from the Explore Data statistics pipeline documented in [the Explorer guide](data-explorer.md).

## Responsibility boundaries

A successful numerical refresh crosses several components:

1. **Definitions and inputs:** `supabase/functions/_shared/game-data-catalog.json` remains an active provider/calculation input. It supplies calculation bindings, source/baseline information, provider policy, rent profiles/ZIPs, and card or fact keys used by retrieval and derivation code. It is not the CMS authority for authored content, and its definitions do not by themselves authorize a database write. Confirmed CMS numerical associations constrain destinations; database functions validate and publish accepted values. Some formulas and defaults remain in code or SQL.
2. **Provider retrieval and derivation:** `refresh-game-data/index.ts` orchestrates the run. `game-data.mjs` and provider modules request and validate BLS, RentCast, EIA, and Census inputs and calculate candidates such as CPI-adjusted values, listing-weighted rents, electricity cost per customer, facts, and job wages. Some transforms and defaults are executable code or SQL, not CMS settings.
3. **CMS/database associations:** edition-scoped numerical associations and content records constrain which targets and source relationships can be updated. They do not define every formula or endpoint. The CMS does not currently manage all catalog inputs, provider adapters, formulas, or gameplay rules.
4. **Observation and run records:** refresh-run records capture period/status/results; provider-specific records/cache (including monthly RentCast ZIP cache) preserve request results and control retries. These are operational evidence, not a published game edition.
5. **Database validation and publication:** the Edge Function submits a candidate snapshot to protected database RPCs, including `publish_scenario_source_edition`. Database functions validate the candidate/associations, create an immutable edition snapshot, and publish values for new playthroughs. If accepted observations produce no changed field, the operation is recorded without allocating another edition. A ready operation is bound to its source version and association revision; the worker retains the exact request for lost-reply recovery, while the database returns the original result for an identical retry and rejects stale or changed plans. Existing runs retain their original `version_id`.

Documentation artifact generation is separate from this refresh workflow. `tools/scenario-library.mjs` compiles the authored Markdown inputs `docs/scenario-draft-library.md` and `docs/scenario-data-sourcing.md` into `docs/data/scenario-library-draft.json`. `tools/build-scenario-inventory.mjs` reads that JSON along with other repository artifacts and generates `docs/scenario-price-and-fact-inventory.md` and `.html`. These are documentation/review outputs; generating them does not contact the database or publish gameplay content. The generated JSON is consumed by the inventory builder and the `integrations/game_data/game-data.test.mjs` and `census-facts.test.mjs` suites. `tools/build-library-edition.mjs` still contains a reference to the JSON but is a retired stub that deliberately throws before doing work; it is not a usable consumer or operational command. The runtime numerical refresh instead uses the checked-in provider catalog, associations, Edge Function, and database publication RPC described above. See [API integrations](api.md#scenario-numerical-maintenance) for more catalog detail.

## Prerequisites

Before running a refresh, confirm the staged database installation has been completed in the intended environment, the required migrations/RPCs and Edge Function version are present, numerical associations and source definitions are valid, provider access is configured, and the authorized operator has the maintenance token. These are prerequisites to verify with the project maintainer; this document does not confirm hosted state or grant authorization to write there.

The refresh function uses server-side Supabase credentials and provider secrets. Variable names are listed in `supabase/functions/.env.example`; set real values only in Supabase Edge Function Secrets or approved ignored local configuration. Never put privileged or provider keys in frontend variables, committed files, or logs. The browser publishable key is not a refresh credential.

Provider set includes BLS, RentCast, EIA, and Census. BLS API access may be used without a registered key for small requests, but `BLS_API_KEY` raises limits. RentCast uses configured ZIPs and a database-backed monthly attempt/cache policy. Census keys must be activated. `GAME_DATA_REFRESH_TOKEN` authorizes manual requests when configured; scheduled calls use the database-held Vault token and a verification RPC. Never print or copy token values into documentation.

## Recurring refresh flow

The scheduled path is defined by `20261117011151_schedule_game_data_refresh.sql`: Supabase Cron initiates a request to `refresh-game-data`; the Edge Function authenticates the maintenance request, claims a period/policy run, reads the latest published snapshot and applicable database records, obtains provider inputs, and invokes the shared calculations. It stores refresh status/result, returns a dry-run candidate when requested, or submits a ready candidate to the publication RPC. Cron schedules in migration files are not proof the job is installed or running in the hosted project.

For a permitted manual diagnostic, the function accepts POST requests with a refresh token and a JSON body. `{"dryRun":true}` fetches/derives and validates without publishing; `{"dryRun":false}` requests publication when the result is ready. Do not call hosted endpoints or perform publication unless separately authorized. Errors return bounded messages; detailed run results and logs are private. A completed published run for the same period/policy is idempotently returned rather than published again.

### Provider failures and carry-forward

Provider failure does not automatically block every refresh. The adapter may retain a prior usable value as `carried_forward`; a RentCast allocation is retained as a whole when a required ZIP result is unavailable, and unavailable wages retain the prior wage and authored job metadata. A carried-forward value is not a new provider observation for that association. Other currently valid, independently associated fields may still produce changes. If there is neither a valid current value nor a usable retained value for a required calculation, the candidate is blocked. Exact fallback behavior is provider-specific; check the adapter and `20261117061147_monthly_carry_forward.sql` before relying on a particular case.

Freshness rules are provider-specific. Wage calculations reject a year below the authored wage year or the accepted observation-year floor tracked through edition ancestry, including accepted no-op observations. The accepted floor is stored in source history rather than by changing `jobs.wage_year`. CPI and EIA currently do not compare a candidate period with the latest period previously accepted for that source. See [Accepted reporting periods and revisions](#accepted-reporting-periods-and-revisions) for the precise limitation and its implications.

### Accepted reporting periods and revisions

Structural period validation checks whether a provider result has an expected
shape and usable values; it does not establish that the result is at least as
recent as previously accepted evidence.

- **Wages:** both the worker and database publication path enforce a historical
  year floor. The worker also rejects years below the authored `wage_year` and
  future years. The database floor follows accepted source history through edition
  ancestry, including accepted no-op observations.
- **CPI:** the adapter filters valid calendar-month rows, sorts them newest first,
  and calculates against the configured fixed baseline. It does not compare the
  selected month with the latest period previously accepted for the same source.
  The fixed baseline prevents compounding; it is not a freshness check.
- **EIA:** the adapter requests one Georgia residential result ordered by period
  descending and checks population, units, positive inputs, and a `YYYY-MM` period
  shape. Neither the adapter nor database publication enforces an accepted-period
  floor for that source. A structurally valid older month could therefore be
  accepted if returned as the provider's selected result.

An older CPI/EIA observation can change an explicitly associated field in a new
published edition. Existing runs remain pinned to their historical edition. The
current code does not impose a general maximum observation age for these sources.

Before adding a safeguard, maintainers must decide how to treat provider revisions
to an already accepted period, genuinely older periods, delayed releases, and any
manual correction or override path. A simple monotonic-period rejection may block
legitimate revisions; accepting revisions without explicit rules can also replace
newer effective data with older-period values. Do not infer an acceptance policy
from structural validation, retrieval ordering, monthly scheduling, or the wage
rule. The detailed repository evidence and limitations are in the [catalog-driven
game-data dependency investigation](investigations/catalog-driven-game-data-dependencies.md).

Some operational details are source-specific: RentCast limits attempts per configured ZIP per UTC month and caches responses; CPI-derived prices use configured baselines; wage publication changes the associated hourly wage while PostgreSQL derives weekly gross from authored hours. The updater does not replace job requirements or approval fields. These rules live across catalog configuration, adapter code, associations, and SQL rather than a single CMS screen. For the complete destination-field allowlist, copied-edition preservation checks, and operational evidence writes, see the [API write-authority reference](api.md#numerical-projection-and-copy-boundary).

## Publication and preservation safeguards

CMS staff publication changes authored content through its staff-authorized draft workflow. Numerical refresh instead records provider/source observations and can publish only association-authorized monetary changes through the service-only maintenance contract. The paths share protected database copy and validation internals, but observations are not editions and a provider result is not published until the database accepts it. The current worker sends `cms-numerical-v1`; the publisher rejects the retired catalog publication payload. The [implementation checkpoint](architecture/numerical-refresh-implementation-progress.md) records the local worker/database verification and its limits.

Every published content edition remains immutable. A new numerical edition copies the source graph and applies only validated associated changes; the source graph must remain unchanged. Existing playthroughs and group sessions keep their pinned content version, and existing responses, incurred bill records, and obligations are not rewritten by a new edition. These preservation claims have repository implementation and local test evidence; they do not establish a completed hosted installation.

D019 is a historical duplicate-rent identity with a retirement safeguard in the staged installation artifact's publication preflight. The checked-in JSON catalog still contains a D019 definition, so this guard must not be mistaken for removal of every catalog dependency. The installer package remains gated, and repository files do not establish that this safeguard is active in the hosted database. Preserve historical editions and any existing references; do not delete or reactivate D019 based only on the catalog entry or this note. See [CMS publication design](cms-publication-design.md) and the [installation guide](sql/cms-installation/README.md).

The [November 25 minimum-change document](architecture/automatic-refresh-minimum-change-decision.md) was a recommendation, not a formal approval to install. The [November 26 implementation checkpoint](architecture/numerical-refresh-implementation-progress.md) records a later repository implementation directionally consistent with that recommendation and local verification only. Neither document authorizes installation, worker deployment, or schedule changes.

## Verification and records

Use the authorized local/test workflow and the manual installation materials for database checks. Relevant repository tests include `supabase/tests/scenario-source-refresh.sql`, `supabase/tests/monthly-carry-forward.sql`, and provider/compiler tests under `supabase/functions/_shared/` and `integrations/`. A successful frontend test or local SQL test does not establish hosted behavior. Historical verification prose in this file’s prior version has been removed from the operating instructions; retain dated deployment records elsewhere as evidence with their original date and scope.

The database exposes edition-scoped price update metadata through a read-only RPC used by the application’s Last updated view. Refresh status and RentCast cache records are private operational data. Do not expose service-role results or source internals through public APIs.

## Do not confuse the pipelines

- **CMS content publication** manages edition-scoped authored content and staff-facing content views.
- **Scenario numerical refresh** uses the JSON catalog, providers, numerical associations, source/run records, and database edition publication described above.
- **Explore Data refresh** has separate statistic definitions and observations, its own Edge Function/adapters, and public read RPCs. Its automatic observation publication policy is documented in [the statistics catalog](explorer-statistics-catalog.md).

Each workflow has different inputs, database records, access rules, and publication behavior. Follow the matching operational instructions and verify target environment state before maintenance.
