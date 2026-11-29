# Database and data model

This is a verified overview of major database concepts visible in checked-in migrations, SQL installation artifacts, and application queries. It is not a complete generated schema. Use migrations and the staged Supabase installation package for exact columns, constraints, policies, and function signatures. Repository SQL does not prove hosted deployment.

## Content editions

`content_versions` identifies edition records and their publication status. Personas, scenarios, choices, jobs, services, facts, and their associations carry edition scope in the migrations and application queries. Stable logical scenario keys can be represented by edition-specific scenario records. Publication creates an immutable edition for new playthroughs; existing runs retain their starting `version_id`.

The staff dashboard reads edition-scoped personas, scenarios, jobs, services, and statistics. Its current panels are primarily a viewer; do not infer full editing capabilities from the underlying content tables.

## Gameplay records

`playthroughs` represent an individual run and include ownership/session information, persona and version references, day/status, balances, and gameplay state. `playthrough_responses` (and associated protected operations) record committed decisions. Database functions validate ownership, current state, and relevant content relationships while applying gameplay changes. Exact operation behavior is feature-specific; see [scenario](scenarios.md), [employment](phase-2-employment.md), and [bills](bills-system.md) documents, treating dated implementation records as historical evidence unless independently current.

Group gameplay uses group session and participant records, with membership, role, state, voting, and finance-related structures added by later migrations. Individual and group financial state must remain separated according to protected operations. The full set of group relationships is migration-defined and is intentionally not restated here.

## Numerical associations and source evidence

Scenario numerical bindings associate a target field with a defined source, period/baseline, units, formula inputs, and provenance. `scenario_edition_prices` stores an edition-level resolved snapshot used by the numerical refresh/publishing path. CMS-managed associations constrain the targets and source relationships eligible for numerical updates; they do not themselves implement provider fetching or calculations.

Source refresh records and observations preserve retrieved values and provenance before or as they are applied to an edition. The exact tables and validation rules differ between scenario game data and Explore Data statistics. Explore Data uses statistic definitions and source references, recorded observations, and publication state. Consult its migrations and [statistics catalog](explorer-statistics-catalog.md) for exact provider metadata.

The JSON game-data catalog supplies calculation definitions and provider inputs to refresh/build tooling. It is not a published database edition and is not the authority for published values. Provider code fetches and derives candidate values; protected database functions validate associations and candidate content, then publish a version. See [architecture](architecture.md) and [API integrations](api.md).

## Relationships and limits of this overview

Edition-scoped foreign keys and constraints are present in migrations for major content relationships. Specific association cardinality, policy, and function behavior must be confirmed in the defining migration; this overview does not claim every relationship is one-to-one or exhaustive. Application TypeScript types are read models and do not define database truth.

Historical editions and playthrough responses are retained to preserve what a player encountered. New editions apply to new runs; updates must not mutate a run’s pinned content or retroactively rewrite its financial history.

## Evidence to consult

- `supabase/migrations/`: schema, constraints, RLS, triggers, and protected functions.
- `supabase/content/`: prepared content and edition SQL artifacts; inspect before any authorized installation.
- `supabase/functions/`: provider refresh and database orchestration.
- `frontend/src/services/`: queries and RPC calls actually used by the application.
- [Supabase game-data setup](supabase-game-data-setup.md): operational source refresh and installation information.

The project uses a four-stage manual Supabase installation process. Follow its current installation package and approved runbook; do not reset a hosted project, reconstruct migration history, or automatically apply migrations.
