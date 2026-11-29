# External data integrations

This guide describes repository implementation, not hosted deployment status. External retrieval, observation recording, CMS content publication, and numerical edition publication are distinct steps. For the system overview see [architecture](architecture.md); for current operating boundaries see [numerical refresh operations](supabase-game-data-setup.md) and the [four-stage installation package](sql/cms-installation/README.md).

## Provider sources and adapters

The repository integrates BLS, RentCast, EIA, Census, FRED, and Fulton County open data. Adapter modules parse provider responses, validate units/geography/periods, and perform supported derivations. Examples include CPI-based amounts, listing-weighted rents, electricity cost per customer, and FRED level/year-over-year statistics. Specific configured statistic definitions are documented in [the Explore Data catalog](explorer-statistics-catalog.md).

Provider secrets are read server-side from Supabase Edge Function secret configuration. Names are listed in `supabase/functions/.env.example`; never expose values in docs, logs, Git, or browser variables. The frontend uses only the Supabase publishable key.

## Scenario numerical maintenance

### Active catalog and implementation boundary

`supabase/functions/refresh-game-data/index.ts` imports `supabase/functions/_shared/game-data-catalog.json`. The catalog remains an active input, not a retired publisher: it supplies authored card/fact templates, numerical targets and baselines, household/rent parameters, and refresh policy/provider configuration. `game-data.mjs` and related adapters fetch/validate inputs and derive candidates. `tools/build-library-edition.mjs` consumes authored library/catalog data and writes edition artifacts; `tools/build-scenario-inventory.mjs` reads the compiled catalog for inventory output. Review generated targets before running build tools.

The catalog is not the CMS and does not authorize every database write. CMS-managed numerical associations constrain target fields and source/definition mappings. Provider retrieval produces observations/evidence; shared maintenance code builds a candidate; database functions validate associations and candidate state, then record/publish through the protected numerical maintenance lifecycle. The current migrations include `record_provider_observation` and `publish_scenario_source_edition`, with CMS workspace/publication contracts and numerical association/evidence tables. CMS controls authored content and configured associations through staff workflows; it does not currently own every adapter implementation or formula. Some formulas, defaults, gameplay rules, and provider constraints remain in code, catalog configuration, or SQL.

Conceptually, calculation definitions/provider inputs describe how values are obtained; associations authorize which content fields can use them; observations record what a provider returned; database validation/publication creates an immutable edition. Do not collapse these into a single “CMS publishes source data” step.

### Refresh orchestration

The Edge Function authenticates maintenance requests, reads current published state and configured work, calls providers, validates/derives results, records provider observations/run state, and submits eligible changes to database functions. Cron migrations define scheduled invocation; they do not prove a hosted schedule is installed. Dry-run behavior and whether operational evidence is recorded are path-specific; inspect the current worker before treating dry run as side-effect free. Provider failures can carry forward prior values only where the applicable binding and database validation support it. See the setup guide and migration-specific evidence.

Numerical maintenance is subject to the CMS installation package’s explicit gates. The Stage 01 installer remains a review artifact with its safety gate; subsequent stages do not authorize hosted execution. Do not execute or deploy based solely on this API documentation.

## Explore Data

`refresh-explorer-statistics` is a separate server-side pipeline. It dispatches to FRED, EIA, Census, and Socrata adapters using active statistic definitions and their source references. Adapters retrieve and derive observations; `record_explorer_observation` records them. The November 18 automatic-publication migration publishes first values and eligible non-older periods/revisions automatically, while older periods remain staged. Public frontend reads use published-only RPCs. This is separate from scenario numerical associations and edition publication. See [Data Explorer](data-explorer.md) and its [statistics catalog](explorer-statistics-catalog.md).

## Credentials and access

Provider keys and maintenance tokens belong in approved server-side secret storage. The service role is privileged and must not be used in browser code. Public Explorer reads are intentionally exposed through restricted RPCs; refresh and publication operations remain protected. CMS staff access requires Supabase Auth and database staff authorization, and database policies/functions enforce the boundary independently of frontend route guards.
