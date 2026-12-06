# Explore Data

Explore Data is the public `/data` feature. It presents selected CAC annual outcomes alongside source-attributed community statistics in six topics: Housing, Food, Employment, Clothing, Youth, and Finances. Its visual scenes are explanatory presentations, not simulation inputs. Some scene elements remain illustrative; their values must not be interpreted as measured data.

## How the page gets its information

The frontend is in `frontend/src/pages/public/data/`. `DataExplorerPage` composes topic scenes, topic navigation, presentation controls, CAC outcome cards, and published-statistic views. `dataExplorerContent.ts` defines topic/story configuration, and the scene components render values and visualizations. `cac-outcomes.csv` is a checked-in copy of CAC's annual outcomes; `cacOutcomes.ts` validates it and `cacFacts.ts` selects and formats the rows shown. This local CAC content is separate from database-backed community statistics.

The live statistics path is:

```text
Page and topic hook
  -> explorerService.ts (validate returned fields)
  -> Supabase RPCs: get_explorer_categories / get_explorer_category_statistics
  -> published statistic definitions joined to published observations
```

The frontend sends no provider request and performs no writes. The public RPCs expose published rows, not staged observations or source bindings. Calls do not require a player or staff login; database grants and function logic provide the public read boundary. Direct table access and refresh/maintenance operations are restricted separately. If the read fails, the page displays an unavailable/retry state rather than substituting a made-up value.

Database-backed statistics are defined in `explorer_statistics`, their sources in `explorer_sources`, and retrieved values in `explorer_statistic_observations`. `get_explorer_categories` supplies topic summaries/counts; `get_explorer_category_statistics` returns a topic's published observations with display/source metadata. See the schema and functions in `supabase/migrations/20261117150000_explorer_statistics.sql` and the later statistic migrations.

## Publication and refresh

Explore Data is not the staff CMS and is not the scenario numerical refresh pipeline. It has its own statistic definitions, provider adapters, observations, and publication functions. The `refresh-explorer-statistics` Edge Function fetches and validates configured sources and records observations through a service-role RPC. For active statistics, `record_explorer_observation` automatically publishes a first value, a new revision, or a value whose period is not older than the published period. Identical checks are idempotent. An older-period result remains staged; failed/invalid fetches do not replace the last published value. Staff-only restore tools remain available, but routine publication does not require staff approval. The automatic behavior is implemented in `20261118120000_explorer_automatic_publication.sql`.

Cron migrations define a monthly refresh schedule, but checked-in migrations do not establish that a schedule or function is installed in a hosted project. See [the statistics catalog](explorer-statistics-catalog.md) for providers and measures, and [the game-data setup guide](supabase-game-data-setup.md) for the separate scenario refresh pipeline. The four-stage database installation instructions are [here](sql/cms-installation/README.md).

## Adding or changing a statistic

Statistic definitions include topic, source, title/description, unit, geography, provider reference, display order, visualization type/configuration, and optional derivation note. The current adapters interpret provider references and implement supported transforms. Adding a statistic generally requires a migration that defines its source and statistic, an adapter/transform if no existing provider path supports it, and frontend scene/configuration work if it needs a new presentation. A database row alone cannot add a new provider implementation or a new bespoke scene.

The frontend currently supports units `percent`, `percent_change`, `usd`, `cents_per_kwh`, `index`, and `count`, and visualization metadata `meter`, `pictogram`, `trend`, `comparison`, and `figure`. A supported schema value does not guarantee a particular scene can render every presentation; scene wiring and configuration still matter. The page also uses selected statistics for specific visual scenes, so changing keys or interpretation requires checking `dataExplorerContent.ts`, scene components, and tests.

## CAC outcomes and illustrative scenes

CAC outcome figures come from the CSV and are not live API observations or statistics published by the Explorer database. The CSV loader rejects malformed input rather than showing a partial/guessed dataset. The labels and year/geography interpretation should follow the source workbook and CAC review.

The grocery basket, clothing rail, and selected icon-scene quantities are illustrative presentation devices. Where a scene maps a published percentage to a fixed number of icons/windows/riders, the displayed exact statistic and geography/period provide the source meaning; the icon count is a rounded visualization, not a separate population estimate. A scene with no published dependency should show its neutral/unmarked state.

## Developer references

- Frontend data access: `frontend/src/services/explorerService.ts` and `frontend/src/pages/public/data/useExplorerStatistics.ts`.
- Topic and scene configuration: `frontend/src/pages/public/data/dataExplorerContent.ts` and adjacent scene components.
- Provider refresh: `supabase/functions/refresh-explorer-statistics/` and `supabase/functions/_shared/explorer-*.mjs`.
- Definitions, access controls, observations, and RPCs: `supabase/migrations/20261117150000_explorer_statistics.sql` and subsequent Explorer migrations.
- Per-statistic source and derivation reference: [explorer-statistics-catalog.md](explorer-statistics-catalog.md).
- Broader system boundaries: [architecture](architecture.md) and [external integrations](api.md).
