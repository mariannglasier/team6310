# CMS migration merge audit

November 18, 2026. **Investigation/documentation only. No migrations or schema/data
changes were performed. Database rollout readiness is not established.**

This follow-up traces the legacy publisher and provides a **conditional hosted
runbook**, not deployment authorization. The existing 13-file inventory and combined
order remain below. Start with [publisher execution](#legacy-source-publisher-execution-trace),
[integration strategy](#recommended-publisher-integration-strategy),
[hosted preflight](#hosted-schema-and-history-preflight),
[backfill procedure](#already-migrated-main-hosted-upgrade-runbook), and
[final go/no-go](#final-gono-go-checklist). Commands explicitly marked **future hosted**
were not executed and must not be run until separately authorized.

## Scope and evidence

- Branch: `admin-content-management-system`, HEAD `17c116e4042e00e8ca7e86df504629558b20d667`.
- Comparison target: **`main` / `origin/main`**, the remote default branch, assumed
  used for this investigation of main-to-CMS integration. A read-only `git ls-remote
  origin refs/heads/main` returned `0e42ce185628628a6b5dbab2701d565a2db034ad`, matching the cached ref.
- Common ancestor: `f15ae67bf96de75de674808bbfac6391a374003c`. The CMS branch adds **13** migrations; target adds
  **35** since that ancestor (26 from the first audit plus nine newly merged Explorer migrations). All 32 common migrations are unchanged on both sides.
  Branch has 45 files, target 67; combined history has **80**, with no duplicate
  filenames or timestamp identifiers. No historical migration was modified/deleted
  by the CMS branch. A two-tip diff showing target-only files as deleted is not a
  branch deletion; the three-way/addition comparison is the relevant evidence.
- Inspected actual branch SQL, target SQL with `git show`, local-only tooling,
  startup/config, security/architecture and previous verification documents.
- Read-only local PostgreSQL 17.11 catalog inspection used only Docker socket
  `unix:///var/run/docker.sock`, container
  `supabase_db_team6310-phase2-verification`, database `postgres`. Read transaction
  covered ledger presence, definitions, owners, ACLs, RLS, policies, constraints,
  triggers and recorded runtime hashes. No hosted database or secrets were queried.
- Supabase MCP is available, but no database MCP call was made: its target was not
  established as local and hosted access is expressly prohibited. CLI calls were
  `--help` only. No fixture-writing SQL/API/browser suites were run in this audit.

## Complete CMS inventory

The timestamp is the **filename identifier**, not proof of execution time or a
record of where it has been applied. “Forward” below means a successor on its
specified predecessor schema; none is universally applicable to an arbitrary
partially migrated database. All 13 use explicit BEGIN/COMMIT transaction boundaries.

### 1. Scenario workspace

`20261117020650_cms_scenario_workspace.sql` — timestamp **2026-11-17 02:06:50** (timezone not encoded).

- Changes/functions/triggers: Adds `cms_private`, `content_versions.cms_managed`, `content_versions_number_unique`; private `workspaces`, `lineage`, `receipts`, all RLS-enabled. Creates `require_staff`, `version_guard`, `content_guard`; `cms_version_guard` and 12 `cms_content_guard` triggers. Public `cms_list_drafts`, `cms_read_draft`, `cms_create_draft`, `cms_save_scenario`.
- Dependencies/schema assumptions: Requires the full pre-existing public content/gameplay schema, `is_cac_staff`, Auth roles/users and all 12 owned tables including prices. New global allocator serializes every edition INSERT with lock `(6310,1115)`; duplicate existing edition numbers make unique-index creation fail. Source-copy iteration assumes UUID owners, supported single-column FKs and stored generated job income.
- Forward compatibility: One-time forward addition; not replayable (`CREATE SCHEMA`, tables/index/triggers and unguarded column addition).
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 2. Scenario choices

`20261117152243_cms_scenario_choices.sql` — timestamp **2026-11-17 15:22:43** (timezone not encoded).

- Changes/functions/triggers: Adds private RLS `choice_order`. Renames read to `cms_read_draft_core`, revokes its API execution, installs a wrapping `cms_read_draft` and atomic `cms_save_scenario_bundle` for scheduling/choices/order.
- Dependencies/schema assumptions: Workspace migration; existing choice fields, scheduling semantics, scenario relationships and generated UUID support. Renamed reader must have its original name/signature and alias must not already exist.
- Forward compatibility: Forward on exact predecessor; not replayable. Reader rename is part of the live dependency chain, not redundant scaffolding.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 3. Draft deletion

`20261117155926_cms_draft_deletion.sql` — timestamp **2026-11-17 15:59:26** (timezone not encoded).

- Changes/functions/triggers: Adds private RLS `deleting`; patches `version_guard` to admit protected deletion. Adds `cms_delete_draft`: full reverse-owned deletion, inbound FK locks/checks and revision guard.
- Dependencies/schema assumptions: Workspace + choices (`choice_order` explicitly referenced). Exact ` IF OLD.cms_managed OR` anchor must exist. Owns explicit content list; unexpected inbound relationships block instead of cascading.
- Forward compatibility: Forward, one-time and definition-sensitive. Atomic-publication later replaces the guard but preserves this deletion capability; this step cannot simply be dropped.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 4. Scenario deletion

`20261117163821_cms_scenario_deletion.sql` — timestamp **2026-11-17 16:38:21** (timezone not encoded).

- Changes/functions/triggers: Adds `cms_delete_scenario`; deletes its choices/copy/link/metadata/support/order records and related lineage, preserving shared statistics and external history.
- Dependencies/schema assumptions: Workspace/choices/deletion-era schema: eight scenario-owned relations, single/composite inbound FKs, shared receipts. Catalog locks/checks include all schemas.
- Forward compatibility: Forward addition; unguarded `CREATE FUNCTION` is not replayable. Additional inbound relationships fail safely.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 5. Scenario facts

`20261117203330_cms_scenario_facts.sql` — timestamp **2026-11-17 20:33:30** (timezone not encoded).

- Changes/functions/triggers: Renames reader to `cms_read_draft_choices`, installs wrapping reader and atomic `cms_save_scenario_content`. Existing `scenario_fact_copy` is used; no new public fact table or reviewer infrastructure.
- Dependencies/schema assumptions: Choices bundle and existing fact composite identity `(scenario_id,version_id,fact_role)`, fields/constraints/default false eligibility. Draft creator already copies facts in migration 1; this adds authoring/read support.
- Forward compatibility: Forward on exact reader chain; not replayable. Preserves evidence and omitted eligibility; no CAC services-facts changes.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 6. Persona/expense persistence

`20261118003605_cms_persona_persistence.sql` — timestamp **2026-11-18 00:36:05** (timezone not encoded).

- Changes/functions/triggers: Renames reader to `cms_read_draft_scenario_content`, adds full personas/expenses/bill_links reads. Adds private `persona_money` and atomic `cms_save_persona_bundle`.
- Dependencies/schema assumptions: Facts reader, native persona/expense row types, existing expense triggers/defaults, `group_sessions.selected_persona_id`, participant/run relations, `scenario_bill_links`. Uses explicit fields and complete expense list, finite cents, schedule validation, own-edition relationships, inbound-reference deletion protection.
- Forward compatibility: Forward on verified current shape; not replayable. No new persona/expense table or generated-income rules.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 7. Untouched expense preservation

`20261118015750_cms_persona_preserve_expenses.sql` — timestamp **2026-11-18 01:57:50** (timezone not encoded).

- Changes/functions/triggers: Patches `cms_save_persona_bundle` UPDATE to skip unchanged expense rows, avoiding trigger/default normalization during persona-only saves.
- Dependencies/schema assumptions: Exact persona function signature and literal `WHERE expense_id = expense AND persona_id = pid AND version_id = p_version;` anchor. Raises on drift; no new table/grant.
- Forward compatibility: Definition-sensitive forward fix, not a safely replayable no-op. Behavior is necessary to preserve legacy expense values; not redundant.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 8. Persona deletion

`20261118043202_cms_persona_deletion.sql` — timestamp **2026-11-18 04:32:02** (timezone not encoded).

- Changes/functions/triggers: Adds `cms_delete_persona`, deleting only a draft persona and its unreferenced expenses/lineage; blocks linked scenarios, bill recap references and all inbound historical dependencies.
- Dependencies/schema assumptions: Persona bundle-era tables, shared revision/receipts; catalog-wide FK inspection and table locks. Job assignments are not reassigned; scenario links must be resolved explicitly.
- Forward compatibility: Forward function addition, not replayable. No new cascades; unknown dependencies deny deletion.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 9. Job workspace

`20261118074410_cms_job_workspace.sql` — timestamp **2026-11-18 07:44:10** (timezone not encoded).

- Changes/functions/triggers: Renames reader to `cms_read_draft_persona_content`, installs jobs reader; adds private `job_history`, public `cms_save_job`, `cms_delete_job`.
- Dependencies/schema assumptions: Persona reader chain and current jobs row type, generated `weekly_gross_income`, approvals/active checks, skill flags, current job/run employment JSON, group session/job-vote references.
- Forward compatibility: Forward on verified shape; not replayable. Generated column omitted from writes and recomputed by PostgreSQL. References block deletion.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 10. Publication contract

`20261118130044_cms_publication_contract.sql` — timestamp **2026-11-18 13:00:44** (timezone not encoded).

- Changes/functions/triggers: Adds private RLS `publications` audit and `publication_permits`; `immutable_publication` plus `publication_audit_immutable`. Explicit catalog compatibility assertions; no publication permission by itself.
- Dependencies/schema assumptions: All 12 owned version UUIDs and enabled CMS guards, existing bill/progression/group functions, generated job income, smallint edition numbers and unique edition index. Creator must be a trusted owner with privileges to maintain these objects.
- Forward compatibility: One-time forward contract; fails explicitly on incompatible target. Not a substitute for validating gameplay function semantics.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 11. Publication preflight v1

`20261118130349_cms_publication_preflight.sql` — timestamp **2026-11-18 13:03:49** (timezone not encoded).

- Changes/functions/triggers: Adds private RLS `publication_runtime_contract` and captures ten function-definition hashes. Creates/replaces `publication_rule`, `publication_finding`, `publication_heads`, `publication_money`, `publication_route`, `publication_events`, `publication_group_questions`, public staff-only STABLE `cms_publication_preflight`.
- Dependencies/schema assumptions: Publication contract, job-history helper, complete gameplay/catalog schema and ten concrete signatures. Captures installed functions using `regprocedure` and `pg_get_functiondef`. Includes actual CHECK/FK inspection and original strict validation.
- Forward compatibility: Forward only on compatible installed routines. Most CREATE OR REPLACE operations are repeatable technically, but hash INSERT uses ON CONFLICT DO NOTHING and does not reapprove changed runtime semantics. Do not treat file as an idempotent schema installer.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 12. Atomic publication

`20261118131554_cms_atomic_publication.sql` — timestamp **2026-11-18 13:15:54** (timezone not encoded).

- Changes/functions/triggers: Replaces `version_guard` with exact transaction-scoped publication permit; patches `cms_create_draft` to accept CMS published sources and preserve choice-order lineage. Replaces draft listing, renames reader to `cms_read_draft_authoring`, installs final reader; adds `cms_publish_draft`, `cms_recover_draft`, `cms_list_publications`.
- Dependencies/schema assumptions: All prior CMS stages, `deleting`, audit/permits, v1 preflight/heads, `choice_order`, and exact draft-creator predicates/return anchor. Lock, revision/head binding, actor-bound receipts, historical preservation and recovery are explicit.
- Forward compatibility: One-time and definition-sensitive. Renaming and function creation cannot be replayed. The creator patches must retain their checked anchors; audit/permit guards must not be skipped.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

### 13. Minimum publication v2

`20261118185602_cms_minimum_publication.sql` — timestamp **2026-11-18 18:56:02** (timezone not encoded).

- Changes/functions/triggers: Replaces rule catalog, complete preflight and publisher validator binding with `cms-publication-v2`. Optional scenario/fact/tax completeness becomes warnings, information/ineligibility notices and group-only holds are omitted; structural/financial blockers stay.
- Dependencies/schema assumptions: Final atomic publisher/audit/permit/heads contract and original preflight helpers/hash table. Retains exact-revision/head binding and idempotent old-result replay before validator-generation check.
- Forward compatibility: Forward behavior correction on full prior contract. CREATE OR REPLACE preserves current ownership/ACLs; it is not standalone. v1 helper creation/permissions are still required, even though v1 validation is superseded.
- Local status: final effects verified in the current catalog; **no tracking row
  exists and file-level application/time cannot be proven**. Later replacements
  and intentional renames must be considered; see local status below.

## Verified local migration status

`to_regclass('supabase_migrations.schema_migrations')` returned **NULL**. There is
no migration ledger to list; do not report all files as officially “applied,”
invent timestamps, or use migration repair to manufacture a history. Previous
local tooling deliberately used direct reviewed SQL, with automatic migration
application disabled (`docs/investigations/local-schema-reconciliation-2026-11-13.md`).

Nevertheless, current catalog effects are strong evidence:

- All **34 CMS routines** match the expected final bodies: 27 direct latest source
  bodies, two bodies after reproducing their documented text patches in memory
  (`cms_create_draft`, `cms_save_persona_bundle`), and five intentionally renamed
  reader bodies. This compared function bodies, not mere name presence.
- All 34 are owned by `postgres`; private functions have revoked API execution.
  The 21 public-schema routines include five renamed implementation readers whose
  execution is owner-only. The other 16 entry points have only owner/authenticated
  execution; authorization is enforced through `require_staff`/the guarded call
  chain. SECURITY DEFINER entry points have empty search_path. Local ownership
  is verified; new function ownership on another database depends on the installer
  identity because most CREATE statements do not specify OWNER explicitly.
- Effective access checks found no private-schema USAGE or private-table
  SELECT/INSERT/UPDATE/DELETE for anon, authenticated or service_role. Anon and
  authenticated have neither superuser nor BYPASSRLS nor owner-role membership.
  There were zero outstanding publication permits and deleting markers.
- All **eight** CMS-private tables exist with RLS enabled: `workspaces`, `lineage`,
  `receipts`, `choice_order`, `deleting`, `publications`, `publication_permits`,
  `publication_runtime_contract`. No client/private-schema access is granted.
- All twelve owned public content tables have RLS and enabled `cms_content_guard`;
  `content_versions.cms_version_guard` and audit immutability trigger are enabled.
  The unique edition index is valid/ready and existing edition numbers have no
  duplicates. `version_number` is nonnull smallint; `cms_managed` is nonnull boolean
  default false. Generated income is numeric(12,2), stored as
  `round(median_hourly_wage * hours_per_week, 2)`; fact eligibility is nonnull boolean
  default false. Existing monetary/FK constraints are present. Existing public policies are retained, not replaced by CMS policies.
- All ten recorded publication runtime definition hashes match the **current
  branch-local** functions. This is not a comparison against main's newer runtime.
- The source publisher, price reader and price immutability function introduced on
  main are absent locally. `scenario_edition_prices` exists, but its only local
  user trigger is the CMS content guard; it lacks main's `scenario_edition_price_guard`.
  Local test success therefore does not validate that target combination.

No claim is made about application of any CMS or target migration to another local
instance, teammates' databases, staging or production. Repository presence and
commits are not deployment evidence.

## Content relationships and existing-schema prerequisites

The twelve edition-owned tables are `jobs`, `personas`, `scenarios`, `choices`,
`persona_expenses`, `statistics`, `scenario_statistics`, `cac_support_effects`,
`scenario_library_metadata`, `scenario_fact_copy`, `scenario_bill_links` and
`scenario_edition_prices`. The last table is **edition-owned**, not a shared registry.

Seven UUID identity families receive source-to-draft lineage and remapped links:
jobs, personas, scenarios, choices, expenses, statistics and support effects.
The creator also remaps scenario/persona/job, next-scenario metadata and bill/statistic
relationships; fact composite identities retain their role under the remapped
scenario/version, preserving eligibility/evidence. Generated columns are omitted
from copying. Categories, `cac_services` and `cac_service_facts` are shared references,
not duplicated authoring objects. Runs, responses, financial occurrences, group state
and source-refresh job records are historical/operational data, never draft content.

Important earlier dependencies include the October 27 jobs/generated-income and
published-read RLS migrations; November 3 employment; November 8 bills; November 9
staff authorization, recap fact/library tables, routing, bill links and immutability;
and November 13 staff individual authorization. Existing native/base tables still
require the missing approved foundation described below. CMS migrations add guards
and private operations instead of replacing existing public RLS and content-freeze
policies. Main's price source-refresh migration supplies the otherwise missing
price-table dependency in the combined history.

## Dependency and application order

Within CMS, preserve the inventory order 1–13. The primary chains are:

```text
workspace → choices → facts → persona bundle → job bundle → publication reader
                └→ draft deletion → final version/publication guard
                └→ scenario deletion
persona bundle → unchanged-expense patch + persona deletion
job helper + publication contract → preflight helpers/v1 → atomic publish → v2
```

Do not skip v1 just because v2 replaces its validator: v2 uses its helper functions,
hash storage and access-control setup. The reader wrappers are not independent
alternatives. Each rename deliberately preserves the preceding implementation:

```text
cms_read_draft
  → cms_read_draft_authoring             (jobs)
  → cms_read_draft_persona_content       (personas/expenses)
  → cms_read_draft_scenario_content      (facts)
  → cms_read_draft_choices               (choices/order)
  → cms_read_draft_core                  (workspace/scenarios/categories)
```

For a from-frontier replay, combine target and branch additions in **timestamp
order**, not “all CMS then all main.” The 48 additions after the common ancestor:

```text
MAIN 20261116152935_group_ending_review.sql
MAIN 20261117003427_scenario_source_refresh.sql
MAIN 20261117004053_fix_source_edition_validation.sql
MAIN 20261117011151_schedule_game_data_refresh.sql
CMS  20261117020650_cms_scenario_workspace.sql
MAIN 20261117045816_rentcast_monthly_limit.sql
MAIN 20261117052333_rentcast_zip_cache.sql
MAIN 20261117053718_fixed_tax_credit_copy.sql
MAIN 20261117061147_monthly_carry_forward.sql
MAIN 20261117150000_explorer_statistics.sql
CMS  20261117152243_cms_scenario_choices.sql
CMS  20261117155926_cms_draft_deletion.sql
MAIN 20261117160000_explorer_food_cpi_statistic.sql
CMS  20261117163821_cms_scenario_deletion.sql
MAIN 20261117170000_explorer_electricity_statistic.sql
MAIN 20261117180000_explorer_census_statistics.sql
MAIN 20261117190000_explorer_fulton_evictions_statistic.sql
MAIN 20261117200000_explorer_additional_statistics.sql
CMS  20261117203330_cms_scenario_facts.sql
MAIN 20261117210000_explorer_refresh_token_check.sql
MAIN 20261118000000_six_bill_run_cap.sql
CMS  20261118003605_cms_persona_persistence.sql
MAIN 20261118013343_four_character_group_codes.sql
MAIN 20261118014115_facilitator_group_exit.sql
MAIN 20261118015202_group_job_skill_eligibility.sql
CMS  20261118015750_cms_persona_preserve_expenses.sql
MAIN 20261118020000_starting_balance_overrides.sql
MAIN 20261118022616_group_scheduled_paychecks.sql
MAIN 20261118022817_group_bill_voting.sql
MAIN 20261118030000_bill_descriptions_and_birthday_retirement.sql
MAIN 20261118034238_group_option_prices.sql
MAIN 20261118034905_group_tax_preparation_fee.sql
MAIN 20261118035710_group_upcoming_expenses.sql
MAIN 20261118040000_individual_result_comparisons.sql
CMS  20261118043202_cms_persona_deletion.sql
MAIN 20261118043732_group_member_reconnect.sql
MAIN 20261118050000_group_scenario_facts.sql
MAIN 20261118060000_cac_bill_assistance.sql
MAIN 20261118060606_group_vote_deadline_clock.sql
MAIN 20261118061652_group_results_debrief.sql
MAIN 20261118070000_show_small_end_screen_comparisons.sql
CMS  20261118074410_cms_job_workspace.sql
MAIN 20261118120000_explorer_automatic_publication.sql
MAIN 20261118130000_explorer_education_local_and_us_statistics.sql
CMS  20261118130044_cms_publication_contract.sql
CMS  20261118130349_cms_publication_preflight.sql
CMS  20261118131554_cms_atomic_publication.sql
CMS  20261118185602_cms_minimum_publication.sql
```

Main's `20261117003427_scenario_source_refresh.sql` creates the real edition-price
table **before** the first CMS migration needs it. The same allocator advisory lock
is used by its service-only source publisher and the CMS version guard. Static
inspection finds no duplicate CMS function/table names on the target.

An upgrade of an already up-to-date main database is a **different path**: its 35
additions have already run, then the 13 absent CMS versions run in their own order.
Nine CMS identifiers now precede main's latest migration (`20261118130000`); this must
be planned as an intentional older-version backfill, using a reviewed real ledger
and CLI `--include-all` where needed. Do not renumber committed CMS files to hide it,
mark missing migrations applied, or replay all target files. Actual target database
history remains unknown in this hosted-free audit.

## Legacy source publisher execution trace

### Identity, callers and history

**Verified repository behavior on `origin/main`**, not a claim about deployed code:

| Entry/component | Exact repository evidence | Role |
| --- | --- | --- |
| `public.publish_scenario_source_edition(p_catalog jsonb)` | `20261117003427_scenario_source_refresh.sql`; replacement in `20261117004053_fix_source_edition_validation.sql`; subsequent patches below | SECURITY DEFINER service-role-only database RPC. Receives a resolved catalog; does not fetch external providers itself. |
| `refresh-game-data` | `supabase/functions/refresh-game-data/index.ts`, main lines 1–258; config `[functions.refresh-game-data] verify_jwt=false` | POST Edge Function, protected by `x-refresh-token` hash comparison or service-only Vault verification. Uses runtime service credentials; two live paths call the publisher. No credentials were accessed in this investigation. |
| `refresh-scenario-prices-monthly` | `20261117011151_schedule_game_data_refresh.sql` | pg_cron at `0 6 26 * *` UTC, pg_net POST with `dryRun:false`, a Vault-held token and a hardcoded hosted function URL. Repository installation is verified; actual hosted active state is unknown. |
| `refreshCatalog`, `refreshWages`, Census adapters | `supabase/functions/_shared/game-data.mjs`, `census-facts.mjs` | External retrieval, source validation, financial formulas, carry-forward and fact rendering. |
| Compiled catalog | `integrations/game_data/catalog.mjs`; `tools/build-library-edition.mjs` writes `supabase/functions/_shared/game-data-catalog.json` | Fixed authored library, four named household mappings, source bindings and templates. It is not a live read of CMS-authored scenarios. |
| Manual Census operation | Edge Function `operation:"census-facts"`, lines 89–155 | Retrieves nine Census facts, merges them into the previous source snapshot and can call the same publisher. This path does not use the monthly claim sequence. |
| Authored-copy repair SQL generator | `tools/build-authored-copy-edition.mjs` → `supabase/content/restore-authored-facts.sql` | Writes a SQL file; does not connect itself. Generated SQL calls the publisher with service-role claims, then updates the resulting edition summary. It is another publication-capable operational entry point, not CMS UI. |
| Manual BLS diagnostic workflow | `.github/workflows/bls_oews_sync.yml`, `integrations/bls_oews/*` | Separate Python importer, workflow_dispatch on main. Stages jobs in non-CMS drafts; never approves or publishes. CMS branch explicitly excludes CMS versions and trusts database-allocated numbers. |

`git grep` over main found no frontend/admin service calling this publisher. A user
or operator can invoke the authenticated Edge endpoint manually; absence of a UI
button does not remove its authority. Direct service-role RPC calls remain possible
while its grant remains. Existing source SQL tests also call it.

Git history establishes introduction in commit **`53b510c`**, November 17, 2026,
01:44 -05:00, “Automate monthly game data updates and revise scenario facts.” That
commit adds the Edge Function, compiler/provider modules and source publication,
validation fix, cron, RentCast and carry-forward migrations. Later main commit
**`9e64dea`**, November 17, 19:26 -05:00, “Save latest simulation gameplay and scenario
updates,” changes the refresh workflow and adds gameplay/content evolution. Both
are outside this branch's common ancestor; main has evolved beyond the schema used
by the CMS branch's local verification.

The effective publisher is the initial function plus ordered target patches:

1. `17004053`: fixes JSON alias qualification in catalog validation.
2. `17053718`: changes generated tax response wording.
3. `17061147`: applies refreshed wage records to cloned jobs, preserving flags and
   requirements; PostgreSQL computes weekly gross.
4. `18020000`: validates/applies named starting-balance overrides.
5. `18030000`: retires birthday D052, changing the fixed 51-card check to 50.

The four-persona requirement remains after those patches. This was a fixed-catalog
source refresh before the CMS authoring workflow existed, consistent with that
commit's provider bindings and named household rent/tax settings. It is **not** a
technical minimum of the simulation or a new CMS requirement. The approved CMS
one-persona/two-job contract supersedes it for staff publication. Repository docs
such as `docs/supabase-game-data-setup.md` claim prior hosted runs and installed cron;
those are historical reports, not newly verified hosted facts in this task.

### Newly merged Explorer refresh is a separate system—preserve it

A fresh read-only remote SHA check found main advancing to **`0e42ce1`**, November 18,
14:55 -05:00, PR #22 “Updated Data Exploration based on Real Stats.” The ref was fetched
for Git inspection only; the working tree was not merged. It adds nine migrations:

```text
20261117150000_explorer_statistics.sql
20261117160000_explorer_food_cpi_statistic.sql
20261117170000_explorer_electricity_statistic.sql
20261117180000_explorer_census_statistics.sql
20261117190000_explorer_fulton_evictions_statistic.sql
20261117200000_explorer_additional_statistics.sql
20261117210000_explorer_refresh_token_check.sql
20261118120000_explorer_automatic_publication.sql
20261118130000_explorer_education_local_and_us_statistics.sql
```

`refresh-explorer-statistics/index.ts` → `runExplorerRefresh` → provider adapters →
`record_explorer_observation` writes `explorer_statistics` and
`explorer_statistic_observations`, with separate `explorer_sources/categories` and
published-observation RPCs. The final automatic-publication migration permits first
and subsequent eligible source observations to publish without staff approval.
**It does not write `content_versions` or simulation editions and is not superseded
by CMS edition publication.** It is not the legacy scenario source publisher.

Preserve this independent approved workflow, its public readers, service-role
recording grants and token check. Do not disable every service-role write, all Edge
Functions or shared Census/EIA credentials while retiring the scenario publisher.
The docs describe a separate `refresh-explorer-statistics-monthly` cron job; its
actual installed schedule/revision remains a hosted unknown. Its observed repo
schedule is not installed by the nine SQL files listed above. Check it later by
job metadata, without reading Vault secrets or executing it. All local recovery
rehearsals must isolate **both** refresh workers from production endpoints.

These nine files do not alter CMS routines or edition allocator names, but do change
the current repository migration frontier and frontend/security test scope. If hosted
is only through the earlier main snapshot, they are additional pending target work,
not automatically “already applied.” Their DDL/seed/automatic-observation changes need
their own reviewed manifest and target tests. Several do not contain explicit
BEGIN/COMMIT like the 13 CMS files; verify the pinned runner's transaction behavior
rather than extending the CMS per-file rollback claim to every main file.

### Complete normal monthly path

```text
pg_cron / authorized manual POST
  → refresh-game-data token check (optional Vault verification RPC)
  → read current UTC-month refresh record / same-policy published short-circuit
  → claim_game_data_refresh_for_policy (database claim/retry guard)
  → read newest published version, its source_snapshot, jobs and ZIP cache
  → refreshCatalog(compiled repository catalog, provider env, prior observations)
       → BLS CPI and OEWS wages, EIA electricity, RentCast rents, Census facts
       → validate / retain previous values and original verification dates on outage
       → per-ZIP claim/cache writes limit external requests
  → PATCH game_data_refresh_runs: ready or blocked + resolved result
  → dryRun=true: return ready without edition publication
  → dryRun=false: publish_scenario_source_edition(resolved catalog)
  → PATCH monthly record: published + version ID
```

A dry run is **not read-only**: it claims a refresh, may consume paid/provider quota,
updates caches and persists results. Do not use it as a hosted schema preflight.
`census-status` reports configuration only; it is not evidence of migration state.
Generated repair SQL also updates the returned edition summary; a retry may return
an existing non-CMS published edition, so that tool is not metadata-immutable merely
because it creates no new version. CMS guards still deny service-role changes to
CMS editions. The Census-only live branch and generated repair SQL must be included in retirement
controls, not just the monthly job.

The database publisher obtains advisory lock `(6310,1115)`, validates the fixed
catalog revision/key set and prices, derives edition UUID as `md5(p_catalog::text)`,
and returns an already published matching UUID on retry. It selects the newest
published source by edition number and inserts a **new** version as draft. It then:

| Data | Actual action in the source publisher |
| --- | --- |
| `content_versions` | Insert a new non-CMS draft, then mark that new row published with timestamp. Default `cms_managed=false` after CMS migration. No CMS workspace/revision/audit receipt is created. |
| `scenario_edition_prices` | Insert clothing cost and complete resolved source snapshot for the new version. |
| `jobs` | Copy source rows using deterministic new UUIDs; optional wage patch updates only those new rows by SOC, year, source and sync timestamp. Stored generated weekly gross is omitted. |
| `personas` | Copy source personas with new UUIDs and remapped starting-job IDs; apply approved named starting-balance override. Exactly four rows are required by its final check. |
| `scenarios`, `scenario_library_metadata` | Regenerate from catalog intent/name mappings, not source scenario rows. D005 is scheduled at its builder's day 18; this legacy builder setting is not a new CMS publication requirement. |
| `choices` | Regenerate catalog text, financial effects and direct responses; next-scenario links become NULL. |
| `scenario_fact_copy` | Regenerate catalog copy/source/key/kind with eligibility true and builder/hash evidence. Does not carry forward CMS row eligibility, evidence or reporting periods as authored. |
| `persona_expenses`, `scenario_bill_links` | Regenerate catalog bills with deterministic new identities and links, rather than copying arbitrary CMS expenses. |
| `statistics`, `scenario_statistics`, `cac_support_effects` | Not copied/populated by this builder; their authored relationships are not preserved into the regenerated edition. |
| Shared categories and CAC registries | Categories are looked up by name. No writes to categories, CAC services or CAC service facts; no general statistics import is performed. |
| Refresh receipts/caches | Edge Function/claim RPCs maintain `game_data_refresh_runs`, `rentcast_monthly_zip_cache`; these are operational observations, not gameplay state. |

The RPC is transactional, but the **whole Edge workflow is several HTTP transactions**.
A final receipt PATCH can fail after edition publication committed. A retry with the
same catalog-derived UUID returns that edition; the operational record may still be
blocked/ready. Monthly caches and the Census/manual paths have different retry scopes.
There is no CMS exact-saved-revision/reviewed-head binding. A source head can change
between Edge reads/provider work and the RPC's later source selection.

### What can actually interfere with CMS

It cannot take an arbitrary target version ID or UPDATE existing CMS scenario rows.
The source RPC changes neither old edition numbers nor old published payload rows;
new jobs/personas/scenarios get new identities. Existing active games remain pinned.
Before CMS, its max+1 insertion is protected by the same advisory lock. After CMS,
`cms_version_guard` supplies the shared allocator for all version INSERTs, overriding
requested numbers, and the unique index prevents duplicate allocation. No renumbering
of historical editions is required.

However, it selects a CMS publication as **source** without excluding it. Because
its newly generated edition is non-CMS, the CMS content/lifecycle guards do not
require staff/preflight/permit for that new edition. If it passes its fixed checks,
it can publish a higher-number edition that becomes the individual default (and
usually the group default) for new starts, sidelines CMS-authored content and overtakes open CMS drafts. It does **not**
physically overwrite the historical CMS edition. A one-persona or newly expanded
household catalog instead fails its exact-four requirement and rolls back, breaking
the refresh workflow rather than corrupting that source.

There is also a **code-based concurrency risk, not reproduced against hosted or
local data in this task**: the legacy RPC timestamps publication with `now()`
(transaction start), while CMS uses `clock_timestamp()` after validation. A legacy
transaction that starts while waiting for CMS's shared advisory lock can later
allocate the higher edition number but publish with an earlier timestamp. Individual
highest-number and group latest-timestamp selectors can then disagree. Shared locking
prevents number collisions; it does not by itself establish the CMS publication-head
contract. Include this ordering race in the integration tests, or eliminate it by
fencing legacy publication as recommended. Do not change gameplay selectors here.

Also, CMS saves edit actual relational content; they do not rewrite the legacy
`source_snapshot.cards` to match every scenario/fact/expense edit. Copying that snapshot
into a CMS draft does not make the old builder CMS-aware. Provider carry-forward
can therefore reuse stale compiled copy even when the relational CMS content changed.
The loss applies to fresh regenerated defaults, not to pinned historical records.

## Recommended publisher integration strategy

**Choose D: separate importing from publication; retire the legacy regeneration RPC
as an externally callable publisher after a controlled transition.** CMS remains the
authoritative staff authoring/publication path. Do not adapt maintenance to bypass
`require_staff` or synthesize a CMS publication permit, reviewer identity or approval.

Preserve provider fetching, validation, wage calculations, carry-forward timestamps,
RentCast quota/cache and operational diagnostics. Keep the edition-price table,
reader/freeze trigger and Last updated reads because gameplay/history use them.
The manual BLS diagnostic importer also remains useful, but its job-only non-CMS
drafts are not complete CMS workspaces and cannot be published through the CMS by
simply flipping a flag. Do not delete it or auto-import it into a staff draft.

Concrete **future, separately authorized** integration steps:

1. Pause every automatic publication trigger and drain in-flight source refreshes
   before any CMS rollout. Guard the RPC at the database boundary, not just cron:
   a reviewed forward integration migration must revoke all client/maintenance
   execution of `publish_scenario_source_edition(jsonb)` (check effective inherited
   grants too), retaining only trusted owner access for history/controlled recovery.
   Alternatively a reviewed explicit retirement guard can fail calls; no such guard
   or revoke is implemented by this document. Old live Edge calls must fail safely.
   Review direct maintenance DML too: the current version guard still allows non-CMS
   publication. A forward guard/privilege contract must prevent API/maintenance
   publication outside the protected CMS path, rather than trusting a voluntary
   cms_managed flag. Trusted installation/recovery permissions must stay explicit;
   this is not permission to weaken historical or CMS guards.
2. Disable the exact monthly publication job by verified job ID/name in the approved
   cutover, retain its schedule definition for recovery, and block manual Census/repair
   publication paths. Pause the diagnostic workflow during DDL too. Do not merely
   change an old cron migration, a client dryRun default, or a comment.
3. Replace the worker's live publication branch with **import-only staging**, preserving
   observation and quota records without changing published/default editions. Mark
   candidates ready/blocked with the observed source version and provider timestamps;
   do not report published or invoke the old RPC. Existing published receipt history
   stays intact. Required schema/worker changes need their own approved contract,
   migration and deployment; a new full CMS editor is not implied.
4. A staff member explicitly selects/creates a CMS draft, reviews candidate changes
   and applies only approved mappings via protected operations with the current draft
   revision. Wages can map to approved job fields, but generated income, persona job
   assignments, statistics, arbitrary fact text and eligibility/evidence are not
   silently changed. There is no automatic statistic-to-text binding. Price/bill
   mappings lacking an approved CMS operation remain staged for later design.
5. Publish through ordinary whole-edition CMS preflight and exact revision/head-bound
   `cms_publish_draft`. Resume source collection only after import-only behavior is
   verified. Until then preserve manual source diagnostics without live publication.

This uses CMS strengths without throwing away the source adapters. A (unchanged with
CMS source excluded) is insufficient: a newer non-CMS source edition can still
supersede CMS as the default. B (automatically publishing through CMS) would need
unapproved maintenance authority and saved-content change policy. C (delete everything)
would remove needed data collection, cache/freshness and price-reader functionality.
Retain historical migration files because later migrations patch the publisher's exact
body. Retirement belongs in a **new forward change after the old patch chain**, not
file deletion or renumbering. The 13 CMS migrations alone do not enforce this strategy.

This recommendation changes the earlier routine automatic-publication workflow in
favor of the user's current explicit CMS-authority requirement. The actual import-only
implementation, observation-to-draft mapping and deployment gate still need separate
authorization. No publisher, importer, cron or grant was changed in this task.

## Conflicts and risks requiring review

### 1. Empty baseline prevents a true clean repository replay

`20261012023034_initial_schema.sql` is zero bytes. The subsequent jobs migration
references base application tables such as `content_versions`/`personas` not created
by an earlier migration. Categories, staff/CAC registries and other legacy structures
also rely on reviewed external/local reconstruction history. See
`docs/investigations/local-schema-reconciliation-2026-11-13.md`, `docs/local-supabase-verification.md`,
`docs/admin-panel-followups.md` and `tools/reconstruct_local_schema.py`.

Therefore **80 files in order are not a reproducible application installation from
an empty native Supabase database**. A correct, approved baseline/frontier artifact
and migration-history reconciliation are required. A schema export of the latest
application is not a historical foundation that can safely precede every old DDL.
Do not reconstruct/rewrite history or reset this database to conceal the gap.

### 2. Local price compatibility collides with target's real DDL

`tools/local_sql/cms_price_compatibility.sql` created the empty price-table shape in
the old local fixture. Main's source-refresh migration uses unguarded CREATE TABLE
for that same table and adds its reader/freeze trigger. Applying it to the current
local database would fail with an existing-table conflict; skipping it would omit
other real source-refresh objects. No DROP, fake tracking entry, CREATE IF NOT EXISTS
patch, or silent skip was performed/recommended. Rehearse the proper main baseline
in a separate local instance, or obtain authorization for a reviewed one-off local
reconciliation preserving prices and all dependencies. The compatibility file must
never become a normal migration.

### 3. Definition patches and runtime snapshots are order-sensitive

The draft-deletion guard patch, untouched-expense UPDATE patch and atomic publisher's
draft-source/return patches check literal anchors in installed definitions. Target
SQL also uses guarded pg_get_functiondef replacements on employment, source publisher,
group state/control and bill initialization. A matching signature does not prove a
matching body. Most CMS creates/renames are one-time, not idempotent recovery steps.
All files are transactional; resume from verified ledger/object state after failure,
not by rerunning the whole directory.

Chronological clean replay and main-first/CMS-later upgrade should capture main's
new individual functions before preflight records their hashes. Installing CMS on
the old branch first and main patches later instead changes stored hashes and can
trigger `PUB-MANDATORY-UNPROVEN`. Do not update hashes simply to suppress a blocker;
review target semantics and recreate/advance the runtime contract only through an
authorized forward change. Hash equality proves body identity, not semantic coverage.

### 4. Source publication now exists on main and needs a CMS contract

Earlier branch investigation correctly found no executable source publisher **on
that branch**. Main adds `publish_scenario_source_edition(jsonb)` plus later fixes,
monthly wages, balance overrides and birthday retirement. The final target path
constructs a new non-CMS edition, copies jobs/personas, regenerates a fixed **50-card**
catalog and bills, and requires **exactly four personas** and two startable jobs.
It is service-role-only, transactionally published and uses lock `(6310,1115)`;
it does not publish an arbitrary CMS workspace or consume CMS publication permits.

Static coexistence with the CMS allocator is plausible, but is not runtime-verified.
It selects the newest published edition, which may now be CMS-authored. A valid
one-persona CMS edition would fail its four-persona requirement, rolling back the
monthly refresh. Regenerated scenarios/bills do not carry forward arbitrary CMS
scenario/choice/fact/expense authoring or private choice order. Main-source publisher
retries use their catalog-derived ID, unlike CMS actor-bound publication receipts.

Resolve how routine source refresh should preserve CMS-authored canonical content
before enabling that combined workflow. This is an integration/product decision,
not grounds for reinstating four-persona/50-card CMS publication blockers, editing
historical editions or weakening staff isolation. BLS staging's CMS exclusion changes
on this branch must also survive merge; main did not change those importer files.

### 5. Target financial/group evolution invalidates branch-only assumptions

Main adds `capped_bill_schedule` and patches `initialize_fresh_bill_schedule` to at
most six occurrences. CMS `publication_route` still excludes days using **all**
authored expense definitions, so it can misclassify optional scenario reachability
on the merged runtime. Review validator scheduling assumptions against the capped
occurrence logic, while preserving the approved minimum and existing collision guard.

Main also adds group eligibility, edition prices, scheduled paychecks, bill voting,
CAC bills/facts and result/debrief changes. Earlier branch evidence about no group
paychecks/bill settlement and the $153/$40 fixture is **not proof of those failures
on current main**. The publication API helper still asserts the old group outcomes
and needs integration review, not automatic gameplay changes to satisfy it.
The 30-day group schedule requirement remains in `build_bill_calendar`; keep it
separate from canonical minimum publication. Re-run both modes after integration.

### 6. New private gameplay dependencies need regression coverage

Main's `group_private.bill_occurrences.expense_id` references persona expense
identities. CMS deletion operations inspect inbound FKs across schemas and should
block that reference; verify explicitly. Preflight's FK enumeration currently
filters `connamespace='public'`, so it does not directly traverse this private-schema
FK. Normal group version/history references provide additional protection, but are
not evidence that every unexpected private cross-edition relationship is inspected.
Review this gap before claiming complete merged dependency validation. Do not copy
private gameplay state as edition-owned authoring content.

### 7. Maintenance cron must not contact hosted endpoints during local rehearsal

Main's `20261117011151_schedule_game_data_refresh.sql` enables pg_cron/pg_net, creates
a local Vault token and registers a monthly HTTP request to a **hardcoded hosted
Edge Function URL**. Do not execute that job or dump tokens. A clean combined replay
must disable job launching **before** this migration and run with outbound network
blocked. Native extension/Vault availability is another clean-instance prerequisite.
Locally pg_cron/pg_net are not installed as extensions, while the preloaded
`cron.launch_active_jobs` setting is currently **on**; this audit did not change it.
The root config enables migrations/seeding; blind root `supabase start`/reset/push
is not the established safe verification startup.

## Local-only SQL and startup separation

| Artifact | Role and disposition |
| --- | --- |
| `tools/local_sql/cms_price_compatibility.sql` | Old fixture price-table shim; no source-publisher/price-freeze installation. Not a migration or routine prerequisite on correct main schema. |
| `tools/local_sql/scenario_compatibility.sql` | Local categories/persona FK compatibility for an older export; refuses reapplication if categories exist. Never add to routine startup. |
| `tools/local_sql/reviewed_staff_content.sql` | Old fixture empty CAC registry tables and catalog-name reconciliation. Not a new CMS schema baseline. |
| `tools/local_sql/scenario_submission.sql`, `scenario_progression.sql` | Historical local verification installers; not replacements for merged migration history. |
| `tools/local_sql/day4_fixture.sql`, `days5_7_fixture.sql`, `bills_fixture.sql` | Synthetic verification content, not authoritative content or startup seeds. |
| `tools/reconstruct_local_schema.py`, `install_scenario_submission.py`, `install_scenario_progression.py`, `install_bills_local.py` | Explicit historical local provisioning/reconciliation tools, not a normal merge/install path. |

Verified by code/search: `tools/local_supabase.py start` uses its fixed isolated
/tmp config with migrations and seeds **disabled**, and refuses a copied migration
folder/seed or linked-project setup. It does not execute these compatibility files.
Frontend npm scripts and CI frontend checks do not invoke them. The only repository
reference to the CMS price shim is its historical Stage 1 documentation. Thus no
compatibility SQL is wired into routine startup. This does **not** establish that a
fresh application schema can be installed without an approved baseline. Do not
modify `docs/Local-Database-Manual-Testing-Guide.md` or add one-time DDL to its stack.

## Consolidation recommendation

**Keep all 13 CMS migrations separate for this merge audit.** Superseding function
bodies are intentional forward evolution, not duplicate migration files. The v1→v2
preflight replacement is normal history; v1 still installs required helpers and
permissions. Read aliases, exact text patches, expense preservation and publication
permit upgrades make selective deletion/squashing particularly easy to get wrong.
Consolidation would not fix the missing baseline, price shim, target integration or
unknown migration-history state.

A rollup is only a future option after affirmative proof that none of the 13 versions
is recorded/applied in **every** maintained environment, explicit team authorization,
a reviewed merged target, and catalog/behavior equivalence tests for both sequences.
Local ledger absence is not such proof. Do not use squash/repair, delete old files,
renumber versions, or amend committed historical SQL in this task. Prefer separately
reviewed forward integration fixes for genuine merged-schema issues.

## Verification proposal — commands, not execution authorization

Only read-only audit commands were run above. Commands below are a proposed later
rehearsal requiring review; some deliberately write disposable fixtures or schemas.
No reset, migration application or consolidation was performed in this task.

### A. Freeze refs, artifact hashes and manifests

From repository root (read-only commands):

```bash
git status --short
git ls-remote origin refs/heads/main
git merge-base HEAD origin/main
git diff --name-status "$(git merge-base HEAD origin/main)" HEAD -- supabase/migrations
git diff --name-status "$(git merge-base HEAD origin/main)" origin/main -- supabase/migrations
sha256sum supabase/migrations/*cms*.sql
```

Record actual target DB ledger/catalog later only through separately authorized
access or supplied artifacts. Do not equate these Git manifests to a database ledger.

### B. Two distinct clean-instance rehearsals

Use **separate disposable local VMs/CI workers**, with the same fixed project/container
names/ports expected by the existing harnesses. Never reset/reuse the current manual
testing database as the clean instance. Both workers must have outbound egress denied,
no hosted link/credentials, native local Auth, PostgreSQL 17 and required extensions.
Node 24, frontend dependencies and Python dependencies (including the importer
requirements and pytest) must be pre-provisioned before the offline replay phase.
No temporary compatibility SQL is part of either migration sequence.

1. **Full replay:** prerequisite is an approved missing-foundation/frontier artifact
   and reference seed, with a precise history boundary. Install the foundation and
   apply every later migration exactly once in union timestamp order (80 total only
   if the approved frontier precedes all repository files). This is presently
   **blocked by the missing reproducible foundation**. Do not call a latest-schema
   dump followed by 80 old files a valid clean replay.
2. **Main upgrade:** restore an approved, sanitized pre-CMS main schema/reference
   baseline and its genuine ledger to another empty local instance, then apply only
   the 13 missing CMS migrations. This tests intentional backfill separately from
   chronological replay. The artifact must identify which target migrations it
   already includes; it must exclude participant/Auth data, secrets and active jobs.

Example **after artifacts and instance are approved**, not a ready-to-run baseline
installer. Required paths must point to reviewed local-only SQL:

```bash
export PATH="$HOME/.nvm/versions/node/v24.22.1/bin:$PATH"
python3 tools/local_supabase.py start
export CMS_AUDIT_BASELINE_SQL=/absolute/path/to/reviewed-baseline.sql
export CMS_AUDIT_REFERENCE_SQL=/absolute/path/to/reviewed-local-reference-seed.sql
export CMS_AUDIT_MANIFEST=/absolute/path/to/reviewed-pending-migrations.txt

# Before importing/applying target cron DDL: server-wide job launching must be off.
# If this setting is absent, stop and provision the approved cron-capable image.
docker --host unix:///var/run/docker.sock exec -i supabase_db_team6310-phase2-verification \
  psql -U postgres -X -v ON_ERROR_STOP=1 -c "ALTER SYSTEM SET cron.launch_active_jobs='off'" \
  -c 'SELECT pg_reload_conf()' -c "SHOW cron.launch_active_jobs"

# Baseline is reviewed to exclude CREATE/ALTER SYSTEM, hosted credentials and jobs.
docker --host unix:///var/run/docker.sock exec -i supabase_db_team6310-phase2-verification \
  psql -U postgres -X -v ON_ERROR_STOP=1 < "$CMS_AUDIT_BASELINE_SQL"

# Inspect ledger after restore; compare to the exact expected baseline frontier.
docker --host unix:///var/run/docker.sock exec -i supabase_db_team6310-phase2-verification \
  psql -U postgres -X -v ON_ERROR_STOP=1 \
  -c "SELECT to_regclass('supabase_migrations.schema_migrations')"
```

For a properly configured **disposable** merged worktree with a genuine baseline
ledger and migration application explicitly enabled for the rehearsal, the installed
CLI help confirms these local-only options (do not use defaults or `--linked`):

```bash
./frontend/node_modules/.bin/supabase migration list --local --workdir /absolute/path/to/approved-audit-worktree
./frontend/node_modules/.bin/supabase db push --local --skip-vault --dry-run --include-all --workdir /absolute/path/to/approved-audit-worktree
./frontend/node_modules/.bin/supabase migration up --local --include-all --workdir /absolute/path/to/approved-audit-worktree
./frontend/node_modules/.bin/supabase migration list --local --workdir /absolute/path/to/approved-audit-worktree
```

The established fixed verification wrapper intentionally disables migrations and has
no copied migration directory: **these CLI apply commands are not for that wrapper
or the current untracked database**. Create the reviewed audit worktree config and
confirm its project/ports/ledger first. Dry-run must list exactly the approved pending
manifest, with no extra legacy replays. If a direct psql rehearsal is selected instead,
use the reviewed manifest, stop at the first error, and explicitly record that this
does not exercise the CLI ledger. Do not fabricate historical application records.

### C. Capture actual security/catalog state before and after

Run local SQL as one read-only transaction. Store results privately; no secret tables:

```sql
BEGIN READ ONLY;
SELECT to_regclass('supabase_migrations.schema_migrations');
-- psql conditional execution also works when no ledger exists:
SELECT CASE WHEN to_regclass('supabase_migrations.schema_migrations') IS NULL
  THEN 'SELECT ''No migration tracking table'' AS tracking_status'
  ELSE 'SELECT version,name FROM supabase_migrations.schema_migrations ORDER BY version'
END \gexec
SELECT n.nspname, c.relname, pg_get_userbyid(c.relowner) AS owner,
       c.relrowsecurity, c.relforcerowsecurity, c.relacl
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname IN ('public','cms_private','group_private') AND c.relkind='r'
ORDER BY 1,2;
SELECT p.oid::regprocedure, pg_get_userbyid(p.proowner), p.prosecdef,
       p.proconfig, p.proacl, md5(pg_get_functiondef(p.oid))
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='cms_private' OR n.nspname='public' AND p.proname LIKE 'cms_%'
ORDER BY 1;
SELECT * FROM pg_policies WHERE schemaname IN ('public','cms_private','group_private');
SELECT tgrelid::regclass, tgname, tgenabled, pg_get_triggerdef(oid)
FROM pg_trigger WHERE NOT tgisinternal
ORDER BY 1,2;
SELECT conrelid::regclass, conname, pg_get_constraintdef(oid)
FROM pg_constraint WHERE connamespace IN ('public'::regnamespace,'cms_private'::regnamespace,'group_private'::regnamespace)
ORDER BY 1,2;
SELECT signature, definition_hash,
       md5(pg_get_functiondef(to_regprocedure(signature))) AS installed_hash
FROM cms_private.publication_runtime_contract ORDER BY signature;
ROLLBACK;
```

Also compare full function bodies (including the two patches and five aliases),
active role/table/column privileges, allocator uniqueness, generated columns, all
12 content guards, price/library/job/bill guards, audit immutability and empty
permit/deleting state. No client role may have private-schema/table access or
execution on renamed readers. Required entry points must be active-staff-only;
anonymous, nonstaff, revoked staff and maintenance denials need API tests.

Optional local advisors, after confirming the audit instance config:

```bash
./frontend/node_modules/.bin/supabase db advisors --local --type all --level info --workdir /absolute/path/to/approved-audit-worktree
```

### D. Reuse genuine SQL/API/concurrency/browser suites

First install the approved local reference categories/registries, provision a local
staff identity and create a disposable published fixture. Never import live content
or participant data just to make a test pass:

```bash
docker --host unix:///var/run/docker.sock exec -i supabase_db_team6310-phase2-verification \
  psql -U postgres -X -v ON_ERROR_STOP=1 < "$CMS_AUDIT_REFERENCE_SQL"
python3 tools/provision_local_staff.py
docker --host unix:///var/run/docker.sock exec -i supabase_db_team6310-phase2-verification \
  psql -U postgres -X -v ON_ERROR_STOP=1 \
  -f /dev/stdin -c 'SELECT pg_temp.publication_source()' \
  < supabase/tests/fixtures/cms-publication-source.sql

python3 tools/run_cms_sql_local.py
python3 tools/test_cms_personas_local_api.py
python3 tools/test_cms_jobs_local_api.py
python3 tools/test_cms_publication_local_api.py
python3 -m pytest integrations/bls_oews/tests -q
```

The SQL runner covers all twelve current `cms-*.sql` suites: workspace, choices,
facts, draft/scenario/persona deletion, personas, jobs, publication contract,
preflight, minimum and atomic publication. The three API suites include actual Auth,
shared revision races, duplicate retries, cross-edition denial, historical/source
fingerprints and competing edition allocation/publication. Do **not** use
`tools/test_cms_concurrency.py` on a manual workspace: it selects an existing workspace
and commits a revision update. The disposable API suites cover those races safely.

Current publication API expectations must first be reviewed against merged group
payday/bill semantics; a failure is evidence to investigate, not permission to change
gameplay. Add target-specific regressions for: real source publisher using a CMS source
with 1/4/new personas; metadata/expense/price-copy preservation; price immutable and
maintenance role boundaries; capped-bill/validator consistency; private bill FK history
and deletion; concurrent CMS and maintenance allocation/publication and timestamp/head ordering; source-refresh
rollback/retries; and stale review caused by maintenance publishing a new head.

```bash
python3 tools/local_supabase.py frontend-env
export CMS_BROWSER_FIXTURE="$(python3 tools/staff_browser_fixture.py create)"
export LOCAL_CHROMIUM_PATH=/usr/bin/chromium
(cd frontend && npm run format:check && npm run lint && npm run typecheck && npm test && npm run build)
(cd frontend && npx playwright test --config=playwright.local.config.ts \
  cms.spec.ts cms-personas.spec.ts cms-expenses.spec.ts cms-jobs.spec.ts cms-publication.spec.ts)
python3 tools/staff_browser_fixture.py cleanup "$CMS_BROWSER_FIXTURE"
```

Retain only private fixture credentials and register cleanup even on failure in the
actual harness. Re-run relevant target gameplay suites with their own fixtures too;
the older unfiltered branch browser suite is not a substitute for merged-runtime
coverage. Before/after fingerprints must preserve original content/Auth/gameplay,
all guards/ACLs and published history. Test cleanup must not modify existing manual
workspaces or historical editions.

## Migration safety review for all 13 files

This separates **DDL executed during installation** from DML merely declared inside
an RPC. None of the 13 migrations calls a delete/save/publish RPC on existing
application content, removes a public table/column, renumbers editions, changes wage
formulas or backfills historical gameplay. All use explicit BEGIN/COMMIT. This is
not one transaction covering the whole 13-file release.

| Migration (full filename in inventory) | Installation effects and rollout risk | Mitigation / recovery boundary |
| --- | --- | --- |
| `17020650` workspace | ALTER shared `content_versions` with nonnull false default; non-concurrent unique index over existing numbers; private table/FK creation; triggers on 12 content tables; shared edition INSERT behavior changes. ACCESS EXCLUSIVE for column DDL, index scan/write blocking and referenced-table locks. | Verify exact columns/types, uniqueness, capacity and ownership first. On modern PostgreSQL a constant false default normally avoids heap rewrite, but still requires a strong lock; verify hosted version and representative timing. Pause content/edition writers, bound lock waits, measure index build time. It cannot simply be changed to CONCURRENTLY inside its transaction. If unacceptable, stop for a separately approved release design; do not pre-create the same index and then run unmodified CREATE. |
| `17152243` choices | Private table with FK to choices; reader rename and new wrappers/grants. No choice backfill; existing read order falls back to IDs. | No CMS frontend traffic before complete installation. Verify expected reader signature/alias absence; transaction failure restores prior names/grants. |
| `17155926` draft deletion | Adds private marker table and patches existing guard text; declares broad locked deletion RPC, but does not execute deletion. | Match literal anchor before rollout and verify guard permissions afterwards. Do not skip because a later guard replacement exists; later code still uses its private marker. |
| `17163821` scenario deletion | Declares delete RPC, inbound-FK inspection/locks and receipts; no scenario deletion at install. | Verify all dependencies, including new private-schema bill references. Broad runtime lock footprint is a future staff-operation consideration, not a migration data purge. |
| `17203330` facts | Reader rename/new save function/grants; no fact-table DDL or text/eligibility/evidence backfill. | Verify exact existing fact row shape and constraints; no reviewer or attestation changes. Preserve rename chain. |
| `18003605` persona persistence | Creates reader/helper/bundle function, not persona/expense tables; no monetary or schedule data update at install. | Verify legacy null handling, expense guard dependencies, group history fields and no job/income write surface. |
| `18015750` preservation | Executes a guarded replacement of persona function definition to avoid unchanged expense UPDATEs. | Exact signature/anchor required; fail on drift. This does not run an UPDATE of historical expenses or change their defaults. |
| `18043202` persona deletion | Creates protected delete function only. | Keep staff/revision/history checks and all-schemas FK locking. Verify blocked linked scenario/recap/private bill deletions. |
| `18074410` jobs | Renames reader; creates save/delete/history routines and grants; does not ALTER jobs or generated income. | Verify stored generated column and immutable published-job trigger, row type and JSON/FK history fields. No active job migration or reassignment. |
| `18130044` publication contract | Reads target catalog assertions, creates two private tables/FKs and audit trigger. No current edition status change. | Fail on missing signatures/guards or wrong type/index. Verify installer is intended trusted owner; new routines default to creator ownership unless explicitly specified. |
| `18130349` preflight | Creates private runtime-contract table, inserts up to ten definition hashes with ON CONFLICT DO NOTHING, creates/replaces helpers/preflight and grants. | This private hash insertion is the only substantive data initialization beyond the false CMS flag default. Do not treat a name/hash snapshot as semantic compatibility; target code and helpers must be reviewed. Existing hash rows are not silently refreshed. |
| `18131554` atomic publication | Replaces version guard and draft/list functions, patches creator, renames final reader, installs publisher/recovery/history APIs and ACLs. Does not publish existing editions or create drafts at install. | Verify text anchors, marker/permit tables and API permissions. A brief v1 contract exists until v2; keep CMS callers disabled for the entire batch. Broader locks in publisher code occur when later invoked, not during DDL. |
| `18185602` minimum v2 | Replaces rule/preflight/publisher bodies; old validator reviews become stale, completed retry receipts still replay. No content repair or publication transition. | Apply only after the complete chain; run full saved-edition minimum and integrity tests. Do not expose staff authoring until the final v2 contract and integration safety gates are verified. |

CREATE FUNCTION and ALTER FUNCTION also require catalog locks; concurrent calls can
retain earlier execution state. Do not rely on partial rollout being a usable API.
Existing published-read RLS is preserved; private RLS and explicit function revokes
must be checked against **effective privileges and inherited/default grants**, not
just text GRANT lines. The shared guard is the principal behavior change for legacy
edition writers and must be exercised with the actual target source/staging code.

Before rollout, measure relation sizes and index timing on a protected target-shaped
clone and inspect long transactions/blockers. Pick a tested low-traffic maintenance
window, pause new starts/content writers as appropriate, and preserve active run data.
Use bounded lock/statement timeouts on the **actual migration connection**. A SET in
a separate SQL-editor connection does not configure the CLI connection. Verify the
chosen connection options in rehearsal; do not terminate player sessions or disable
triggers to force success. A failed timeout is a stop/retry-after-inspection event,
not permission to weaken a guard. No guaranteed duration or zero-downtime claim is
possible without hosted workload/size evidence.

## Hosted schema and history preflight

**Not performed. Future read-only access needs separate authorization.** A hosted
URL, service key, CLI link or credentials were not read in this task. The local
PostgreSQL 17.11 evidence was rechecked: no ledger, 34 CMS routines, all 10 runtime
hashes matching, valid unique edition index, zero publication permits; legacy source
publisher and price reader absent. This is not hosted compatibility evidence.

Collect the following into a private signed/hashed release evidence bundle:

| Check | Required evidence / stop condition |
| --- | --- |
| Identity and version | Operator verifies project ref, environment, PostgreSQL version, intended installer role and TLS target. Localhost or a teammate's linked ref is not production identity. No credentials in logs or Git. |
| Actual ledger | Presence/columns/content of `supabase_migrations.schema_migrations`; every version/name and available statements compared with the frozen artifact and any recorded checksums. Missing ledger is a NO-GO for automatic push. A version match alone is not a checksum of its current installed effects. |
| Repository vs target | Freeze all main/CMS files plus separately approved integration migrations. Determine genuinely missing versions, remote-only history and scripts applied outside history. The previously documented staff/history discrepancies require explicit reconciliation, not assumed resolution. |
| Public foundation | All 12 owned tables plus categories, CAC registries, staff/Auth objects, playthrough/response/bill/group tables and target private bill relations; column types/nullability/defaults, generated/identity flags and supported FK shapes. Compare against a reviewed target catalog, not only object counts. |
| Prices | `scenario_edition_prices`: UUID version PK/FK, numeric clothing cost with positive/bounded/exact-cents CHECK, nonnull JSONB source snapshot; RLS/ACL, reader signatures and enabled immutability trigger. No local price shim in the rollout. Missing table on a supposedly fully migrated main target is drift. |
| Editions | Nonnull smallint number, duplicates/nulls, unique-index name collisions, max/capacity, status/timestamp consistency, future publication timestamps and both selector heads. Existing published values must not be repaired/renumbered as part of install. No implicit promotion or archive. |
| Allocators/writers | Full bodies and owners of source publisher, current version guards/other version triggers, all publisher/staging callers and advisory-lock usage. Confirm all future INSERT paths use the shared allocator once CMS is installed; no competing unique-index/trigger name. |
| CMS collisions | `cms_private`, all eight private tables, any `cms_*` routines/read aliases, `cms_managed` column or true data, receipt/audit/lineage/permit rows. Any unexpected pre-existing CMS object means partial/pre-existing installation; do not run fresh CREATE statements blindly. |
| Functions/anchors | Exact signatures/bodies/owners/SECURITY DEFINER/search_path of require-staff, employment/progression/recaps, bill guards/initializer, group routines and the four patched CMS function bodies. Every text replacement anchor must be demonstrably the expected predecessor. |
| Ownership and roles | Tables/function owners, installer membership/BYPASSRLS, role inheritance, schema USAGE, table/column grants, EXECUTE and default privileges. Do not grant blanket owner/maintenance access to solve a mismatch. |
| RLS/policies | All relevant enable/force flags and policy expressions/roles. CMS private schemas/tables inaccessible to clients; old published-content visibility retained; anonymous Auth remains unchanged. |
| Triggers/constraints | Definitions/enabled state, generated wage formula, published/library/job/price/bill freezes, schedule checks, composite and inbound FKs across public **and private** schemas, not-valid constraints and disabled triggers. New private bill links must be included in testing. |
| Worker state | Actual deployed Edge revision, cron job ID/name/active flag and known callers, monthly running/ready receipts and pending requests. Inspect status metadata only; no Vault decrypted secrets, credential values or raw secret-bearing request headers. |
| Workload/recovery | Relation sizes, blocking sessions/long transactions, backup/PITR availability and successful isolated restore drill. Abort if the maintenance window cannot accommodate locks. |

Sample **future hosted read-only** SQL, executed only by the authorized operator
through a reviewed connection service. It does not authorize connecting now:

```sql
BEGIN READ ONLY;
SELECT current_database(), current_user, current_setting('server_version');
SELECT to_regclass('supabase_migrations.schema_migrations');
-- After table/column presence is verified; otherwise stop:
SELECT version,name FROM supabase_migrations.schema_migrations ORDER BY version;
SELECT column_name,data_type,udt_name,is_nullable,column_default,is_generated
FROM information_schema.columns
WHERE table_schema='public' AND table_name IN
 ('content_versions','scenario_edition_prices','jobs','personas','persona_expenses',
  'scenarios','choices','scenario_fact_copy') ORDER BY table_name,ordinal_position;
SELECT version_number,count(*) FROM public.content_versions
GROUP BY version_number HAVING count(*)>1;
SELECT count(*) FILTER(WHERE version_number IS NULL) AS null_numbers,
       max(version_number) AS max_number FROM public.content_versions;
SELECT n.nspname,c.relname,pg_get_userbyid(c.relowner),c.relrowsecurity,
       c.relforcerowsecurity,c.relacl
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname IN ('public','cms_private','group_private') AND c.relkind='r';
SELECT p.oid::regprocedure,pg_get_userbyid(p.proowner),p.prosecdef,p.proconfig,p.proacl
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname IN ('cms_private','group_private') OR n.nspname='public' AND
 (p.proname LIKE 'cms_%' OR p.proname IN ('publish_scenario_source_edition',
 'submit_employment_action','manage_scheduled_scenario_progression',
 'initialize_fresh_bill_schedule','guard_bill_publication','edition_clothing_cost'));
SELECT * FROM pg_policies WHERE schemaname IN ('public','cms_private','group_private');
SELECT tgrelid::regclass,tgname,tgenabled,pg_get_triggerdef(oid)
FROM pg_trigger WHERE NOT tgisinternal;
SELECT conrelid::regclass,conname,convalidated,pg_get_constraintdef(oid)
FROM pg_constraint WHERE connamespace IN
 (SELECT oid FROM pg_namespace WHERE nspname IN ('public','cms_private','group_private'));
SELECT schemaname,tablename,indexname,indexdef FROM pg_indexes
WHERE schemaname IN ('public','cms_private','group_private');
ROLLBACK;
```

Export allowlisted function definitions separately for body/anchor comparison after
verifying names exist, for example `pg_get_functiondef(to_regprocedure(...))`. A
signature that resolves to NULL is a missing prerequisite, not a reason to improvise.
Check cron with only `SELECT jobid,jobname,schedule,active FROM cron.job` if available;
never SELECT command text containing decrypted or embedded tokens. Native/private
operational schemas may require an authorized DBA. Store fingerprints of each
published edition's table rows/relationships, original version metadata, active-run
pins and existing state for postflight comparison; adding `cms_managed=false` is the
expected new metadata field, not a change to their authored content.

## Already-migrated-main hosted upgrade runbook

This is a **conditional future procedure**, not a request to run it now. It applies
only when evidence proves the actual hosted database has the reviewed main schema
and real applied-history entries. Having merged main in Git is not that proof.

### Original eight backfills, and the ninth added by current main

The previous audit used main `240bd43` with latest migration `20261118070000`.
These are its original eight CMS backfills, all still required if absent from the
hosted ledger:

| Older identifier | What it actually installs |
| --- | --- |
| `20261117020650` | CMS namespace, draft/revision/lineage/receipts, edition flag/unique allocator/guards and scenario core RPCs. |
| `20261117152243` | Choice order, atomic scenario/choice/schedule bundle and reader chain. |
| `20261117155926` | Protected whole-draft deletion marker/guard/RPC. |
| `20261117163821` | Protected scenario/dependent-content deletion. |
| `20261117203330` | Scenario fact read/save layer preserving eligibility/evidence. |
| `20261118003605` | Protected atomic persona and expense persistence. |
| `20261118015750` | Skip unchanged expense UPDATEs on persona-only saves. |
| `20261118043202` | Safe persona/owned-expense deletion with reference checks. |

Main advanced during this investigation to `0e42ce1` (PR #22), adding nine Explorer
files and moving its latest migration to `20261118130000`. Consequently
**`20261118074410_cms_job_workspace.sql` is now a ninth older-version backfill**;
it adds protected job reads/save/delete/history, not job reassignment or income
changes. The four remaining CMS files are publication contract, preflight, atomic
publication and minimum v2, all newer than that target frontier. **All 13 run in ascending filename order** on the main-shaped target;
main's already applied files do not run again. Older identifiers are not intrinsically
invalid—they require explicit inclusion instead of assuming every pending file is
newer than the remote frontier.

The CLI writes successful application records to
`supabase_migrations.schema_migrations`, using the filename version and, according
to its installed schema, name/statements. It skips recorded versions; it does not
infer that an existing table means the corresponding file was applied. An edited
file with the same version is not automatically reapplied or proven equivalent.
Do not manually execute production files and then expect the CLI to infer history.
Supabase records applied migration versions in that ledger.
`--include-all` includes every local file whose version is missing from that history,
including earlier versions; it is **not a CMS filter, schema diff, checksum validator,
force-repair switch, or proof that rerunning absent-ledger DDL is safe**. A genuine
complete ledger prevents main files from being selected again. Any unrelated missing
old file can be selected too. Official references:
[history semantics](https://supabase.com/docs/guides/deployment/database-migrations),
[CLI flags](https://supabase.com/docs/reference/cli/supabase-db-push). CLI help inspected
here is installed v2.120.0 with `--linked`/`--local`; newer online examples may use
`--remote`. Pin the rehearsed binary rather than mixing command versions mid-rollout.

### Conditions required before any push

1. Approved integration code contains all current target files and the 13 unchanged CMS files,
   plus an independently reviewed forward legacy-publisher/import transition. Merge
   conflicts, capped-bill validator semantics and target-specific tests are resolved.
2. Supplied/authorized hosted preflight matches expected schema and all relevant real
   ledger entries. Initial-install CMS names are absent, or a proven partial prefix
   is classified as below. No duplicate edition numbers or unresolved object collision.
3. The dry-run candidate set equals an explicit **approved pending manifest**: ordinarily
   the 13 CMS files plus the separately approved transition file(s), not arbitrary
   repository-only legacy migrations. If main is missing genuine prerequisites, stop
   and plan those separately; do not rely on include-all to sort out drift.
4. A usable backup/restore drill and preservation fingerprints exist. Maintenance
   workers/publication paths are paused and drained (including active/waiting RPC
   calls, not just cron's next schedule); CMS remains unavailable until
   the final database gate is complete. Hosted deployment approval is explicit.
5. The exact release artifact/CLI/config/target identity is frozen; automatic frontend
   or Edge deployments are held. Root seeds/roles/Vault updates are not part of this
   CMS change. Tested timeouts and lock monitoring are in place.

### Distinguish the actual main frontier before calculating pending files

| Verified hosted evidence | Candidate plan, subject to full schema/ledger checks |
| --- | --- |
| Through current main `0e42ce1`, including its nine Explorer files | 13 missing CMS files (nine older versions) plus approved forward integration change(s). No main replays. |
| Through earlier main `240bd43`, without the new Explorer work | Potentially nine additional Explorer migrations **and** the 13 CMS files plus integration changes. This is not the CMS-only upgrade case; approve those target changes and their tests explicitly before include-all. |
| Neither frontier proven, manually installed objects, ledger aliases/gaps or partial CMS | No normal apply command is safe yet. Inventory actual effects/history and prepare a reviewed reconciliation or specific missing-file plan. |

The latest version number in history is not enough: all individual ledger entries
and object effects must agree. Never claim that fetched/main-merged files have
already been applied remotely, including the newly discovered Explorer additions.

### Commands for a separately authorized operator, not this investigation

Use a clean release checkout with a reviewed config and no secret values in Git.
A named local libpq service `cms_hosted_release` is prepared privately by that
operator for psql/dump; the CLI's linked project is verified independently against
that service. Credentials are obtained by the operator's secure mechanism, not
embedded in command arguments, examples, terminal history or this document.

```bash
set +x
umask 077
export CMS_RELEASE_WORKDIR=/absolute/path/to/frozen-reviewed-release
export CMS_RELEASE_PROJECT_REF=VERIFIED_PROJECT_REF
export CMS_RELEASE_EVIDENCE_DIR=/absolute/path/to/private-encrypted-evidence

# Only after hosted read access is authorized; link itself can connect remotely.
./frontend/node_modules/.bin/supabase link --project-ref "$CMS_RELEASE_PROJECT_REF" --workdir "$CMS_RELEASE_WORKDIR"
./frontend/node_modules/.bin/supabase migration list --linked --workdir "$CMS_RELEASE_WORKDIR" > "$CMS_RELEASE_EVIDENCE_DIR/history-before.txt"
PGSERVICE=cms_hosted_release psql -X -v ON_ERROR_STOP=1 \
  -c 'BEGIN READ ONLY' \
  -c "SELECT version,name FROM supabase_migrations.schema_migrations ORDER BY version" \
  -c 'ROLLBACK' > "$CMS_RELEASE_EVIDENCE_DIR/ledger-before.txt"

# Non-applying plan; skip-vault avoids unrelated config-driven secret updates.
./frontend/node_modules/.bin/supabase db push --linked --include-all --skip-vault --dry-run --workdir "$CMS_RELEASE_WORKDIR" > "$CMS_RELEASE_EVIDENCE_DIR/pending-plan.txt"
```

The operator compares the **entire** pending list and each file checksum with the
approved manifest, actual catalog and restored-target rehearsal. Do not pipe an
unreviewed plan into an apply, auto-accept prompts, expose credentials with --debug,
or treat a successful dry run as SQL compatibility testing. Verify the pinned CLI's
non-applying behavior in staging first. No dump/pull/repair is used to alter history.

Only after all gates and separate write authorization:

```bash
./frontend/node_modules/.bin/supabase db push --linked --include-all --skip-vault --workdir "$CMS_RELEASE_WORKDIR"
./frontend/node_modules/.bin/supabase migration list --linked --workdir "$CMS_RELEASE_WORKDIR" > "$CMS_RELEASE_EVIDENCE_DIR/history-after.txt"
```

No `--include-seed`, `--include-roles`, `--yes`, reset or repair is part of this
procedure. Main migration files already represented in the verified ledger must
remain excluded. Revoking EXECUTE does not cancel calls that already entered a function. Confirm
there are no running/queued legacy publisher transactions or advisory-lock waiters
before the cutover, then freeze heads and take the final recovery point. Do not
terminate player/worker sessions without separate operational approval.
Capture exit status and per-file output privately. Compare final
ledger and actual effects, all owners/ACLs/guards and preserved data before releasing
CMS access. If any extra pending file appears, pause for a new reviewed manifest.
A source RPC can still publish non-CMS editions after the original 13 alone, so
maintenance must remain fenced until the separate integration change is verified.

### Partial sequence and retry decision table

| Observed state after failure/interruption | Safe next action |
| --- | --- |
| File transaction failed, its objects absent and no ledger row | Fix/review the cause without rewriting committed history, recheck preceding catalog/ledger, then rerun only verified missing files. |
| Earlier files committed and are tracked correctly; later ones absent | Preserve the successful prefix. Recompute the pending manifest; continue in order after review. Never replay earlier CREATE/RENAME files. |
| Objects exist but ledger row absent, or ledger says applied but expected effects differ | Stop. Investigate CLI/session logs, full definitions and transaction boundaries. Require evidence-based, separately approved history/schema reconciliation; no blind rerun, manual mark or deletion. |
| A file is tracked under another historical identifier or remote-only entry exists | Stop the normal backfill path; preserve the true ledger and obtain the original artifacts/provenance. Similar table names are insufficient evidence. |
| v1 installed but v2 not yet applied | Keep CMS access off; finish the reviewed sequence. Do not publish through the temporary contract. |
| Process lost after final commit | Inspect ledger and all expected catalog effects before any retry. Explicit SQL COMMIT and CLI history recording must not be assumed to be an indivisible batch without testing the pinned runner. |

Each file's SQL transaction protects that file's DDL; **the release is not atomic
across files**. Check both ledger and catalog after every abnormal exit. Never
DELETE/TRUNCATE migration history or remove successful entries to make CLI reapply
files. Any justified repair requires exact evidence and separate approval; no repair
command or fake applied record is supplied here.

## Fresh-install paths

| Destination | Correct path and present readiness |
| --- | --- |
| Fresh local database | New isolated instance, native Supabase roles/Auth/extensions, approved missing-foundation/history frontier, then all later merged files in timestamp order, including real source-refresh prices before CMS, plus the future integration/retirement change. Disable cron launching and external egress before its scheduling migration; seed only reviewed synthetic/reference content. No resets of the existing verification DB. |
| Fresh hosted database | Separate provisioning authorization, native hosted system schemas, approved reproducible application foundation and matching migration boundary, then the same reviewed order. Prevent the hardcoded legacy cron job from calling the old project during bootstrap; never start regeneration as an initialization shortcut. Test and close the publisher transition before frontend activation. No readiness claim until a clean rehearsal succeeds. |
| Existing hosted database already through main | Preserve its data and genuine ledger; do not import a baseline or rerun main. Apply only verified missing CMS/transition versions via the conditional backfill procedure above. |

The combined order of all 48 divergent additions and 32 common files is already
listed above. In that order, real prices are created at `20261117003427`, the global
CMS allocator at `20261117020650`, the final target gameplay evolution precedes
preflight hash capture, and atomic/v2 publication complete the CMS chain. A new
retirement/import integration migration must run after all legacy publisher patches;
its exact filename/content is not yet authorized or created.

**Clean installs remain blocked by the empty historical initial schema and missing
foundation.** Neither a current schema dump followed by every old ALTER/CREATE nor
tools/local_sql/cms_price_compatibility.sql is a supported bootstrap. This task cannot
provide a truthful executable empty-database install until the team supplies or
separately authorizes a canonical baseline/frontier. Do not reconstruct, rewrite,
renumber or falsely mark old migrations to simulate that result. The older local
verification commands remain conditional on that explicit prerequisite.

## Backup, preservation and recovery

### Backup acceptance before a hosted write

The authorized operator must identify the actual plan's backup/PITR facilities,
retention, timestamp/RPO and supported restore target. These capabilities are
**unknown for this project**. Prefer a managed recovery point immediately before
cutover plus a privately encrypted logical backup when supported. No backup was
requested, read or created from hosted systems during this task.

Coverage must include application public/private schemas and data, migration ledger,
Auth identities required by FKs, published editions, all authoring relationships,
financial/response/run/group histories, grants/owners/policies/triggers/function
bodies and operational receipt/cache metadata. Preserve required role definitions
through a supported process; pg_dump alone does not capture global roles or all
managed platform configuration. Vault encryption/restore compatibility, Edge config,
secret references and external assets require their own recovery verification.
Provider secret **values** are not exported into this report or source control.
Database backups do not include Storage API file objects; assess separate coverage
if any exist. See [backup scope](https://supabase.com/docs/guides/platform/backups).

Future operator example, only on an encrypted restricted filesystem and after
backup/read authorization; use the same verified connection identity as preflight:

```bash
set +x
umask 077
export CMS_BACKUP_DIR=/absolute/path/to/private-encrypted-backup
PGSERVICE=cms_hosted_release pg_dump --format=custom --file "$CMS_BACKUP_DIR/pre-cms.dump"
pg_restore --list "$CMS_BACKUP_DIR/pre-cms.dump" > "$CMS_BACKUP_DIR/archive-contents.txt"
sha256sum "$CMS_BACKUP_DIR/pre-cms.dump" > "$CMS_BACKUP_DIR/pre-cms.dump.sha256"
```

Require successful exit, expected schema/table/ledger coverage, checksum verification
and sufficient free space. Do not silently accept a privilege-filtered/incomplete
dump. Use a server-compatible pg_dump version; review managed-schema restore limits.
A listed archive and checksum prove readability/integrity, **not recoverability**.

Complete an actual restore rehearsal into an approved isolated recovery target with
cron/egress/email/webhooks disabled, limited access and no production routing. The
provider-supported restore method takes precedence for managed system objects. For
an explicitly verified compatible empty restore target, the generic command is:

```bash
pg_restore --exit-on-error --dbname='service=cms_isolated_restore' /absolute/path/to/private-encrypted-backup/pre-cms.dump
```

This is not permission to restore over production or existing native objects. If
managed schemas/roles/extensions require a different supported procedure, stop and
approve that procedure before migration. Do not add --clean, drop schemas or bypass
failed grants to force a green restore. Compare restored counts, catalog/ACL/RLS,
all published-content hashes, identity/FK relationships and representative owned run
read/recovery; record restore time and operator acceptance. Use sanitized artifacts
for ordinary developer testing, not raw participant/Auth data on a shared laptop.

Freeze or account for intervening writes: an older backup can lose playthroughs or
responses created after its recovery point. Before/after fingerprints must preserve
old version IDs/numbers/status/timestamps, every published content row and its
persona/job/expense/choice/fact/price relationships, and active run version pins.
The new false CMS flag is an expected schema addition; it does not authorize changing
any old authored field. Do not rely only on row counts to detect a changed response.

### Three different rollback situations

| Situation | Recovery policy |
| --- | --- |
| SQL migration transaction fails | Let PostgreSQL roll back that file. Inspect object/ledger state and preserve committed predecessors. Resolve lock/drift/collision causes and re-review the remaining manifest; no data deletion or ledger reset. |
| DDL succeeded but behavior is logically wrong | Keep authoring/legacy publishing paused. Prefer a reviewed forward correction preserving new workspaces/receipts/lineage and old history. A schema downgrade/drop of cms_managed/private tables is not a safe generic reversal. A full restore is disaster recovery with explicit RPO/data-loss approval and managed restoration procedure, not routine undo. |
| Database succeeds but application is incompatible | Hold or revert frontend/Edge deployment to the verified compatible build while retaining additive database changes and migration records. The older app must have passed the target-shaped compatibility rehearsal. Keep legacy publisher fenced; restoring an old automatic worker would reopen the problem. Database restore is unnecessary unless there is demonstrated corruption. |

If a genuinely wrong edition was later published, existing immutability/pins still
apply. Correct content through an explicit new draft/publication with a newer allocated
number; do not unpublish, renumber, update old content, redirect active games, delete
audit receipts or remove migration ledger rows to conceal it. Any historical-run
remediation needs its own authorization. Recovery must distinguish schema deployment
from an independently authorized content publication.

## Deployment sequence and transition compatibility

1. **Approve the integration strategy first.** Prepare a reviewed integration branch
   with all main/CMS files, forward publisher retirement/import-only work, validator
   updates required by target semantics, and revised target-aware tests. No such
   implementation is authorized by this document. Keep historical SQL unchanged.
2. **Control automated delivery before merging main.** GitHub CI inspected here only
   checks frontend; it does not prove that external Cloudflare Pages auto-deploy or
   Edge delivery is disabled. Verify those settings later. Merge must not implicitly
   deploy the new CMS frontend against missing RPCs. Use a held deployment or reviewed
   feature gating; do not assume a safe gate already exists.
3. **Rehearse both database paths and backup restoration**, then merge the reviewed
   release with deployment held. Main-only and CMS-only tests are insufficient.
   Freeze release SHA/CLI/manifest and obtain explicit hosted access/write approval.
4. **Collect hosted read-only evidence and usable backup**, compare with rehearsal,
   and abort on any drift. Then pause/drain source-publishing jobs, manual callers,
   staff content writes and conflicting maintenance. Preserve player state and use
   the announced lock/maintenance window; do not delete active games.
5. **Apply database first** through the conditional missing-file procedure. Keep CMS
   unavailable for the full chain and verify the new database-side legacy publication
   gate before allowing any maintenance worker back. Do not deploy the original
   unchanged Edge worker as if it were import-only.
6. **Postflight before app activation:** compare real ledger, complete routine bodies,
   owners/ACLs/search_path, RLS, twelve content guards, edition index/allocator, price
   and existing freezes, audit/permits, published/history fingerprints. Run real Auth
   allow/deny and concurrency checks on the target-shaped staging environment. Hosted
   operations need an explicitly approved bounded smoke-test plan, not fixture cleanup
   that disables triggers or writes arbitrary published test editions.
7. **Deploy compatible frontend and import-only backend in controlled order** only
   after required APIs exist and pass checks. The current CMS component loads after
   staff selects Editor (`AdminDashboardPage.tsx`); that is not a migration-safe feature
   gate. Verify old cached frontend and existing gameplay still work with new DB, then
   verify the new build. Do not depend on users refreshing to protect authoritative state.
8. **Verify content workflows**: existing individual/group setup, pinned-run restore,
   wages/bills/recaps without changed calculations; private draft create/edit/reopen,
   stale revision/denial and publication preflight. Full publication tests run in staging.
   A production publication, if wanted, must be a separately explicit staff action on
   reviewed real content—not a synthetic smoke edition made default for all players.
9. **Resume import-only collection** after verifying it cannot invoke legacy or CMS
   publication, mutate CMS drafts/published data, or allocate an unintended playable
   edition. Retain rollback builds and monitor errors/locks/refresh state. No source
   observation needs to silently republish the canonical edition.

## Final go/no-go checklist

**Current decision: NO-GO for a production-ready main merge/deployment or hosted
migration.** A non-deploying integration merge for testing is a separate team action;
this investigation did not perform it. CMS local functionality is not in question,
but source-publisher integration, the newly advanced main target, target-specific semantics and hosted evidence are
not resolved by the committed 13-file chain alone.

- [ ] Frozen target/release ref includes all target additions and unchanged CMS files.
- [ ] Import/publication separation is approved and implemented through reviewed forward
      work; all legacy publication paths are fenced without removing needed providers/readers.
- [ ] Clean baseline/frontier is supplied and both fresh and main-upgrade rehearsals pass,
      with real price DDL and no compatibility shim or historical rewrite.
- [ ] Hosted identity, ledger and full catalog are independently verified; nine older CMS versions
      and all other pending files match the approved manifest exactly.
- [ ] No unexpected CMS objects, duplicate numbers, missing prerequisites, unsupported
      owners/default privileges, disabled guards or broken references remain.
- [ ] Source-refresh/CMS races, capped-bill validation, private bill dependencies and
      target-aware group behavior are tested without new content requirements.
- [ ] Usable backup/recovery point, successful isolated restore and acceptable RPO/RTO
      are recorded; historical content/pins and relationship fingerprints are preserved.
- [ ] Auto-deploy held, old/new app compatibility proven, maintenance and actual migration
      timeouts/lock monitoring rehearsed, source workers paused and drained.
- [ ] Separate hosted migration/deployment authorization names the exact artifact,
      operator, target, pending manifest, backup and stop/recovery conditions.

Unknown until later authorized hosted inspection: actual ledger or out-of-band DDL;
which main/CMS versions (if any) are installed; actual publisher/Edge/cron revisions and
callers; prices/role/grant/schema shape; existing partial CMS state/data; relation sizes
and contention; backup/PITR/restore capabilities; deployment automation; and whether
source activity is in flight. This task accessed no production credentials and made
no hosted connection, migration, deployment, reset, publication/function/gameplay
change, commit or push.


## CMS artifact SHA256 inventory

These identify reviewed files, not applied database versions:

```text
e97e0857d3e35d78611102f3e4f8709f774d79b3f790649e61642657110e7fbb  20261117020650_cms_scenario_workspace.sql
0e44598f0c06230c04d42aa4ef91a7191a18bb4469341f9fed43b885f5d614e3  20261117152243_cms_scenario_choices.sql
338f6e44da5c28e8af623b8ee2c5e3fabda809239a1055da7413b25252250a74  20261117155926_cms_draft_deletion.sql
981a891d4f1a6dbd404681810dd7b3cce0ec5633853d02eb861d10075f6217cd  20261117163821_cms_scenario_deletion.sql
3cf9079539dafd6a4a5f151a0072f2994ab8f7df10b4d2ef068f5260a717aa59  20261117203330_cms_scenario_facts.sql
cd4962a34af9ae544c74bd83509e9e48d06c069061dd89dcbdbf6219acfda07b  20261118003605_cms_persona_persistence.sql
377b8f9957da94c60e82f62dee31b5b1170c2f59b959bf0015934091e9195655  20261118015750_cms_persona_preserve_expenses.sql
79502beee2d74feb7699f86451318ac290e1cd4610a814f321bd9c79a3317d60  20261118043202_cms_persona_deletion.sql
2d28a7c1704a0f17de477c46a9d9c258b7f1c21ae75a414e92ae342c8e08c81f  20261118074410_cms_job_workspace.sql
330ed334a53c1ddbbbb5fd970b5469230b368f26f3c36077249b6a0e48203c17  20261118130044_cms_publication_contract.sql
fecd44a81f8edd204df78ec3d1e1ee294db013e6a03eb096fe85f25d629d2b81  20261118130349_cms_publication_preflight.sql
7506791336bed20f97a4e3f16b382d2ec0ddbf0dff64530482515ac7db769d94  20261118131554_cms_atomic_publication.sql
cfb30394e35c42765965fd901d9b493c82a24b15d60d31fbb39a6c75a46f4758  20261118185602_cms_minimum_publication.sql
```
