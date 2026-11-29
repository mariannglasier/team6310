# Pre-migration numerical CMS safety audit

## Executive summary

**Requires migration.** The connected hosted database still runs the legacy catalog publisher. The numerical CMS schema, tables, triggers and RPCs are absent. The hosted publisher matches the earlier captured legacy definition, and the repository worker expects the replacement contract. A new CMS frontend or worker cannot complete the transition by itself.

**Requires investigation.** The archived replay draft inherited an empty price table from local published edition 9009. The sole saved local clothing row is an explicitly simulated sibling-draft fixture. The local employment routine also lacks the hosted edition-price lookup. Restoring a real price requires an approved source and provenance. No price was restored.

**Potentially destructive.** A chronological replay of repository migration files is unsafe against the established hosted database. The candidate installer targets the captured pre-CMS schema and rejects partial installs. Its unconditional gate remains in place. Changing the publisher without coordinating the worker also creates an immediate contract mismatch.

**Verified safe.** This investigation used repository reads and explicit `BEGIN READ ONLY … ROLLBACK` catalog and data queries. No database or repository state was changed apart from this report. The installer, workers, gameplay functions and publication operations were not executed.

## Scope and evidence

- Hosted inspection used the configured Supabase connector. The server identified PostgreSQL 17.11, database `postgres`, session and effective role `supabase_read_only_user`, and both transaction and default read-only settings `on`. The role is not superuser, has RLS bypass for inspection, and lacks inspected INSERT/UPDATE/DELETE privileges on `content_versions`. Existing cron endpoint metadata corroborates the expected project ref `uucneyuspeqpygiucfvr`. Management-plane identity and deployed Edge Function bodies were not inspected.
- Local inspection used the named disposable `supabase_db_team6310-phase2-verification` container. It read stored rows, snapshot counts and routine definitions. No real provider requests were made.
- The [November 25 hosted reference](../sql/cms_hosted_reference_20261125.json) and later seven-function capture are the baseline. The 757ad34 verification checkpoint is the Git boundary before staff management, with 17a0cab used as the earlier comparison before shared copy and numerical maintenance. The six forward files below are all additions, with no modified historical migrations in that comparison. The working-tree editor and test changes contain no migration edits. The separate routing correction and thirteen original CMS references are included as prerequisites to explain what this host lacks.

## Local replay and Interview clothing

**Verified safe.** Clothing configuration is a single `public.scenario_edition_prices` row per edition. Its primary key and foreign key are `version_id`. It stores the positive two-decimal `clothing_cost` and `source_snapshot`. The original source publisher inserted this row from its catalog settings when creating an edition. The CMS snapshot represents absence as an empty array. The copier iterates existing rows, remaps their edition and preserves their other values. The read model only offers an Interview clothing object when a row already exists. An association can manage an existing field but does not provision missing data. [Original price schema and publisher](../../supabase/migrations/20261117003427_scenario_source_refresh.sql) · [Shared copy](../../supabase/migrations/20261126045554_shared_content_copy.sql) · [Overview](../../supabase/migrations/20261127194223_numerical_review_read_models.sql)

| Local version | Observed clothing configuration |
| --- | --- |
| 9009, published parent of the replay | No price row or clothing association |
| 9008, 9007, 9006, 9002, ancestors of 9009 | No price rows |
| 9012, Archived BLS Wage Replay | No price row or clothing association |
| 9011, Automatic Updates Manual Review, sibling | Only saved clothing row anywhere in this local database. $61.80 and one association. Snapshot explicitly says “manual verification only.” |

**Verified safe.** The replay script calls `cms_create_draft` with 9009 as its source. It adds the archive job and simulated wage history. It does not remove or add prices. Parent and replay counts agree for 6 scenarios, 14 choices, 2 personas, 8 expenses, 1 fact copy and 2 library metadata rows, and each has zero statistics, support effects, bill links and scenario-statistic links. The replay has four jobs versus three in the parent, as expected. These are structural checks. They do not prove literal equality of every copied field or complete gameplay coverage. The sibling has two additional fact copies as well as its test price. Local playthrough count was 158. [Replay script](../../tools/local_sql/bls_archive_manual_review.sql)

**Requires investigation.** The local verification DB has compatible table storage without `public.edition_clothing_cost(uuid)`, and its `submit_employment_action` does not reference that helper. Hosted individual employment initializes a run's clothing price via `edition_clothing_cost(r.version_id)` and uses the saved employment-state price to charge for a purchase. The helper reads the published row for the exact edition or falls back to $60.00. The frontend consumes the server value and also supports the older $60.00 fallback. The captured hosted group routines inspected here do not call the helper. The known captured group path uses its existing fixed $60 behavior. Restoring a local row would demonstrate the CMS configuration and copying, and the present local employment path would still use its compatibility constant. The guarded installer preserves the captured employment routines. [Local compatibility storage](../../tools/local_sql/cms_price_compatibility.sql) · [Individual frontend](../../frontend/src/services/employmentGameplay.ts) · [Installer compatibility record](../cms-existing-database-installation.md)

**Requires investigation.** A future authorized restoration should first establish an approved source price and provenance for this specific local fixture. Hosted editions 3–14 have stored $60.00 rows, but no evidence establishes any of those editions as the replay's source. Neither the local runtime fallback, the apparel CPI baseline nor the sibling's $61.80 proves an authored row for 9009. Once authority is established, copy only the approved price and source snapshot to the isolated unpublished replay, checking its identity, empty slot and absence of gameplay references. Verify that the parent, sibling, runs and unrelated draft rows are unchanged. A numerical association would require separate explicit configuration. Leave the fixture as-is until those conditions are met.

## Hosted state and preservation

**Verified safe — observed baseline.** Editions 1–14 are all published, with no duplicate edition numbers. Editions 1 and 2 have no clothing price row. Editions 3–14 have $60.00 with legacy catalog snapshots. There are 112 jobs, 8 per edition. All inspected jobs are active and approved, metro code 12060, wage year 2025, and have reviewed and sync timestamps and a BLS series URL. These are legacy metadata. No accepted numerical CMS provenance connects these amounts to an exact original input. The hosted cashier carries $14.43 in all 14 editions. The other seven stored hourly rates likewise repeat across those editions.

| SOC | Saved hourly wage |
| --- | ---: |
| 31-1120 | $14.39 |
| 35-3023 | $13.36 |
| 37-2011 | $17.28 |
| 41-2011 | $14.43 |
| 41-2031 | $15.79 |
| 43-4051 | $20.54 |
| 43-9061 | $20.83 |
| 53-7065 | $17.39 |

There are 64 playthroughs, pinned by edition as 1:23, 2:17, 6:1, 7:1, 8:5, 10:1, 12:1, 13:13, 14:2. The 27 group sessions are pinned as 1:1, 2:8, 13:17, 14:1. No inspected playthrough or group edition reference was null or orphaned. There are 3,727 choices, 56 personas, 530 scheduled expenses and 3,665 fact copies. There is one legacy `game_data_refresh_runs` record. The numerical ledger tables are absent, so there are no CMS associations, source destinations, accepted wage observations or effects to carry over from those tables.

**Potentially destructive.** Existing wage URLs, amounts, edition snapshots and legacy bindings cannot safely authorize new numerical ownership. Do not seed associations from matching names, IDs in source snapshots, or numeric coincidences. Do not backfill historical price rows or rewrite the fallback behavior of editions 1–2. Preserve all existing relational records, publication metadata, selectors and gameplay pins. A before/after release comparison should include scoped row fingerprints and exact function metadata, not just counts, and recovery should be rehearsed before any release. This read-only snapshot establishes no backup or recovery capability.

## Migration inventory and deployed schema comparison

The hosted ledger has no entry on or after November 25. It records the earlier source-refresh migrations, including `20261117003427`, `20261117004053` and `20261117061147`. Some unrelated older hosted entries and repository migration filenames use different timestamps. Treat the historical ledger as evidence of recorded actions and the catalog as evidence of actual objects.

| Forward migration | Host ledger and actual definitions | Dependencies, impact and disposition |
| --- | --- | --- |
| `20261126045554_shared_content_copy` | Unrecorded. Private schema and `copy_content_graph` absent. | Requires CMS workspace, lineage, snapshot and shared draft functions. Extracts the existing clone logic and checks the expected function fragments. No content backfill. **Requires migration**, through the resolved installation path. |
| `20261126051857_numerical_maintenance_publication` | Unrecorded. Tables, capabilities, numerical RPCs and triggers absent. The same public publisher signature is present with the legacy body. | Requires shared copy and protected publication/routing. Adds private schemas' numerical tables and constraints, changes workspace/publication authorization and replaces the publisher. Workspace/publication columns and constraints are modified. No existing job, price, choice or obligation values are rewritten by installing it. **Potentially destructive** as a standalone or out-of-order application because the active legacy worker contract changes. |
| `20261126204049_numerical_staff_management` | Unrecorded. Catalog, eligibility helpers, field read, change RPC, fact preview and geography trigger absent. | Requires numerical base. Adds pause to the allowed association statuses, checks existing rows when replacing the constraint, exposes draft-only actions and adds job geography invalidation. No content backfill. **Requires migration**, after the base. |
| `20261127194223_numerical_review_read_models` | Unrecorded. Overview and field-review RPCs absent. | Requires staff management and the existing association/effect/audit records. Read models for overview, actions and provenance. No data rewrite. **Requires migration**, after staff management. |
| `20261127204531_numerical_source_evidence` | Unrecorded. Evidence helper and field-details RPC absent. | Requires field review plus existing numerical provenance. Adds evidence projection and staff-authorized field details. No backfill. **Requires migration**, after review read models. |
| `20261127221539_archived_wage_fixture_evidence` | Unrecorded. Archive-aware evidence helper absent. | Replaces the preceding evidence formatter with a narrowly validated display case for a simulated local application backed by an official archive. Contains no fixture DML. **Requires investigation** for hosted scope. The local replay and its fixture history are unnecessary on hosted; separately decide whether this display-only patch belongs in the release. |

**Requires migration.** The thirteen prior CMS sources are also unrecorded and their defining private schema and public CMS routines are absent. Their responsibilities, in repository order, are listed here. They are input references for the resolved installer and have interdependent intermediate definitions.

| Earlier reference | Responsibility and installation impact |
| --- | --- |
| `20261117020650_cms_scenario_workspace` | CMS ownership, workspace, draft copy and lineage |
| `20261117152243_cms_scenario_choices` | Staff choice persistence and ordering |
| `20261117155926_cms_draft_deletion` | Draft-only reference checks and delete workflow |
| `20261117163821_cms_scenario_deletion` | Scenario-owned deletion and lineage cleanup |
| `20261117203330_cms_scenario_facts` | Fact editing and metadata persistence |
| `20261118003605_cms_persona_persistence` | Persona and scheduled expense persistence |
| `20261118015750_cms_persona_preserve_expenses` | Expense preservation on persona edits |
| `20261118043202_cms_persona_deletion` | Reference-aware draft persona deletion |
| `20261118074410_cms_job_workspace` | Draft job read/write and deletion |
| `20261118130044_cms_publication_contract` | Publication requirements and compatibility |
| `20261118130349_cms_publication_preflight` | Read-only preflight and diagnostics |
| `20261118131554_cms_atomic_publication` | Saved-revision atomic publication, immutable guards and receipts |
| `20261118185602_cms_minimum_publication` | Minimum playable content rules |
| `20261125211451_individual_publication_routing` | Unrecorded routing and validator correction. Hosted progression still matches the captured old definition. Requires installed CMS preflight/runtime contract. The candidate incorporates its reviewed correction. Applying it alone would alter active routing and depend on absent CMS objects. **Potentially destructive** out of order. |

The earlier sources install functions, schema, preconditions and guards. Their later staff data mutations require invocation. The resolved installer avoids executing superseded persistence definitions and historical patches. The investigation did not replay any file to test its standalone behavior. [Installer source-by-source audit](../cms-existing-database-installation.md#audit-of-all-thirteen-cms-sources)

### Numerical security and semantic gaps

**Requires migration.** The repository contract places associations, their revisions and events, observations, operations, effects, provider observations and maintenance capabilities in `cms_private`. It enables RLS and revokes direct application roles' table access. Immutable triggers protect observations, receipts and effects. Protected maintenance entry points validate service authorization, current heads and association revisions, transaction-bound capabilities, operation identity and payload. Staff listing, save/reconfirm, overview, field review, details and fact-preview RPCs have separate staff checks. Draft overrides are sticky. SOC, area, household/context and geography changes can invalidate confirmed definitions, and destination deletion marks it missing. The host has no counterpart for those new objects or grants. The legacy clothing table itself has RLS, no policies, owner and service-role ACLs and an enabled immutability guard trigger. [Numerical maintenance SQL](../../supabase/migrations/20261126051857_numerical_maintenance_publication.sql) · [Staff management SQL](../../supabase/migrations/20261126204049_numerical_staff_management.sql)

**Verified safe — exact captured routine comparison.** All 85 earlier reference signatures resolved. Their definition MD5, owner, ACL, security-definer flag and routine settings matched the captured reference. This includes the seven captured group routines. Hosted `publish_scenario_source_edition(jsonb)` is owned by postgres and executable by service role, with definition MD5 `50aca7c8a1fc0f11ef05891c200d0373`. It has catalog scenario construction and legacy wage metadata writes including `lastSyncedAt`. It has no `cms-numerical-v1` handling. Hosted `manage_scheduled_scenario_progression()` matches the captured pre-CMS hash `045c1c74b6d3cd9633129fd3f5f2821e`. The current repository publisher and routing correction are therefore substantive differences. Independent read-only catalog comparisons also matched all 290 columns, 199 constraints, 65 indexes, 24 triggers, 26 policies and 27 default-ACL entries, with no missing or unexpected entries. The inspected table ownership/RLS check had zero exceptions, the routine count was exactly 85, and all five expected extensions were present. These comparisons did not exercise the installer role or every effective-role assertion and do not validate deployed Edge code.

## Hardcoded scenario and edition dependencies

| Dependency | Effect in repository and host |
| --- | --- |
| Catalog keys, bindings and approved definitions | Current worker still imports `game-data-catalog.json`. Static binding keys, CPI baselines and series, EIA target and RentCast ZIPs/household definitions control what can be calculated. Staff catalogue definitions are validated against these worker calculations. The labels and keys themselves grant no write authority. |
| Catalog cards during retrieval | Even with `numericalOnly: true`, CPI retrieval includes general-fact series from catalog cards and builds freshness labels from card keys/titles. Catalog-derived source requests and fallbacks can run without a matching CMS destination. Jobs are loaded from the current published edition for BLS, and observation projection checks exact confirmed coordinates. |
| Legacy scenario reconstruction | The non-numerical adapter branch still constructs catalog bill and choice values and facts, including the explicit D005 paid-tax path. It remains available to tooling and tests. The current Edge path returns before that construction. The hosted SQL still accepts legacy catalog construction. Existing snapshots retain cards, bindings, retirement and tax metadata. This is a real compatibility risk until the worker and SQL contracts are aligned. |
| Definition-to-destination matching | The new projection walks associations by source edition and stable row/field identity, checks approved definitions and freshness, and ignores held or blocked entries. Tax calculations may remain in backend data, while staff selection and production application remain gated. No scenario title/card-key allowlist grants write authority in the current projection. |
| Edition price and employment sequence | The `clothing` calculation key and Interview clothing label are fixed product concepts. The read model enumerates an actual row for the requested edition. Hosted individual gameplay consumes the pinned price. The captured group constant and local compatibility path do not make a saved edition row appear. |
| Explicit fixed edition IDs | Replay/manual verification setup targets named local fixtures and uses known edition IDs. Installer checks the project and legacy runtime identities, and a separate historical migration targets duplicate rent content. These are fixture, installation or historical repair dependencies. No fixed published edition UUID was found in the current worker's destination selection. It loads the current source head and binds retries to head and association revision. |

**Requires investigation.** The binding universe and provider fan-out retain scenario-derived assumptions, while write authority is edition-scoped. The hosted legacy SQL retains direct catalog-derived content construction. The existing cron metadata has an active job targeting `refresh-game-data` at `0 6 26 * *`. Its timing and target matter for release coordination. Actual hosted worker source and recent invocations were not verified. [Worker](../../supabase/functions/refresh-game-data/index.ts) · [Adapter](../../supabase/functions/_shared/game-data.mjs) · [Projection](../../supabase/functions/_shared/maintenance-refresh.mjs) · [Calculation builder](../../integrations/game_data/catalog.mjs)

## Installer compatibility and conditional order

**Verified safe — current gate and artifact consistency.** The artifact has an unconditional pre-DDL gate. The renderer's `--check` passed without regeneration. The installer consolidates the 13 CMS sources, routing correction, shared copy and numerical base, preserving known legacy tables and capturing exact application catalog/runtime fingerprints. It adds CMS ownership and allocation rules without creating content, and intentionally replaces the captured publisher and individual routing function. The four later staff/read-model/evidence files are outside its generated body. Prior disposable rehearsal tested the installer body with a fixture-only prefix, rollback and logical restoration. This audit did not run the installer or prove that the entire production prefix would pass. [Installer SQL](../sql/install_cms_on_existing_database.sql) · [Installation record](../cms-existing-database-installation.md) · [Native verification](../numerical-refresh-native-verification.md)

**Potentially destructive.** The installer detects partial upgrades and rejects them. It is not an upgrade/resume tool. It also rejects incompatible version, identity/role, extension, routine, catalog and allocation conditions when its checks are reached. A matching public routine signature, a migration ledger entry, or this audit's routine comparison cannot substitute for those checks. Replaying historical jobs, explorer, cron or source-refresh migrations could duplicate structures, override captured runtime or repeat legacy content actions.

**Requires investigation — proposed order only.**

1. Obtain separate approval and confirm the full hosted precondition set, current worker contract, durable backup/recovery and preservation fingerprints. Rehearse the exact transition on an isolated restore. Resolve the gate through the approved release process.
2. Install the resolved pre-CMS foundation, routing correction and numerical publication base using the reviewed release artifact. Coordinate the worker and publisher contract change as one release boundary. An old worker submitting a catalog to the new publisher, or a new worker expecting missing RPCs and submitting numerical payloads to the old publisher, is incompatible.
3. Layer staff management, field review and overview, then source evidence in dependency order. Explicitly decide whether the archive display helper belongs in the hosted release. Keep the local SQL replay fixture out. Check expected role access, exact signatures and hashes, price and gameplay compatibility, and before/after data fingerprints before exposing the corresponding frontend.
4. Preserve legacy snapshots and histories. Confirm only individually approved associations on a draft. Installation alone should create no provider-owned destinations and should publish no replacement gameplay edition.

## Frontend-only changes

**Verified safe — no migration is needed for these changes themselves.** Jobs section grouping and field help, new-draft approval/activation defaults, explicit skill Yes/No controls and missing-flag handling on an ordinary staff save, the reviewed-at date/time picker and localized formatting, derived gross presentation, connection hierarchy and status styling, and evidence labels/disclosure use existing payload fields or RPC contracts. The hosted site still needs the matching backend before enabling views that call the new numerical CMS RPCs. No backend compatibility is created by deploying presentation code alone.

**Cannot verify.** Hosted Edge code, provider connectivity, production identity preconditions beyond the inspected server/endpoint corroboration, recovery/PITR, and complete before/after release equivalence remain outside this read-only audit. The actual authorized local source for a replay clothing row also remains unresolved.
