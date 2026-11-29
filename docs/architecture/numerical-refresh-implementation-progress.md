# Numerical refresh implementation checkpoint

November 26, 2026. The maintenance path now runs end to end in an isolated PostgreSQL 17.5/WASM fixture, including the actual Edge handler with offline HTTP. This is implementation progress, not a completed installation rehearsal or deployment approval. No existing database was contacted or modified. No complete installer was executed, schedules changed, provider requests made, deployment performed, commit made or push performed.

## Implemented

- Shared relational copy, validation and publication finalization. Public staff RPCs retain their unconditional staff check. Maintenance requires service_role with a null Auth UID, READ COMMITTED, and an unexposed capability bound to the exact target/source/operation/transaction. Publication audit has a separate maintenance principal and nullable actor, without staff impersonation.
- The automatic publisher now rejects legacy catalog payloads and uses `cms-numerical-v1`: explicit request UUID, published source UUID, association revision and immutable observations. It copies the relational graph, projects confirmed numerical changes, compares complete rows under lineage, runs shared preflight and atomically publishes/audits. Verification runs before and after finalization. Exact retries return the original result, including after intervening publications; conflicting identities and stale plans fail.
- Durable, edition-local associations, revisions, override/resumption state, observation/effect provenance and operation receipts. No associations are inferred or seeded. Staff confirmation is draft/revision protected; source definitions and wage coordinates must be explicit. Calculation definitions are pinned, including rent household/ZIP parameters and indexed baselines. Configuration drift disables the association until reconfirmation.
- Only the six approved fields are writable. Starting balances, hours, generated income, facts/prose/source presentation, schedules and relationships remain outside maintenance write authority. Generated income changes only through PostgreSQL. Unchanged saves preserve ownership; changed values create sticky branch-local overrides. Coordinate/household/reassignment changes invalidate associations. Deleted destinations stay missing. Published editions and content are immutable, including legacy editions.
- Wage observation years are tracked through accepted operation history along edition ancestry, including no-op checks. The worker uses that freshness floor without modifying the authored `jobs.wage_year`; older observations cannot replace newer accepted values.
- Tax writes require approved amount-neutral response copy. Existing paid-tax refund-minus-fee arithmetic is retained as an explicit calculation; net/fee projections need both approved associations and observations. No real tax association or copy approval is installed. The updater never rewrites response text.
- Provider mathematics remains in `refreshCatalog`/`refreshWages`. The real worker takes an early numerical-only path, before catalog narrative construction. Census-only requests record observations without changing authored facts. Valid independent fields can refresh when another provider is unavailable; unavailable fields retain their effective values. A dry run writes no CMS operation/content/observation state. Existing provider cache/claim behavior remains operational metadata.
- Lost publication replies retain and recover the exact ready payload. No-op observations allocate no edition. The two legacy builders and live job-only BLS staging fail closed, and historical SQL remains preserved. Shared lifecycle guards reject legacy direct edition creation/publication and post-publication repair writes.
- The single-file installer now materializes these final definitions, not the old `source_refresh_private` proposal. Hosted assertions, captured evidence, D019 retirement and the committed individual routing correction remain. The unconditional gate is byte-identical (SHA256 `7b87d46793b1789d8ff713eec72c8465ef204197c52f5bb9d9356cc6674e30b5`). No hashes were taken from an existing database. The rendered publisher's literal hash prediction is checked against its compiled fixture definition.
- Executing the rendered snapshot helper exposed an existing Python quoting defect near `ORDER BY`. The generator now preserves the SQL quotes, and the helper passes execution tests. Graph comparison uses JSONB multiset equality rather than text sorting, preserving duplicate rows and numeric equality across harmless scale differences.

The validator identifier is now `cms-shared-publication-v1`. Staff and maintenance use the same validator/finalizer; the approved two-persona minimum, committed eligibility/placeholder behavior and actual capped individual bill schedule are retained. Group gameplay functions are not replaced.

## Actual changed files

Database implementation:

- `supabase/migrations/20261126045554_shared_content_copy.sql`
- `supabase/migrations/20261126051857_numerical_maintenance_publication.sql`

Worker/provider boundary and retired authorities:

- `supabase/functions/_shared/game-data.mjs`
- `supabase/functions/_shared/numerical-refresh-plan.mjs`
- `supabase/functions/_shared/maintenance-refresh.mjs`
- `supabase/functions/refresh-game-data/index.ts`
- `tools/build-library-edition.mjs`
- `tools/build-authored-copy-edition.mjs`
- `integrations/bls_oews/bls_oews_sync.py`, `supabase_client.py`, `tests/test_sync.py`
- `.github/workflows/bls_oews_sync.yml` (manual diagnostics forced read-only; no schedule changed)
- `README.md`, `docs/api.md` (retired staging instructions reconciled)

Tests and reproducibility:

- `integrations/game_data/numerical-refresh-plan.test.mjs`
- `integrations/game_data/maintenance-refresh.test.mjs`
- `supabase/tests/shared-content-copy.test.mjs`
- `supabase/tests/numerical-maintenance.test.mjs`
- `supabase/tests/fixtures/refresh-worker.mjs`
- `supabase/tests/package.json`, `package-lock.json`, `.gitignore`
- `.github/workflows/ci.yml` (offline isolated-test job; no deployment steps)

Installer and UI audit identity:

- `tools/render_numerical_maintenance.py`
- `tools/build_cms_installation.py`
- `tools/test_cms_installation_artifact.py`
- `docs/sql/install_cms_on_existing_database.sql`
- `docs/cms-existing-database-installation.md`
- `frontend/src/services/cms.ts`
- `frontend/src/pages/admin/dashboard/ScenarioWorkspace.tsx`
- `frontend/src/pages/admin/dashboard/ScenarioWorkspace.test.tsx`
- This checkpoint.

The original thirteen migrations, committed routing fix/migration, captured hosted reference, historical compatibility patch, investigation documents and user-maintained startup guide were preserved.

## Verification and reproduction

Use Node 24. Install frontend dependencies normally, then `npm ci --prefix supabase/tests`. The SQL test package pins `@electric-sql/pglite@0.3.14`; `SHOW server_version` reports **17.5**, and tests reject other PostgreSQL major versions. Earlier exploratory runs used 0.6.0/PostgreSQL 19; the final tests are repeated on 17.5. The old `/tmp/cac-refresh-test-deps` override is no longer the recommended dependency source.

```bash
node --test integrations/game_data/*.test.mjs
python3 -m pytest integrations/bls_oews/tests -q
npm --prefix supabase/tests test
npm --prefix supabase/tests run test:rendered
python3 tools/build_cms_installation.py --check
python3 tools/test_cms_installation_artifact.py
python3 tools/test_publisher_compatibility.py
git diff --check
```

`test:rendered` launches a Python reader requiring `sqlparse==0.4.4`, then compiles the final installer function definitions into the disposable fixture and repeats the behavior tests. It does not execute the installer transaction, gate, catalog preconditions or installation receipt. It separately invokes the preservation snapshot helper and checks the publisher hash prediction. The legacy publisher compatibility test remains a historical proposal/model test, not execution evidence for the replacement.

Actual SQL coverage includes all six destinations; equal-valued rows with differing numeric scales; duplicate-text choices; complete twelve-table/FK/lineage preservation; explicit choice order; custom/disabled/D019 metadata; generated income; no-op maintenance copy; two-persona minimum; staff/maintenance separation and real role permission denial; sticky sibling-local overrides/resumption; protected cleanup; exact and conflicting retries; stale heads; READ COMMITTED enforcement; stale wage observations; injected projection/finalization failures and rollback; unchanged historical source, run/group pins and unpaid obligations. The real Edge handler receives offline BLS responses, publishes through the real fixture SQL, loses its response and recovers the committed receipt.

Frontend verification includes formatting, lint, type checking, tests and build. The new audit-label test initially reused an editor-opening helper that expected editable content; it was corrected to open the read-only published view. Final full frontend verification passed: format, lint, type checking, 777 tests with 2 skipped, and build (the existing chunk-size warning remains). The BLS Python suite passed 54 tests, including retired CLI/HTTP-write denial; its dependencies were installed only in `/tmp/cac-refresh-python-deps`. Provider/projection tests passed 33 cases across four files. Twelve artifact tests and six historical proposal/model tests passed. Both normal and rendered PostgreSQL 17.5 fixture runs passed; CI configuration was updated but remote CI was not run.

## Remaining evidence and rollout boundaries

- Native multi-session locking/concurrency and full Supabase JWT/API/RLS behavior are not tested. The fixture uses captured columns/keys/FKs and actual CMS SQL, but explicit stubs for unrelated gameplay RPC bodies and incomplete production CHECK/default/trigger coverage. It does not demonstrate a full individual/group playthrough or full target-schema installation. PostgreSQL 17.5/WASM is not the captured hosted PostgreSQL 17.11 environment.
- Older `tools/test_*_local_api.py` fixture builders still contain direct legacy edition creation and published-row cleanup. They were not executed and are incompatible with the new immutable lifecycle; convert them within the separately isolated API harness before that regression phase. Do not run them against an existing database.
- Native server binaries are absent. A read-only Docker check, repeated outside the sandbox, found no daemon socket at `/home/roger/.docker/desktop/docker.sock`. No containers or existing databases were inspected or changed. A separately isolated native PostgreSQL/Supabase fixture is required for true concurrent sessions and API/recovery testing.
- No deployment state was inspected. Real association inventory/approval and affected tax-copy approval remain disabled tasks, not blockers to the completed independent infrastructure. No association may be inferred from matching names, amounts or catalog presence.
- SQL and the new worker have a new payload contract. A future rollout must coordinate the reviewed SQL and worker changes; an old deployed worker sending a catalog will fail closed. No deployment is authorized here, and the installer gate remains mandatory.
- Existing fact presentation, job metadata and `scenario_edition_prices.source_snapshot` remain authored/historical values. Fresh observations and effective-value provenance live separately. The unchanged legacy `get_edition_price_updates(uuid)` still reads that historical snapshot; it must not be represented as a view of new maintenance observations. No repository frontend caller currently uses it. Any future presentation change needs review under the ownership contract.
- Full preservation-clone installation, verified backup/restoration, complete gameplay regression and hosted reconciliation remain separate prerequisites. The captured reference and runtime contract must not be refreshed from an arbitrary database to bypass drift.

## Native verification follow-up — November 26, 2026

The subsequent engineering phase established actual native PostgreSQL 17.11,
Supabase Auth and PostgREST tests, converted immutable API fixtures, concurrency,
worker retry, authorization and individual/group Day 30 verification. Those tests
passed. A disposable installer-body rehearsal and independent archive restore were
also executed; the installer still **fails** pinned group-runtime verification and
its unconditional gate remains byte-identical. The earlier native-environment
limitations above describe the preceding checkpoint, not current availability.
See [the native verification evidence and explicit rollout checklist](../numerical-refresh-native-verification.md)
for exact executed evidence, failures, remaining baseline limitations and separate
approval requirements. No existing/hosted database, schedule or deployment changed.

### Seven runtime hashes resolved — November 26, 2026

The user renewed read-only hosted access. The seven original group-function hashes
and permissions are unchanged; discrepancies were exclusively CRLF/LF function
body bytes in the reconstructed native fixture. Exact definitions are retained in
`supabase/tests/fixtures/hosted-group-runtime-20261126.json`; fixture loading checks
complete normalized equality, original hashes and authorization before preserving
the captured bytes. No approved hashes or implementation SQL were changed.

Both native reference-migration regressions and actual installed-body regressions
passed. Installer-body verification now produces a valid receipt and matching
runtime/preservation checks, and synthetic restoration passes. Hosted reads used
explicit read-only transactions; no hosted write or application RPC was invoked.
The unconditional installer gate remains byte-identical, and the full production
precondition prefix/deployed worker contract remain outside this successful body
rehearsal. Updated evidence and remaining approvals are in the linked native report.
