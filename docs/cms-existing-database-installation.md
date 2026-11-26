# CMS installation on the existing database

**Status: blocked review candidate, November 25, 2026. Do not deploy it.**

The primary artifact is [install_cms_on_existing_database.sql](sql/install_cms_on_existing_database.sql).
It contains the resolved CMS implementation, target assertions, security setup,
preservation comparisons, and verification in one SQL file. It intentionally raises
`CMS-INSTALL-BLOCKED` **before installation DDL** because the proposed publisher
compatibility patch has not been approved or proven in an isolated database. There is no
acknowledgement switch. Deleting the gate does not resolve the incompatibility.

No installation SQL was executed against hosted, existing local, or disposable
databases. No database connection was made during artifact implementation. The
existing staged `cms-migration-merge-audit.md` was left unchanged. No frontend,
Edge Function, historical migration, or user-maintained startup guide was changed.

## What the candidate contains

The candidate provides persisted, staff-authorized Scenario, Persona/expense and
Job editing; whole-edition draft copying and lineage; optimistic revisions and
actor-bound retry receipts; reference-aware deletion; saved-revision publication
review; transaction-bound publication permits; atomic publication/audit; and
overtaken-draft recovery. It does not create content, drafts, runs, or publications
as installation fixtures.

The artifact is **not a concatenation of migrations**. Each final function and
table is declared once. Historical function replacements, reader renames, temporary
validator generations, and definition-string patches are absent. One draft reader
returns the final frontend wire shape. The existing thirteen files remain intact
as implementation references, not a deployment history to replay.

The installed validator identifier would be `cms-hosted-publication-v1`, distinguishing
the hosted-schema adaptations from the old local `cms-publication-v2` contract.
The frontend carries the server-returned validator string; it does not hard-code
the old identifier. Browser verification of this candidate remains pending.

## Exact release blocker

The observed hosted `public.publish_scenario_source_edition(jsonb)`:

- Selects the newest publication, potentially including a CMS edition.
- Copies jobs/personas but regenerates scenarios, choices, facts, and expenses
  from a compiled catalog rather than preserving arbitrary CMS authoring.
- Can publish a higher-number non-CMS edition and displace the CMS edition for
  new starts without changing the old edition's rows.
- Requires exactly four personas; minimum CMS publication permits one.
- Uses transaction-start `now()` for publication, while CMS uses completion-time
  `clock_timestamp()`. Shared locking alone does not make number/time selectors agree.
- Includes the hosted-only `D019` retirement, absent from current main.

Automatic routine refresh remains an approved requirement. Neither an exclusive
staff-publication redesign nor disabling maintenance is authorized. This candidate
does neither. The one-file, complete installation experience remains blocked until
an approved compatibility implementation preserves authored structure, automatic
validated updates, D019 retirement, edition ordering, and active-run pins.

The conservative boundary is an all-or-nothing installation rejection. A drafting-only
release would be a different scope and needs explicit approval; this candidate does
not silently install one or expose a publication workflow that appears usable.

A concrete [compatibility proposal and execution-path analysis](automatic-publisher-cms-compatibility.md)
now accompanies the artifact. Its [forward patch](sql/automatic_publisher_cms_compatibility.sql)
is embedded after the retained gate. It clones authored content, applies guarded source
bindings, records receipts/lineage/observations, and keeps automatic publication.
Authored-override/source-coverage policy, repair callers, and execution proof remain open.

## Target evidence and drift checks

[The discovery reference](sql/cms_hosted_reference_20261125.json) contains catalog
metadata and non-sensitive counts/fingerprints from the already completed read-only
investigation of project `uucneyuspeqpygiucfvr`, PostgreSQL 17.11. It contains no raw
participant records, function bodies, credentials, or secret values. It is not a
backup. Its original CMS source checksums are pinned rather than regenerated during
normal rendering.

The SQL embeds its required catalog evidence; the JSON and Python tools are **not**
needed in Supabase SQL Editor. Preconditions reject:

- A different PostgreSQL patch version, database, execution role, or expected
  project refresh endpoint metadata. Endpoint metadata is an identity cross-check,
  not cryptographic project attestation: the operator must select the verified project.
- Missing existing `plpgsql`, `pgcrypto`, Vault, cron, or network extensions.
- Any existing/partial CMS schema, public CMS function, CMS trigger, CMS column,
  or allocator-index name. Re-execution is a clear rejection, not an overwrite.
- Differences in all 290 observed application columns, including types, defaults,
  generated expressions and nullability; existing table ownership/RLS; catalogued
  constraints, indexes, triggers, policies, and default privileges.
- Differences in the set of 85 existing application routines or their exact
  definition hashes, owners, ACLs, or effective application-role execution grants.
- Duplicate edition numbers or exhausted smallint allocation capacity.

Function hashes include formatting and line endings. A mismatch means stop and
compare definitions; it does not authorize regenerating expected hashes. All existing
gameplay, group, Explorer, staff, price, and publisher routines are asserted, never
reinstalled from main. Strict assertions may reject harmless drift, which is preferable
to accepting an unexplained preservation-target change.

Existing table and column ACLs are captured for exact before/after preservation.
The discovery did not establish a complete separately approved effective table-ACL
matrix, so the installer does not pretend that body/hash checks prove one.

## Audit of all thirteen CMS sources

Identifiers below abbreviate filenames beginning `202611`; all original files and
SHA256 values are listed in the SQL header and discovery reference.

| Original stage | Required effects and final treatment |
| --- | --- |
| `17020650_cms_scenario_workspace` | Private schema, workspace/lineage/receipts, CMS marker, unique edition index, staff check, allocation/content guards, creation and scenario save. Final guard and creation behavior are materialized directly. |
| `17152243_cms_scenario_choices` | Choice presentation order and atomic scenario/choice saving. Final reader includes choices directly. |
| `17155926_cms_draft_deletion` | Private deletion capability and full draft reference checks/reverse deletion. Final version guard already understands the capability; no patch execution. |
| `17163821_cms_scenario_deletion` | Scenario-owned deletion, lineage cleanup, actor/revision receipts, all-schema inbound references. |
| `17203330_cms_scenario_facts` | Atomic facts/choices/scenario persistence, role identity, existing evidence/eligibility preservation. Reader includes facts directly. |
| `18003605_cms_persona_persistence` | Full persona/expense reads, exact-money helper, persona/expense bundle persistence and reference protection. |
| `18015750_cms_persona_preserve_expenses` | Unchanged expense rows skip UPDATE. The final bundle body contains the distinct-value predicate; no function-definition patch. |
| `18043202_cms_persona_deletion` | Draft-only persona/expense deletion; scenarios, bill recaps and private/public history block unsafe deletion. |
| `18074410_cms_job_workspace` | Jobs reader, generated-income-safe save, history checks, dependency-aware deletion. |
| `18130044_cms_publication_contract` | Private audit and exact-transaction publication permits; immutable publication audit. Existing prerequisites are checked before installation. |
| `18130349_cms_publication_preflight` | Runtime contract and retained finding/head/money/route/event/group-question helpers. No obsolete v1 validator is installed. |
| `18131554_cms_atomic_publication` | Final lifecycle guard, CMS-source draft copy with choice-order lineage, listing, reader publication fields, atomic publication, recovery and audit listing. |
| `18185602_cms_minimum_publication` | Final minimum-content rule severities, preflight, publisher, idempotent receipt behavior. Optional content remains optional; group issues are not a new authoring standard. |

Dependencies are ordered: private persistence first, staff/money/history/rule helpers,
route/event helpers, final RPCs, explicit runtime identities, additive guards, then
verification and the installation receipt. No reader alias chain is needed. The
absent aliases are not public APIs to preserve, and none is granted or installed.

## Hosted-specific CMS adaptations

CMS definitions and the explicitly approved individual routing trigger are adapted:

1. `cms_private.publication_route` excludes the **actual capped individual bill
   occurrence days**, using the existing `public.capped_bill_schedule`.
2. `cms_private.publication_events` derives individual bill recap events from that
   same capped schedule, retaining its existing hiring-path branches.
3. Preflight includes private-schema inbound foreign keys, particularly
   `group_private.bill_occurrences.expense_id`. Existing deletion functions already
   examine inbound references across schemas and retain their locking/checks.
4. The price information rule acknowledges real pinned individual prices and the
   separately known fixed-$60 group behavior. It creates no new price binding.
5. The runtime contract uses explicit observed hashes for existing routines and
   relevant price/scheduling helpers. It never snapshots arbitrary installed bodies
   as approved. Observed identity is not behavioral approval: the release gate remains.
6. CMS copying carries editor order through automatic ancestors and ensures a provider
   snapshot for historical sources without prices. Both publishers use strictly increasing
   timestamps; enabled D019 remains retired. Minimum content rules stay unchanged.

The existing bill-publication collision guard still validates authored expense
definitions, including definitions beyond the cap. It is preserved, not weakened to
match CMS's occurrence analysis. Group scheduling still uses its existing calendar;
these changes do not impose an individual cap on group play. V2's deliberate exclusion
of group hashes from canonical publication gating remains; owner verification checks
all stored runtime identities and group behavior still needs separate regression tests.

## Included individual publication routing correction

The renderer reads the committed [standalone correction](sql/fix_individual_cms_publication_routing.sql)
from commit `e65472a` directly, rather than copying or redesigning it. The original
thirteen CMS migrations and the standalone correction/migration remain unchanged.
The eventual single-file installation now includes:

- `public.individual_scenario_candidates(uuid,uuid,integer,boolean)`, with client
  execution revoked, installed before its SQL-language callers.
- The exact corrected `public.manage_scheduled_scenario_progression()` definition,
  using shared eligibility and the existing null-scenario placeholder behavior.
- Corrected `cms_private.publication_route`, `cms_private.publication_rule`, and
  `public.cms_publication_preflight`, retaining the existing checklist and blockers
  for malformed reachable content and missing ordinary answers.

There is no edition-wide metadata routing switch in the installed selector.
Unassigned scenarios do not become global. Persona assignment, employment gating,
metadata restrictions, bill precedence and no-repeat checks remain as committed.

The installer preserves its existing hosted adaptations: capped bill occurrence
analysis (the sole difference from the standalone route helper), private-schema
foreign-key inspection, source-binding exclusion, D019 retirement checks, hosted
validator identity, price information and publisher timestamp protections. No
source-refresh proposal or gameplay RPC other than the routing trigger is changed.

The routing runtime hash changes from `045c1c74b6d3cd9633129fd3f5f2821e` to
`a22007c5fcae17ea92de82aab53eadfb`; the new eligibility helper is pinned to
`0bbcd309b2278b09c94386c01f2ef60a`. These are offline predictions of PostgreSQL's
canonical function definitions from the literal committed bodies, not hashes
captured from arbitrary installed functions. Execution must confirm that formatting
assumption; a mismatch aborts installation. Other runtime hashes, including the
proposed publisher hash, are unchanged. The old hosted trigger hash/owner/ACL
assertion remains in the initial schema-drift check.

Preservation comparison permits only the checked trigger definition hash to change;
its owner/ACL and trigger binding must still match. The new helper is explicitly
verified for owner/access/runtime identity and recorded in installed definitions.
The receipt records old/new routing hashes as well as the publisher change.

This integration was validated offline only. It does not repeat or supersede the
standalone fix's prior local gameplay tests. No SQL was executed during installer
integration. The unconditional release gate is unchanged: this remains blocked
from deployment, including until the complete combined installer has passed an
authorized isolated rehearsal and the other release prerequisites.

## Existing objects modified by a future approved installation

The current gated candidate reaches none of these changes.

| Object | Additive change and reason |
| --- | --- |
| `public.content_versions` | Add `cms_managed boolean NOT NULL DEFAULT false`; existing rows remain non-CMS. No edition IDs/numbers/statuses/payloads are updated. |
| `public.content_versions` | Add unique `content_versions_number_unique` index after duplicate/capacity checks; add `cms_version_guard` trigger for shared allocation and protected CMS lifecycle. |
| Twelve edition-owned tables | Add `cms_content_guard` trigger. All published owned content is immutable, including automatic descendants. CMS drafts require active staff; automatic drafts retain maintenance writes. Existing guards and public RLS remain. |
| `public.publish_scenario_source_edition(jsonb)` | Proposed publisher replacement: assert captured D019 body/owner/ACL, install the bound-update publisher, retain owner and grants. Still gated and untested. |
| `public.content_versions` | Add `source_refresh_freeze_version` to reject published metadata changes. Replace old repair SQL's trailing UPDATE with the reviewed summary-before-publication call pattern. |
| `public.manage_scheduled_scenario_progression()` | Incorporate the committed individual routing correction exactly; retain ownership, ACLs and trigger binding. Its old hosted definition remains an installation precondition. |
| PostgREST schema cache | Transactional `NOTIFY pgrst,'reload schema'` after successful verification. No refresh worker is invoked. |

The new allocator serializes all edition INSERTs using the automatic publisher's
existing advisory lock and allocates max+1. It never renumbers old rows. Non-CMS
writers use the same allocator; CMS transitions additionally require an actor/revision/
request/transaction-bound permit. This is necessary protection, not sufficient proof
that automatic publication preserves authored content.

Apart from the explicit publisher and routing-trigger replacements and additive guards, no existing
function body, owner, grant, policy, trigger definition, default privilege, Auth relationship,
scheduled job or ledger row is intentionally modified. D019 retirement is preserved;
the group $60 code is unchanged. The receipt records both publisher and routing differences explicitly.

## New objects

One `cms_private` schema and nine private RLS-enabled tables:

```text
workspaces                  lineage
receipts                    choice_order
deleting                    publications
publication_permits         publication_runtime_contract
installations
```

The compatibility patch also creates `source_refresh_private`, four private RLS tables
(`receipts`, `lineage`, `bindings`, `observations`), eight revoked private functions
and two guards. See the compatibility guide for their inventory and review requirements.

No client table policies are added to these private tables: schema/table access is
revoked from PUBLIC, anon, authenticated, and service_role. Security-definer RPCs owned
by postgres recheck active staff. Every new function is explicitly revoked from all
those roles; only public CMS RPCs receive authenticated execution. Authentication alone
does not pass `require_staff`. All identifiers/table references in protected code retain
the existing safe qualification and empty search-path convention; owner-only verification
uses the explicit `pg_catalog,public` path to keep catalog hash rendering consistent.

Public RPCs are creation/list/read, scenario save/bundle/content, persona bundle,
job save, draft/scenario/persona/job deletion, preflight, publication, recovery and
publication listing. Private helpers are staff checking, guards, money/history,
finding/rule/head/route/event/group-question analysis, audit immutability, installation
snapshot and owner verification. Exact signatures appear once each in the SQL.

Other new objects are the edition-number index, thirteen public-table CMS guards,
and two private audit-immutability triggers. No sequence, extension, view, procedure,
seed content or public reader alias is created.

`cms_private.installations` is a **new installation receipt**, not a historical
migration ledger. It records only a successfully committed future execution, the
artifact ID, time/owner, preservation fingerprints and installed routine hashes.
It separately records before/after summaries and the approved publisher difference.
Its own immutable audit trigger rejects UPDATE/DELETE. It is private, and no original
CMS migration timestamp is inserted anywhere. The candidate cannot create this receipt
because its release gate rejects first.

## Preservation comparisons

Once the release blocker is genuinely resolved in a separately reviewed revision,
the installation takes the shared publisher advisory lock, an exclusive lock on
content_versions, bounded locks on existing application/ledger tables, and a lock on
cron job metadata. This briefly blocks gameplay writes; it is not a zero-downtime claim.
No external calls occur while locks are held. Concurrent deployment/DDL is unsupported;
an approved operating window and an isolated timing rehearsal are required.

Before/after summaries cover every existing public/group-private table, migration
ledger and cron jobs; existing function bodies/owners/ACLs; table and column ACLs;
RLS; policies; old triggers; default privileges; existing constraints and indexes.
The sole expected row-representation difference, `content_versions.cms_managed=false`,
is excluded from both hashes. The new unique index and CMS triggers are checked
separately rather than treated as unwanted changes.

The SQL compares fingerprints before COMMIT and rejects differences outside the
exact checked publisher and routing-trigger replacements, the new eligibility helper, and the added immutable-version guard. It does not
hard-code the old gameplay counts as deployment prerequisites: active gameplay and
automatic refresh can legitimately advance them before a future release. The observed
14 editions, 2,208 scenarios, 56 personas, 112 jobs, 530 expenses and 3,665 facts remain
historical reference values, not permission to overwrite later data.

The JSON reference includes those historical counts and fingerprints. To compare
without dumping participant data, use read-only queries like:

```sql
BEGIN READ ONLY;
SELECT version_id,version_number,status,published_at
FROM public.content_versions ORDER BY version_number,version_id;
SELECT count(*) AS scenarios,
       md5(coalesce(string_agg(md5(to_jsonb(s)::text),''
           ORDER BY md5(to_jsonb(s)::text)),'')) AS fingerprint
FROM public.scenarios s;
SELECT status,count(*) FROM public.playthroughs GROUP BY status;
SELECT count(*) AS unpaid FROM public.playthrough_expenses WHERE paid_at IS NULL;
COMMIT;
```

These are observations, not backups. Auth and Storage are not altered by this script;
recovery still requires their separate preservation, including the one observed stored
object's bytes. Later writers can legitimately change post-install fingerprints.

## SQL Editor execution and failure boundaries

**Current revision:** review only. Its expected outcome on a matching target is
`CMS-INSTALL-BLOCKED`, with no installation DDL. A different error identifies a failed
precondition and also requires investigation. Do not run it just to demonstrate failure.

For an eventual approved revision, after recovery evidence and a trusted isolated
rehearsal exist:

1. Verify the exact project, backup recovery point, approved artifact checksum,
   deployment/DDL operating window and current discovery differences.
2. Open that project's Supabase SQL Editor using the postgres role.
3. Paste/select the **entire one-file artifact**, including BEGIN, checks, DDL,
   verification and COMMIT. Do not run highlighted fragments or use migration push.
4. Execute once. Successful output must include the new receipt and passing owner
   verification. Neither CMS publication nor a sample gameplay submission belongs here.
5. Inspect the read-only verification results and perform separately authorized
   gameplay/CMS acceptance tests before exposing the deployed frontend.

The script has one explicit transaction and no internal commits, concurrent index
builds, exception handlers that suppress failure, or destructive cleanup. A precondition,
lock timeout, DDL, or verification error aborts the transaction. If the editor/session
reports an aborted transaction, end it with ROLLBACK in the same session. SQL Editor
connection handling can differ; confirm actual catalogs/receipt state after reconnecting.
Never assume partial installation is safe or replay after an uncertain COMMIT response.

After uncertainty, inspect `to_regnamespace('cms_private')`, CMS object presence and
the receipt with a read-only owner connection. If none exists, reconcile the cause
before a retry. If any partial/committed CMS state exists, stop: this installer rejects
it deliberately. Do not DROP CMS tables, alter the ledger, reset the database, delete
editions or force a reinstallation. A successful later installation with subsequent
authoring needs a separately reviewed forward repair. Restoration is a separately
authorized recovery action, not automatic error handling.

## Post-install verification

The main file includes owner-only checks before COMMIT and SELECT results afterward.
For a future successful installation, run:

```sql
BEGIN READ ONLY;
SELECT installation_id,installed_at,discovery_project,status
FROM cms_private.installations;
SELECT cms_private.verify_installation();
SELECT signature,definition_hash,
       md5(pg_get_functiondef(to_regprocedure(signature))) AS current_hash
FROM cms_private.publication_runtime_contract ORDER BY signature;
SELECT pg_get_userbyid(proowner) AS owner,proacl,
       md5(pg_get_functiondef(oid)) AS definition_hash
FROM pg_proc WHERE oid='public.publish_scenario_source_edition(jsonb)'::regprocedure;
COMMIT;
```

The owner verifier checks private RLS and lack of client access/policies, exact new
routine hashes, authenticated-only public entry points, all runtime identities,
empty transient permits, correct table guards, audit guards, and the valid unique
allocation index. It returns whether preservation still matches install time; later
gameplay/refresh changes require explanation, not a reset. Structural allocation
checks do not exercise concurrent allocation or publication. Those need isolated
write tests, not production fixture inserts.

## Validation performed and still required

Offline commands:

```bash
python3 tools/build_cms_installation.py --check
python3 tools/test_cms_installation_artifact.py
python3 tools/test_publisher_compatibility.py
git diff --check
```

The renderer uses the existing Python `sqlparse` 0.4.4 package, resolves final source definitions, folds patches, and verifies pinned
original source checksums and imports the committed routing correction. Ten lexical/static tests check deterministic rendering,
the pre-DDL unconditional gate, only the exact approved routing-trigger and publisher replacements, no
top-level destructive data writes, exactly one guarded publisher replacement and one committed routing-trigger replacement, the
final RPC signatures/security and hosted CMS adaptations. Negative cases inject an
unapproved publisher replacement, remove the gate,
or insert an existing-data UPDATE and must fail validation.

Six additional offline policy-model checks cover the proposed publisher behavior.
They do not execute the SQL or prove real concurrency, trigger behavior or RLS.

This is **not PostgreSQL compilation or an execution rehearsal**. sqlparse supplies
lexical separation; a PostgreSQL grammar/PLpgSQL compiler was not available offline.
No application code changed, so frontend checks do not establish additional artifact
safety and were not substituted for database tests.

A trustworthy isolated preservation clone is still missing: the repository has an
empty initial migration and no approved restorable baseline. The existing local
database contains manually installed CMS effects and is not an installation target.
No new backup or restoration was authorized in this task, and the current authorization
does not allow installation execution. Therefore no database rehearsal was attempted.

Before release, a separately authorized clone must prove:

- Exact target assertions and transaction rollback on intentional failures.
- Original data/ACL/function preservation, D019 retirement, new private security,
  anonymous/nonstaff/revoked-staff denial, legitimate staff operations and foreign-key
  deletion denial including private group bills.
- Scenario/Persona/Job create/edit/save/reload; unchanged expenses; stale and duplicate
  requests; revision races; published-source copy and overtaken recovery.
- Minimum and full-content preflight, exact reviewed revision/heads, atomic publish,
  audit/permit cleanup, retry replay, concurrent allocator/publication behavior.
- Individual pinned clothing prices and capped bills; group fixed-$60 behavior,
  paychecks/calendar/settlement; unpaid obligations, active/historical pins and replay.
- Approved automatic refresh/CMS coexistence through every entry point, provider
  failures/carry-forward, and unchanged Explorer operation.

Successful parsing alone would not satisfy any of these execution criteria.
