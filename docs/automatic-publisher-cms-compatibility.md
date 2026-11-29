# Automatic source publication and CMS compatibility

**Prepared design and SQL, November 25, 2026. Not executed or proven compatible.**

The proposed solution is one canonical publication stream: clone the latest edition,
preserve its authored content and graph, and update only explicitly identified source
slots. Keep automatic publication, minimum CMS publication, existing gameplay RPCs,
and the hosted D019 retirement. The installation gate remains unconditional until
the policy decisions and database rehearsal below are complete.

Artifacts:

- [Forward SQL compatibility patch](sql/automatic_publisher_cms_compatibility.sql).
- [Captured hosted publisher, including D019](sql/hosted_publisher_reference_20261125.json).
- [Updated one-file installation candidate](sql/install_cms_on_existing_database.sql).
- [Installation and preservation guide](cms-existing-database-installation.md).

No hosted connection, SQL execution, publication, schedule change, Edge deployment,
backup, restoration, commit or push occurred during this task. Database facts below
come from the earlier authorized discovery; deployed Edge source was not available.

## Why the current systems conflict

The hosted `publish_scenario_source_edition(jsonb)` is a fixed-library builder. Its
captured canonical definition hash is `50aca7c8a1fc0f11ef05891c200d0373`, owner postgres,
ACL `{postgres=X/postgres,service_role=X/postgres}`. Main is not an equivalent reference:
hosted includes the November 19 D019 retirement.

The current publisher copies jobs/personas from the newest published edition, but
recreates scenarios, choices, facts, bills and links from its transport catalog. It
does not carry arbitrary authored graphs, eligibility, evidence, order, statistics
links or support effects. It requires exactly four personas and two startable jobs.
After a legitimate one-persona CMS publication it can fail; after a four-persona CMS
publication it can publish a higher-number regenerated edition that sidelines staff
authoring. It does not physically overwrite the old edition.

CMS uses complete edition snapshots and immutable publications, remapped IDs, saved
revisions, actor-bound retries and a transaction-specific publication permit. Its
approved minimum is one persona, two suitable jobs, and optional scenarios/bills/facts.
No four-persona or fixed-card requirement is added by this proposal.

## Complete current execution trace

These Edge/tool details are verified **repository main source**, not a new inspection
of deployed Edge bundles. Database routine bodies and schedules were captured hosted.

| Path | Current behavior and compatibility consequence |
| --- | --- |
| Monthly cron | Active hosted `refresh-scenario-prices-monthly`, `0 6 26 * *`, GMT, posts to `refresh-game-data` with `dryRun:false` and a Vault-backed token. No job change is proposed. |
| Monthly/manual normal POST | Token authorization; reads UTC month receipt; returns an earlier published result if the same policy already completed that month. Otherwise claims with `claim_game_data_refresh_for_policy`, reads the latest version, price snapshot, jobs and rent cache, then calls `refreshCatalog`. |
| Provider resolution | BLS CPI and wages, RentCast rent allocation, EIA electricity, and Census numerical facts. Dedicated/CPI calculations and carry-forward remain in the existing adapters. Failed providers retain usable prior values; missing required usable values set `ready:false`. |
| Normal live publication | Persists ready/blocked result; `dryRun:false` calls the publisher; afterward PATCHes the monthly receipt to published. These HTTP transactions are not one atomic unit. |
| Normal dry run | Still claims/persists status, fetches providers and can consume/cache RentCast quota. It is not a read-only schema check. No dry run was invoked. |
| Census-only POST | Fetches Census, reads the latest price snapshot, updates nine general fact templates/renderings and calls the same publisher when live. It bypasses the monthly claim path. Existing code does not attach an operation scope to the publisher payload. |
| Manual requests | Follow either Edge path above. A manual normal POST is not a force refresh after that month's same-policy completion. Direct authorized RPC calls bypass that Edge short-circuit. |
| Generated authored-copy repair SQL | Builds a payload from the latest snapshot and reviewed templates/encoding repairs, calls the same publisher, then UPDATEs the returned edition's change_summary. The trailing UPDATE is unsafe on a retry/no-op and incompatible with publication immutability. A corrected call pattern is required below. |
| Direct authorized RPC | Service-role-only ACL plus body role check. Current UUID is md5(full catalog text), with an early return for an already published matching UUID. No CMS reviewed-head/revision binding applies. |
| Other old edition-building SQL | `tools/build-library-edition.mjs` generates an independent development-content installer, not this RPC. It must not be treated as a future maintenance entry point or replayed on the preservation target. |

Current publisher operations: lock `(6310,1115)`, fixed revision/50-card validation,
catalog-derived UUID retry, highest-number published source, max+1 allocation,
new draft, prices/source snapshot, copied jobs/personas, regenerated cards and bills,
fixed persona/job checks, then status/published_at update with `now()`.

The hosted D019 exclusion skips that card during generation; D006 rent bills remain.
The new publisher never generates cards, so D019 cannot return from a stale compiled
catalog. It additionally rejects an enabled D019 in its canonical source; the prepared
CMS preflight rejects reactivation of that retired identifier using an existing
structural finding. Disabled legacy records can remain preserved.

Individual setup selects the highest version_number. Group creation selects latest
published_at, then UUID. Both persist a version pin; existing runs/groups do not reload
the newest edition. Existing scheduled obligations and response choices retain their
original IDs/version. None of these gameplay functions or records is changed.

## Proposed architecture and policy

### Preserve the canonical content graph

Automatic publication copies all twelve edition-owned content tables, omitting generated
columns and remapping every existing owned ID/FK. It preserves narrative, categories,
persona count/descriptions/skills, schedules, flags, next links, facts/evidence/eligibility,
bill timing, statistics relationships and CAC effects. It changes only validated source
slots on **new draft rows**, then publishes atomically. No current or historical edition
is updated. No staff actor or CMS publication permit is fabricated for maintenance.

Separate automatic-versus-authored default lineages were rejected: they would leave
gameplay choosing between diverging catalogs or require changes to gameplay selectors.
In-place updates were rejected because they would alter historical runs. Rebuilding
the compiled catalog was rejected because it discards authored content.

### Explicit bindings and authored overrides

Initial bindings are private metadata reconciled against the current immutable provider
snapshot and deterministic legacy IDs. Later inheritance uses actual CMS/automatic
lineage, never title/name matching. Original household names are frozen rent/tax profile
locators, so renaming a household does not silently change its rent share.

Source slots are choice costs/net tax results and their generated tax response,
expense principal and fee separately, declared BLS wages, the existing starting-balance
override, clothing cost, and source-bound general fact text/kind/URL. CAC facts,
free-form scenario/choice copy, eligibility, fact evidence and schedules are not imported.
Facts use the actual `acs:`, `cpi:` and `eia:` semantic families, not a guessed census prefix.

For each binding compare the current authored value/identity guard with its recorded
baseline:

- Unchanged binding: apply the new validated source value.
- Changed value or meaning: preserve the authored field, record an explicit override,
  and keep fetching/recording its provider observation. Other bindings still update.
- Already overridden: retain that decision; coincidentally equal later values do not
  silently reattach a binding.
- New authored rows without a source rule: preserve them and require source/formula
  setup separately. The publisher never invents a CPI baseline or household mapping.

**Policy requiring review:** retaining an authored override means that field no longer
receives automatic financial replacements until its binding is explicitly reviewed.
This must not become an undocumented exemption from the approved monetary-update
requirements. The candidate records the distinction but does not add a binding editor
or pretend that every arbitrary new expense has an approved source plan. Approve the
override/rebinding policy and initial binding coverage before release. Routine valid
observations do not enter a staff monthly approval queue.

Jobs already have explicit SOC, area and BLS provenance fields. Newly offered BLS jobs
can acquire a binding from those declared coordinates and a matching provider series,
without four-persona assumptions or title matching. Changed coordinates are a new source
identity; a previous binding is retained as overridden. Non-BLS/unmapped jobs remain
authored and need explicit source setup.

### Source snapshots, retries and no-ops

`scenario_edition_prices.source_snapshot` remains the full provider transport catalog
expected by existing workers. It is **not** the authoritative authored content graph.
CMS draft copying receives the latest accepted provider snapshot even when its source
edition is older, preserving its actual relational values and established effective
clothing price. A missing historical price row gets the existing effective-price
fallback, not a new monetary rule. This prevents valid older-source/minimum CMS drafts
from breaking the worker's snapshot lookup.

Each exact payload has a SHA256 request receipt. Check it under the shared lock before
selecting a new source. A retry returns its original result even after another publication;
it does not fork or roll the default backward. The same observations with only newer
check timestamps produce no new edition. Changed accepted observations can produce a
new content-preserving edition even when all affected relational fields are authored
overrides: this advances the worker's immutable carry-forward snapshot without replacing
those authored values.

Known provider bindings for temporarily removed content are still checked as source-only
observations. They can advance that carry-forward snapshot without recreating the removed
rows. Removed/reassigned job coordinates are skipped when the worker no longer requests
their series; a new declared BLS identity has its own binding. This distinction needs
explicit removed-content and coordinate-change tests in the clone.

Stale changed values, lower wage/Census periods, or conflicting values without an ordered
source clock fail atomically. A fresh fetch is required; no stale raw snapshot is committed
as the next carry-forward baseline. Identical values with older clocks are harmless and
do not regress stored clocks. Fact-only scoped requests merge into the current provider
snapshot, preserving its finances. Existing unscoped Census requests still pass through
all slot checks, so they cannot roll unrelated observations backward.

Provider clocks are trusted maintenance metadata, not cryptographic source attestations.
Ambiguous corrections must be retried with a current valid observation/explicit repair
scope; the SQL does not guess revision ordering from prose. Full provider/date coverage
remains a rehearsal/review item.

### Allocation and publication ordering

Both publishers use `(6310,1115)` and the CMS allocator/unique index. Automatic publication
selects the latest source **after** obtaining the lock and operates in READ COMMITTED;
repeatable-read callers must retry instead of using a stale snapshot after waiting.

Both publishers assign `greatest(clock_timestamp(), max(published_at) + 1 microsecond)`
and verify that individual/group selectors identify the new edition. No gameplay selector
is changed. CMS still binds publication to saved revision, validator and reviewed heads;
an automatic publication can overtake a draft, which uses existing recovery behavior.

PostgreSQL READ COMMITTED takes fresh statement snapshots; a lock alone does not refresh
a repeatable-read snapshot. This is why the isolation requirement is explicit.
[PostgreSQL transaction isolation](https://www.postgresql.org/docs/17/transaction-iso.html)

## Exact object changes

**Existing hosted function replaced:** only
`public.publish_scenario_source_edition(jsonb)`. The patch asserts the captured hosted
definition hash, owner and exact ACL first. CREATE OR REPLACE retains the owner/ACL;
the patch asserts them afterward rather than broadening execution access.

**Existing table receiving a new guard:** `public.content_versions`, through
`source_refresh_freeze_version`, rejects changes/deletion of published metadata. This
closes the old repair caller's post-publication UPDATE path. It does not disable the
publisher or modify a published row during installation.

**New private schema:** `source_refresh_private`, with four RLS-enabled tables and no
client/maintenance table/schema grants:

| Table | Purpose |
| --- | --- |
| `receipts` | Exact payload/result, source parent, no-op versus new edition, operation, provider catalog and retained-conflict report; immutable audit. |
| `lineage` | Remapped IDs for automatic copies, compatible with the existing CMS lineage families. |
| `bindings` | Per-edition source slot, expected value and meaning guard; initial metadata only, no application content. |
| `observations` | Operational latest accepted clocks/value and sticky authored-override state. This is mutable source-check state, not published simulation content. |

New private functions:

```text
capture(jsonb,jsonb)
project(jsonb,jsonb)
ancestors(uuid,text,uuid)
choice_positions(uuid)
ensure_snapshot(uuid,uuid)
resolve_bindings(uuid)
register_wages(uuid,jsonb)
freeze_published_version()
```

All are revoked from PUBLIC, anon, authenticated and service_role. The existing
security-definer publisher and staff CMS RPCs invoke them as trusted owner code.
`source_refresh_receipt_immutable` protects receipts with the existing CMS audit helper.
No new exposed RPC, worker identity, permission bypass, schedule or ledger entry is added.

**Prepared CMS definitions adjusted in the one-file installer:**

- `cms_create_draft`: inherit presentation order through automatic ancestors and ensure
  a provider snapshot for historical sources. Never manufacture a CMS maintenance actor.
- `cms_delete_draft` and preflight's history traversal: treat that draft's own fallback
  price-binding metadata as authoring metadata, clean it on draft deletion, and retain
  all actual public/private gameplay dependency checks. Otherwise a historical-source
  draft's legitimate metadata would block its own publication/deletion.
- `cms_publish_draft`: strictly monotonic completion timestamp and READ COMMITTED check.
- `cms_publication_preflight`: retain D019 retirement. Persona/job/scenario/bill/fact
  minimums and optionality are unchanged.
- `cms_private.content_guard`: freeze all published owned content, including automatic
  descendants and legacy tables not previously covered uniformly, while retaining
  staff-only edits for CMS drafts. New automatic drafts remain writable by maintenance;
  no historical row is changed to establish this protection.
- Runtime/installation verification: pin the proposed publisher identity, verify its
  unchanged permissions and new guard, and record the sole approved old/new function
  difference explicitly. Both raw before and after snapshots remain in the receipt.

These are edits to an **unexecuted installation candidate**, not updates to hosted CMS
functions. No existing employment, group, price-reader, paycheck, bill or Explorer
function is replaced. The known fixed-$60 group behavior remains a separate issue.

## Generated repair SQL and other callers

The old repair artifact must not be reused unchanged. Its trailing UPDATE now aborts
the entire transaction, including any publication, rather than changing old metadata.
Prepare reviewed fact corrections in the payload, then call using this pattern:

```sql
-- REVIEW PATTERN ONLY. This invokes publication; do not run on hosted now.
-- The full payload/fact changes must be separately reviewed.
payload := payload || jsonb_build_object('_source_request',jsonb_build_object(
  'operation','source-fact-repair',
  'checked_at',clock_timestamp(),
  'change_summary','Reviewed correction to source-bound fact renderings'));
vid := public.publish_scenario_source_edition(payload);
-- No UPDATE of the returned edition, including on retries/no-ops.
```

A source-fact repair updates only still-bound numerical general facts. Free-form authored
scenario/CAC copy belongs to the CMS; it cannot be silently restored from compiled
templates. This is a necessary caller restriction, not an import-only refresh workflow.
The main-side generator is not on this branch; no merge or tool deployment was performed.

An optional `_source_request.operation='census-facts'` narrows a request to ACS bindings.
The deployed Census worker can continue without it using the conservative checks, but
its deployed source and regression behavior still need verification. Normal monthly
and manual calls keep the existing signature and request body. No Edge deployment is
required to change that RPC signature; caller preparation is still required for repairs.

The existing monthly receipt PATCH remains non-atomic with SQL publication. A failure
after SQL commit can leave a blocked/ready receipt; retry the same payload to recover
the committed result. A receipt's reported version is not the canonical-head selector.
The existing same-month policy short-circuit remains; changing it is not part of this work.

## Isolated testing and verification plan

**No SQL tests have run.** No trusted restorable hosted clone exists yet. The existing
local CMS database is not an experimental target. Backup creation/restoration and
execution tests need separate authorization and a contained compatible environment.

Use a verified preservation clone with native Auth/roles, actual hosted publisher,
captured constraints/permissions and no hosted links, credentials or outbound jobs.
Install the candidate CMS plus this patch in one reviewed test transaction after
separately authorizing a test-only gate change. Never edit out the gate in the release file.

| Case | Required assertions |
| --- | --- |
| Refresh → CMS | Refresh source values, publish an authored revision; old source edition unchanged; authored revision selected by both modes. |
| CMS → refresh | Change narrative, choice text, expenses/timing, eligibility and order; refresh prices/wages; preserve all non-bound values/relationships and report authored bound-field conflicts. |
| One/two/three/four personas | Each approved minimum edition can refresh with its two jobs and optional empty content. Provider transport may still contain four legacy profiles; it creates no extra personas. |
| Historical sources | Copy edition 1/2 without prices; correct provider snapshot/effective fallback, successful later wages/clothing refresh. Map any old unbound expenses only after source review. |
| Consecutive refreshes | Three or more updates inherit bindings, graph and editor order through automatic and CMS ancestors; no progressively lost content. |
| Removed content | Source-only observations advance without restoring removed personas, choices, expenses or general facts. A CAC-only fact set must not be mistaken for a missing general row to update. |
| Reassigned jobs | New SOC/area gets the declared matching series; old binding cannot apply another area's observation or prevent the new series from refreshing. Provider failure retains the declared usable wage. |
| No-op/override-only | Check timestamps alone create no edition; a changed observation with a preserved authored override advances source snapshot without changing that field. |
| Failures | Malformed money/URLs, missing bindings, old clocks/periods, source failure without usable carry-forward, FK/check errors and injected failure after cloning leave no new publication/receipt/orphan data. |
| Retries | Exact request before and after an intervening CMS publication returns the original result once; no receipt deletion or duplicate content. |
| Census/repair | Scoped merge cannot regress finances; unscoped current Census route safe; old repair trailing UPDATE rolls back; revised summary-before-publication path safe on retry/no-op. |
| Default selection | Query both real selector orderings after each publication and tied-clock simulation; they agree on the intended head. |
| Active pins | Existing individual/group sessions, responses, unpaid bills and content fingerprints unchanged after new publications. |
| Concurrent publication | Two real sessions: CMS holds lock first, refresh holds it first, duplicate refreshes, lock timeout, repeatable-read rejection, stale CMS heads and overtaken recovery. Assert both final heads, unique numbers and complete receipts. |
| Security | anon/nonstaff RPC denial, service publisher allowed only through existing grant, no direct private access, no maintenance write into CMS versions, immutable old editions and receipt audit. |
| Existing gameplay | Individual edition clothing price and six-bill cap; group fixed $60, paychecks and bills; refresh restoration, endings/replay; Explorer unchanged. |

Preservation tests must compare normalized logical graphs through lineage, not merely
counts. Record every non-bound column before/after, generated job income, relationships,
choice order and old-edition fingerprints. Freeze/inspect actual private source slots
and clock vectors; do not assume seeding works because the SQL tokenizes.

Offline checks performed:

```bash
python3 tools/build_cms_installation.py --check
python3 tools/test_cms_installation_artifact.py
python3 tools/test_publisher_compatibility.py
git diff --check
```

The policy model covers both publication orders, one-to-four personas, consecutive
refreshes, overrides, failure/no-op/retry, default ordering and old pins. It is an oracle
for future SQL tests, **not execution of the SQL implementation or a concurrency proof**.
Lexical checks enforce the retained gate, one guarded existing-function replacement,
captured hosted identity, no schedule disabling and the final standalone composition.

## Remaining decisions and release prerequisites

1. Approve explicit authored override/rebinding policy and required source coverage for
   new monetary fields. New household rent/tax profiles and custom expense formulas
   cannot be inferred from text or persona count.
2. Reconcile actual seed bindings against hosted source snapshots in a clone. A mismatch
   deliberately aborts; the discovery did not capture every raw provider snapshot.
3. Verify actual deployed worker bundles and prepare the repair-generator caller change.
4. Validate all source clocks/periods and same-period correction behavior with real
   provider fixtures; current adapters are the trust boundary.
5. Compile and execute the SQL, including row-copy dependencies, seed projections,
   exact predicted PostgreSQL publisher hash and permissions. No parser/rehearsal claim
   follows from the offline checks.
6. Demonstrate backup/restore recovery and complete the real-session tests above.

The updated installer contains the complete proposed patch behind its original gate.
It checks the old hosted identity before replacement and predicts the new canonical
definition from the captured formatter/header plus the literal proposed body. It never
regenerates a runtime approval from whatever happens to be installed. Preservation
comparison permits exactly that checked function-body difference and the new immutable
version guard; all other existing rows, functions, ACLs, policies, schedules and ledger
records must match. The gate is not removed by the renderer or any test.

This is a concrete compatibility implementation proposal with remaining proof and
policy requirements, not authorization or evidence to install it on the preservation target.
