# External data integrations

This guide describes repository implementation, not hosted deployment status. External retrieval, observation recording, CMS content publication, and numerical edition publication are distinct steps. For the system overview see [architecture](architecture.md); for current operating boundaries see [numerical refresh operations](supabase-game-data-setup.md) and the [four-stage installation package](sql/cms-installation/README.md).

## Provider sources and adapters

The repository integrates BLS, RentCast, EIA, Census, FRED, and Fulton County open data. Adapter modules parse provider responses, validate units/geography/periods, and perform supported derivations. Examples include CPI-based amounts, listing-weighted rents, electricity cost per customer, and FRED level/year-over-year statistics. Specific configured statistic definitions are documented in [the Explore Data catalog](explorer-statistics-catalog.md).

Provider secrets are read server-side from Supabase Edge Function secret configuration. Names are listed in `supabase/functions/.env.example`; never expose values in docs, logs, Git, or browser variables. The frontend uses only the Supabase publishable key.

## Scenario numerical maintenance

### Active catalog and implementation boundary

`supabase/functions/refresh-game-data/index.ts` imports `supabase/functions/_shared/game-data-catalog.json`. The catalog remains an active input: it supplies calculation/source bindings, baselines, household/rent parameters, refresh policy, and logical card/choice/fact keys used by adapters and derivations. It also retains narrative templates for historical/full-catalog tooling, but the current worker takes `numericalOnly: true` and returns before that narrative-construction path. `tools/build-library-edition.mjs` is a retired stub that deliberately throws; it is not a current producer or operational command. `tools/scenario-library.mjs` compiles authored Markdown into `docs/data/scenario-library-draft.json`, while `tools/build-scenario-inventory.mjs` generates review documentation. Neither tool publishes gameplay editions; see [scenario artifact generation](supabase-game-data-setup.md#responsibility-boundaries).

### Numerical projection and copy boundary

The catalog is not the CMS and does not authorize database writes. Edition-local associations constrain destinations and source/definition mappings; the worker skips unconfirmed, overridden, tax-copy-blocked, or definition-mismatched associations. The current publication envelope is `cms-numerical-v1`; the database rejects legacy catalog-shaped publication payloads. Its service-only RPC resolves destinations from stored associations, checks the source head and association revision, validates observations, and applies only these direct field projections:

| Database field | Calculation or provider inputs | Boundary |
| --- | --- | --- |
| `jobs.median_hourly_wage` | Confirmed BLS OEWS SOC/area result | Keeps authored hours, reference year, citation, requirements, approval, and other job fields. PostgreSQL recalculates generated `weekly_gross_income` from the new wage and existing hours. |
| `scenario_edition_prices.clothing_cost` | Configured CPI apparel baseline and index | Updates the edition price only; group runtime price behavior is separately defined. |
| `persona_expenses.amount` | Confirmed CPI, RentCast, EIA, or other configured amount slot | Expense identity, persona, name, due day, recurrence, and linked scenario are outside the projection. |
| `persona_expenses.late_fee_amount` | Separately configured CPI fee slot | Principal and fee are independent associations; a fee is not inferred from principal. |
| `choices.balance_change` | Configured signed choice cost or explicitly approved tax calculation | Choice wording, response copy, CAC requirement, scenario, and relationships are preserved. |
| `choices.upfront_cost` | Configured affordability threshold or explicitly approved tax preparation fee | Independent of the signed balance effect; tax values require a compatible approved pair and copy approval. |

These are direct numerical updates, not the complete database write set. When a value changes, the database copies the full edition graph through the shared CMS copy helper into a new draft/version, remaps owned identities and relationships, and applies the approved projection to that copy. It verifies the copied graph against the source plus recorded numerical effects, checks that the source graph stayed unchanged, and finalizes through the shared publication lifecycle. Published source rows, existing playthroughs, group sessions, responses, and incurred bill records are not edited by that new publication. If accepted observations produce no changed field, the operation is recorded against the existing version without allocating another edition.

The refresh also writes operational/evidence records separate from content: the worker updates `game_data_refresh_runs` and the RentCast ZIP cache; it can record provider-request evidence in `cms_private.provider_observations`; and the publication RPC records accepted `numerical_observations`, changed-field `numerical_effects`, and an idempotent `numerical_operations` receipt. These steps span separate requests; recording a provider observation alone is not publication. Identical operation retries return their saved result, while reuse with a changed payload or a stale source head/association revision is rejected. The worker payload contains observations and source/association identity, not an arbitrary caller-supplied table/row/column update map.

The database checks exact association definitions and source identity, current published heads and revision, numeric bounds, and wage-year requirements. Tax-linked projections remain blocked unless related calculations are both approved and their stored response copy is approved; refresh does not write `response_text`. It does not directly update authored facts, prose, schedules, hours, relationships, starting balances, job metadata, or other gameplay rules. Provider formulas and defaults remain partly in code, the JSON catalog, and SQL. PostgreSQL derives weekly gross from wage and authored hours. See [CMS numerical management](cms-numerical-management.md) for staff association controls and [the refresh guide](supabase-game-data-setup.md) for operations.

The CMS staff publication workflow separately publishes saved editorial drafts under staff authorization. Shared database lifecycle internals do not collapse the two authorization paths. Some formulas, defaults, gameplay rules, provider adapters, and provider constraints remain in code, catalog configuration, or SQL; CMS associations constrain writes but do not define those calculations. See [staff numerical management](cms-numerical-management.md) for field controls and [refresh operations](supabase-game-data-setup.md) for operational behavior.

Conceptually, calculation definitions/provider inputs describe how values are obtained; associations authorize which content fields can use them; observations record what a provider returned; database validation/publication creates an immutable edition. Do not collapse these into a single “CMS publishes source data” step.

### Refresh orchestration

The Edge Function authenticates maintenance requests, reads current published state and configured work, calls providers, validates/derives results, records provider observations/run state, and submits eligible changes to database functions. A normal `dryRun: true` still reads state and can call providers, but does not persist the refresh operation, provider observation, or publication. The separate Census-facts operation can record an observation when requested without publishing or rewriting authored facts. Cron migrations define scheduled invocation; they do not prove a hosted schedule is installed. Provider failures may leave a field unchanged or carry forward an existing usable value according to that adapter's rules; successful independent fields can still be published. Freshness safeguards are provider-specific: wages have a worker and database accepted-year floor, but CPI and EIA currently lack an equivalent accepted-period check. Structural period validation and descending retrieval order do not prevent an older-than-previously-accepted period from being published. See [the detailed limitation and revision-policy questions](supabase-game-data-setup.md#accepted-reporting-periods-and-revisions) and the [catalog dependency investigation](investigations/catalog-driven-game-data-dependencies.md). This describes repository code, not hosted behavior.

Numerical maintenance is subject to the CMS installation package’s explicit gates. The Stage 01 installer remains a review artifact with its safety gate; subsequent stages do not authorize hosted execution. Do not execute or deploy based solely on this API documentation.

## Explore Data

`refresh-explorer-statistics` is a separate server-side pipeline. It dispatches to FRED, EIA, Census, and Socrata adapters using active statistic definitions and their source references. Adapters retrieve and derive observations; `record_explorer_observation` records them. The November 18 automatic-publication migration publishes first values and eligible non-older periods/revisions automatically, while older periods remain staged. Public frontend reads use published-only RPCs. This is separate from scenario numerical associations and edition publication. See [Data Explorer](data-explorer.md) and its [statistics catalog](explorer-statistics-catalog.md).

## Credentials and access

Provider keys and maintenance tokens belong in approved server-side secret storage. The service role is privileged and must not be used in browser code. Public Explorer reads are intentionally exposed through restricted RPCs; refresh and publication operations remain protected. CMS staff access requires Supabase Auth and database staff authorization, and database policies/functions enforce the boundary independently of frontend route guards.
