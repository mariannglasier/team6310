# CMS installation on the existing database

**Status: blocked review candidate, November 26, 2026. Do not deploy it.**

The primary artifact is [install_cms_on_existing_database.sql](sql/install_cms_on_existing_database.sql).
It contains the resolved CMS implementation, target assertions, security setup,
preservation comparisons, and verification in one SQL file. It intentionally raises
`CMS-INSTALL-BLOCKED` **before installation DDL**. Its unconditional gate is
byte-for-byte unchanged. The ownership policy is now approved; the gate's older
explanatory text is deliberately retained, not an indication that approval is pending.
A complete installation/recovery rehearsal and deployment authorization are still missing.

The artifact now contains the CMS-authoritative numerical maintenance lifecycle from
`20261126045554_shared_content_copy.sql` and
`20261126051857_numerical_maintenance_publication.sql`. The old
`automatic_publisher_cms_compatibility.sql` remains historical evidence and is **not
embedded or an installation prerequisite**.

No complete installer, hosted operation, or existing-local-database operation was
executed. Individual resolved functions and the forward migrations were exercised
in disposable PostgreSQL/WASM fixtures, with offline provider HTTP and explicit
unrelated gameplay stubs. This is not a preservation-clone installation rehearsal.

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

The installed validator identifier would be `cms-shared-publication-v1`, distinguishing
the hosted-schema adaptations from the old local `cms-publication-v2` contract.
The frontend carries the server-returned validator string; it does not hard-code
the old identifier. Browser verification of this candidate remains pending.

## Remaining release blockers

The captured hosted publisher rebuilt catalog content, required four personas and
used transaction-start publication time. Those are repository/captured-reference
facts, not a fresh deployment inspection. The new maintenance publisher replaces
that construction path with a complete relational copy, six-field numerical
projection, shared preflight/finalization, and an immutable operation receipt.
Both publication selectors must agree. The approved minimum is two personas.

The implementation has no inferred or seeded source associations. Each field stays
CMS-owned until staff explicitly confirms a stable edition/row/lineage association
and its calculation contract. Staff edits create branch-local overrides; explicit
reconfirmation is required to resume updates. Starting balances and authored
narrative/facts remain outside automatic write authority. Tax responses containing
fixed monetary claims remain blocked until explicit copy approval.

Automatic publication remains required when confirmed effective numerical values
change. No-op checks record observations without allocating editions. The source
snapshot is preserved; new observations/effective-value provenance are separate
private records. See [the implementation record](architecture/numerical-refresh-implementation-progress.md).

Native PostgreSQL concurrency, full Supabase API/RLS behavior, full-schema fixture
coverage and preservation-clone installation/recovery remain unverified. No
production installation, rollout or provider deployment is authorized.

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
6. CMS copying preserves existing editor order and edition-price/source snapshot rows
   when present. It does not synthesize missing price rows or snapshots. Both publishers use strictly increasing
   timestamps; enabled D019 remains retired. The approved two-persona minimum and existing optional-content/checklist rules are retained.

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
foreign-key inspection, private-CMS configuration exclusion, D019 retirement checks, shared
validator identity, price information and publisher timestamp protections. The old source-binding proposal is no longer installed. No gameplay RPC other
than the routing trigger is replaced.

The routing runtime hash changes from `045c1c74b6d3cd9633129fd3f5f2821e` to
`a22007c5fcae17ea92de82aab53eadfb`; the new eligibility helper is pinned to
`0bbcd309b2278b09c94386c01f2ef60a`. These are offline predictions of PostgreSQL's
canonical function definitions from the literal committed bodies, not hashes
captured from arbitrary installed functions. Execution must confirm that formatting
assumption; a mismatch aborts installation. Other gameplay hashes are unchanged. The publisher hash is now predicted from
the literal numerical publisher body; the fixture confirms that prediction against
the compiled rendered definition. The old hosted trigger hash/owner/ACL
assertion remains in the initial schema-drift check.

Preservation comparison permits only the checked trigger definition hash to change;
its owner/ACL and trigger binding must still match. The new helper is explicitly
verified for owner/access/runtime identity and recorded in installed definitions.
The receipt records old/new routing hashes as well as the publisher change.

This integration was validated offline only. It does not repeat or supersede the
standalone fix's prior local gameplay tests. Resolved functions were executed only in the disposable fixture; the complete
installer was not executed. The unconditional release gate is unchanged: this remains blocked
from deployment, including until the complete combined installer has passed an
authorized isolated rehearsal and the other release prerequisites.

## Existing objects modified by a future approved installation

The current gated candidate reaches none of these changes.

| Object | Additive change and reason |
| --- | --- |
| `public.content_versions` | Add `cms_managed boolean NOT NULL DEFAULT false`; existing rows remain non-CMS. No edition IDs/numbers/statuses/payloads are updated. |
| `public.content_versions` | Add unique `content_versions_number_unique` index after duplicate/capacity checks; add `cms_version_guard` trigger for shared allocation and protected CMS lifecycle. |
| Twelve edition-owned tables | Add `cms_content_guard` trigger. All published owned content is immutable, including automatic descendants. CMS drafts require active staff; automatic drafts retain maintenance writes. Existing guards and public RLS remain. |
| `public.publish_scenario_source_edition(jsonb)` | Assert captured D019 body/owner/ACL; install the relational numerical publisher, retaining owner and service-role-only grants. Gated; function behavior tested in an isolated fixture. |
| `public.content_versions` | `cms_version_guard` rejects all published metadata changes and legacy direct edition creation/publication. Repair builders fail closed; historical repair SQL is not a supported publication path. |
| Jobs, choices, expenses and prices | Add numerical override/missing-destination triggers; persona/scenario context triggers invalidate household-dependent associations. They do not alter financial gameplay state. |
| `public.manage_scheduled_scenario_progression()` | Incorporate the committed individual routing correction exactly; retain ownership, ACLs and trigger binding. Its old hosted definition remains an installation precondition. |
| PostgREST schema cache | Transactional `NOTIFY pgrst,'reload schema'` after successful verification. No refresh worker is invoked. |

The new allocator serializes all edition INSERTs using the automatic publisher's
existing advisory lock and allocates max+1. It never renumbers old rows. Legacy non-CMS edition writers are rejected. Staff and maintenance transitions
use the same actor/revision/request/transaction-bound permit. Maintenance has a
separate null-Auth audit principal and an exact-transaction private capability; it
never impersonates staff. This is necessary protection, not sufficient proof
that automatic publication preserves authored content.

Apart from the explicit publisher and routing-trigger replacements and additive guards, no existing
function body, owner, grant, policy, trigger definition, default privilege, Auth relationship,
scheduled job or ledger row is intentionally modified. D019 retirement is preserved;
the group $60 code is unchanged. The receipt records both publisher and routing differences explicitly.

## New objects

One `cms_private` schema and seventeen private RLS-enabled tables:

```text
workspaces                  lineage
receipts                    choice_order
deleting                    publications
publication_permits         publication_runtime_contract
installations               maintenance_capabilities
numerical_associations      association_revisions
numerical_operations        numerical_observations
numerical_effects           provider_observations
association_events
```

No `source_refresh_private` schema or global override state is installed.
`association_events` has a new identity sequence; it never changes simulation IDs.
Maintenance functions are `public.numerical_refresh_state()`,
`public.record_provider_observation(uuid,text,jsonb)` and the existing
`public.publish_scenario_source_edition(jsonb)` signature with a new strict
`cms-numerical-v1` payload. Only service_role has execution. Private helpers remain
revoked, including from service_role. Staff confirmation/read RPCs retain the
unconditional staff check.

No client table policies are added to these private tables: schema/table access is
revoked from PUBLIC, anon, authenticated, and service_role. Staff security-definer RPCs owned by postgres recheck active staff; maintenance
entry points require service_role with no staff Auth UID. Every new function is explicitly revoked from all
those roles; only public CMS RPCs receive authenticated execution. The three explicitly
listed maintenance endpoints receive service-role execution. Authentication alone
does not pass `require_staff`. All identifiers/table references in protected code retain
the existing safe qualification and empty search-path convention; owner-only verification
uses the explicit `pg_catalog,public` path to keep catalog hash rendering consistent.

Public RPCs are creation/list/read, scenario save/bundle/content, persona bundle,
job save, draft/scenario/persona/job deletion, preflight, publication, recovery and
publication listing. Private helpers are staff checking, guards, money/history,
finding/rule/head/route/event/group-question analysis, audit immutability, installation
snapshot and owner verification. Exact signatures appear once each in the SQL.

Other new objects include the edition-number index, CMS lifecycle/content guards,
override/context/deletion tracking, and immutable observation/effect/operation/audit
triggers. No extension, view, procedure, seed content or public reader alias is created.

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
exact checked publisher and routing-trigger replacements, the new eligibility helper, and the two new maintenance RPCs. Additive CMS triggers are checked separately. It does not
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
routine hashes, staff and maintenance public entry-point grants, all runtime identities,
empty transient permits, correct table guards, audit guards, and the valid unique
allocation index. It returns whether preservation still matches install time; later
gameplay/refresh changes require explanation, not a reset. Structural allocation
checks do not exercise concurrent allocation or publication. Those need isolated
write tests, not production fixture inserts.

## Validation performed and still required

Offline commands:

```bash
npm ci --prefix supabase/tests
npm --prefix supabase/tests test
npm --prefix supabase/tests run test:rendered
node --test integrations/game_data/*.test.mjs
python3 tools/build_cms_installation.py --check
python3 tools/test_cms_installation_artifact.py
python3 tools/test_publisher_compatibility.py
git diff --check
```

The renderer uses the existing Python `sqlparse` 0.4.4 package, resolves final source definitions, folds patches, and verifies pinned
original source checksums and imports the committed routing correction. Twelve lexical/static tests check deterministic rendering,
the pre-DDL unconditional gate, only the exact approved routing-trigger and publisher replacements, no
top-level destructive data writes, exactly one guarded publisher replacement and one committed routing-trigger replacement, the
final RPC signatures/security and hosted CMS adaptations. Negative cases inject an
unapproved publisher replacement, remove the gate,
or insert an existing-data UPDATE and must fail validation.

Six additional offline policy-model checks cover the proposed publisher behavior.
They do not execute the SQL or prove real concurrency, trigger behavior or RLS.

The new disposable PostgreSQL/WASM tests execute the shared copy/publication SQL,
complete-field graph comparisons under lineage, branch-local overrides/resumption,
no-op copies, exact retries, stale plans, authorization denial, failure injection
and the real Edge handler with offline BLS responses. A second run compiles the
rendered function definitions and repeats the behavior tests. It also invokes the
rendered preservation snapshot helper; this caught and corrected a Python quoting
bug that had emitted malformed SQL near `ORDER BY`.

These are function/fixture execution tests, not a full installer transaction,
production-like schema, native concurrent sessions, live providers or API/RLS
rehearsal. Unrelated individual/group RPC bodies are explicit stubs. Frontend
checks and the exact current commands/results are recorded in the checkpoint.
The old six policy-model tests concern the retired proposal and are historical
checks, not evidence for the new publisher.

A trustworthy isolated preservation clone is still missing: the repository has an
empty initial migration and no approved restorable baseline. The existing local
database contains manually installed CMS effects and is not an installation target.
No new backup or restoration was authorized in this task, and the current authorization
does not allow installation execution. Therefore no full installation rehearsal was attempted; only the disposable function fixtures described above were executed.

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

## Native verification update — November 26, 2026

[Native verification and rollout evidence](numerical-refresh-native-verification.md)
now records actual PostgreSQL 17.11/Auth/PostgREST gameplay, authorization,
concurrency and recovery tests. The installer-body rehearsal **did not pass** its
final pinned-runtime check: seven reconstructed group-function definitions differ
from the captured reference. All failed installation work rolled back. Neither
that reference nor the unconditional release gate was changed. Earlier statements
that no native environment or isolated restoration test was available refer to
prior checkpoints; no hosted installation or hosted recovery is established.

### Seven-function hash resolution — November 26, 2026

Renewed read-only hosted catalog inspection confirmed all seven original group
hashes and permissions. The native reconstruction had normalized CRLF function
body endings to LF. The fixture now preserves the captured bytes after proving
complete normalized-definition and authorization equality. No approved hash,
hosted reference, installer SQL, original migration or release gate changed.

The corrected disposable **installer body** passes runtime/preservation checks,
receipt verification and archive restoration. The subsequent real native API,
concurrency, worker and individual/group gameplay suite also passes against that
installed body. This does not verify the unedited production precondition prefix:
the synthetic target still rejects the original artifact, and the unconditional
gate stays intact. See the updated [native evidence](numerical-refresh-native-verification.md)
for exact scope, artifacts, read-only connection evidence and rollout limits.
