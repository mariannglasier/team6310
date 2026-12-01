# Database and data model

This is an overview of major database structures verified in repository migrations, installation artifacts, and application queries, not a generated exhaustive schema. Use migrations and the [staged CMS installation package](sql/cms-installation/README.md) for exact columns, constraints, policies, and function contracts. Repository artifacts do not prove hosted deployment.

## Content editions and CMS workspaces

`content_versions` identifies published and draft content editions. Personas, scenarios, choices, jobs, facts, expenses, categories, and service relationships are edition-scoped through migration-defined keys and references. Stable logical identities can recur across editions while edition records preserve a particular revision.

CMS workspace tables/functions hold draft edits separately from published content. Staff services load and save supported workspaces; publication preflight checks content and numerical readiness, and protected publication functions apply an eligible draft atomically. Numerical association and evidence workflows have separate tables/read models and write boundaries. The precise association status and publication gates are defined in `20261126204049_numerical_staff_management.sql`, `20261127194223_numerical_review_read_models.sql`, and `20261127204531_numerical_source_evidence.sql`; consult those artifacts rather than inferring fields from frontend types.

## Gameplay and groups

Individual `playthroughs` retain ownership, persona/version, day/status, balance, and gameplay state. Committed responses and bill occurrences are persisted separately and applied through protected operations. Group sessions and membership/participant records support host roles, votes, shared progression, and finance state; later migrations define their detailed links and boundaries. These structures are summarized here; exact constraints and operations remain migration-specific.

Existing runs remain pinned to their starting `version_id`. Publishing a new edition does not silently switch their content or rewrite response history and obligations. This is essential for reproducible historical gameplay.

## Numerical sources, associations, and evidence

CMS-managed numerical associations link eligible content fields to controlled source/calculation definitions and govern which fields a maintenance operation may update. Provider observations/evidence record source values, release/provenance, and retrieval details. Numerical maintenance records operational runs and candidate results. These concepts are distinct: an association is an authorized mapping, an observation is retrieved evidence, and neither alone is a published edition.

The database publication functions validate eligible targets and candidate content, preserve edition history, and publish immutable values for new playthroughs. The source provider and executable calculation remain in server-side refresh modules and catalog/configuration; the CMS does not own every endpoint or formula.

## Explore Data

Explore Data statistics use separate `explorer_sources`, `explorer_categories`, `explorer_statistics`, and `explorer_statistic_observations` structures, not the edition-scoped gameplay `statistics` table. Public RPCs return published observations only. The service-role refresh RPC records observations; the November 18 automatic-publication migration publishes eligible new/updated observations without routine staff approval while retaining older-period observations as staged. See [Explore Data catalog](explorer-statistics-catalog.md).

## Evidence and limits

- `supabase/migrations/` defines schema changes, constraints, RLS, triggers, and database functions.
- `docs/sql/cms-installation/` is the staged CMS installation/review package; its Stage 01 foundation remains safety-gated.
- `supabase/content/` contains prepared content/edition artifacts.
- `frontend/src/services/` shows application queries and RPC calls, but TypeScript models are not a complete schema contract.

If a specific relationship or behavior is not clear from the relevant migration/function, treat it as unresolved until inspected. Do not reset hosted Supabase, reconstruct migration history, or automatically apply migrations. Follow the manual installation package and its approval gates.
