# Native numerical-refresh verification and rollout checkpoint

November 26, 2026. **Not release-ready; the seven runtime hash discrepancies are resolved.** Renewed read-only hosted catalog access confirmed the original hashes and permissions. The corrected disposable fixture preserves the exact captured function bytes; the installer body now passes runtime, preservation and receipt verification. The original gated artifact still rejects execution. No existing database was modified, and no production backup, restoration, deployment, schedule change, commit or push was performed. Earlier no-hosted-access/failing-rehearsal statements below describe the preceding checkpoint.

## Seven-function resolution from renewed read-only access

The connection reported `supabase_read_only_user` for both session and effective role, PostgreSQL 17.11, database `postgres`, and transaction/default read-only enabled. It is not a superuser, has RLS bypass for inspection, and has neither DML privilege on `public.content_versions` nor CREATE privilege on `group_private`. Every hosted query used an explicit `BEGIN TRANSACTION READ ONLY`; no application RPC was invoked. Project identity was corroborated by the two expected named cron jobs referencing the known project endpoint. A project-ref setting/Management API identity tool was unavailable; this limitation is recorded in the fixture rather than claiming independent Management API verification.

All seven hosted hashes and relevant owners/ACLs/security attributes match the original captured reference. The sole definition difference is **CRLF versus LF inside function bodies**, including mixed newline bodies produced by earlier patches. Converting hosted CRLF to LF reproduces every previous native failing hash. The fixture loader asserts equality of complete definitions after only that normalization, exact original approved hashes, and identical authorization attributes before loading the exact captured bytes. Actual semantic drift still fails closed. Exact signature matching distinguishes the two-argument host configurator from its separate three-argument overload.

Evidence is saved in `supabase/tests/fixtures/hosted-group-runtime-20261126.json`. `tools/test_hosted_group_runtime_fixture.py` verifies the approved hashes, permissions and all seven prior LF diagnostics; CI now includes this offline check. The original hosted reference, migration history, installer SQL, gate and runtime hashes are unchanged. Only the disposable baseline is corrected.

A corrected body/recovery run passed at `/tmp/cac-native-release-g7ujtlij`. It produced a verified installation receipt with `runtime_hashes_match=true` and `preservation_matches_install_time=true`. A second run at `/tmp/cac-native-release-c2cyibvx` also exercises the real API, concurrency, maintenance worker and gameplay **against the installed artifact body**, not just the original migration reference definitions. See its `installer-results.json` and `api-results.json` for the final completed cases. This remains a synthetic body rehearsal with a fixture-specific prefix, not a passing unedited production installation.

## Executed evidence

The final automated native API run exited successfully. Its private evidence directory is `/tmp/cac-native-release-bp5vfq6u`; `api-results.json` records completed cases. Evidence is temporary, synthetic, restricted to the local user and excluded from Git. It contains no production credentials. Services were stopped by the harness.

| Verification | Actual result |
| --- | --- |
| Native PostgreSQL 17.11, Supabase Auth 2.199.0, PostgREST 16.6 | Started in new private directories; actual database functions, constraints, policies and triggers reconstructed from repository/captured metadata |
| Staff/anonymous/ordinary Auth and maintenance boundaries | Passed genuine JWT/API tests; cross-owner reads/actions denied; direct balance writes denied; staff revocation effective before and after actual token refresh |
| Concurrent edits | Two physical HTTP/database sessions observed blocked in `pg_stat_activity`; one revision update commits, one rejects with `40001` |
| Concurrent edition allocation | Distinct identifiers and edition numbers |
| CMS versus maintenance publication | Exactly one commits; stale contender rejected; no leaked permits/capabilities |
| Concurrent identical maintenance retry | Same committed result; no duplicate publication |
| Failure injection | Exception during finalization rolls back the complete preexisting public/group relational graph and publication/operation records; retry succeeds after removing the test-only fault trigger |
| Converted job/persona API fixtures | Passed copying, editing, reference/deletion protections, generated income, validation, revocation, retry and overlapping saves; source editions remain immutable |
| Actual refresh handler → API → publisher | Passed with **mocked external providers**, real native SQL and real operational claim/receipt tables. Lost committed HTTP response recovers the same publication on retry |
| Individual gameplay | Actual employment, decisions/retries, bill Ignore and Day 30 completion; positive wages and an unpaid obligation |
| Group gameplay | Actual host/member voting, employment, calendar paychecks, independent bills and Day 30 completion with unpaid debt |
| Historical isolation | Later publication leaves prior run, bill and group records/pins unchanged; actual Auth refresh restores the pinned group |
| Publication validation and placeholder | Broken selectable response text blocks publication. A two-persona/two-job edition with no optional scenarios publishes and completes individual Day 30 using the existing null-scenario placeholder |

Synthetic gameplay checks use $10,000 starting cash, $60 clothing and $600 weekly income. Individual final cash is $11,740 (three paychecks); group final cash is $12,340 (four existing calendar paychecks). Both retain a $20 ignored principal plus $3 fee. These are fixture values, not approved production financial baselines. Gameplay functions were not changed.

Additional native runs passed the actor-bound staff publication receipt, read-only preflight review, validator/head rejection and overtaken-draft recovery (`/tmp/cac-native-release-i0syyhlr`). A separate actual gameplay → numerical-worker sequence also passed (`/tmp/cac-native-release-3_f070u1`), proving preservation of all prior public/group relational rows after completed individual/group gameplay and ignored unpaid obligations, rather than checking history only after another staff publication.

The old API fixtures' direct insertion/publication, temporarily unpublishing sources and deleting published content/Auth history have been replaced by protected draft/publication setup and retention until the outer owned cluster stops. Job legacy starting-employment fields are tested only in an unpublished fixture: current publication validation correctly rejects them. The publication suite no longer asserts the obsolete one-persona minimum or a known positive-income group failure. Its replacement executes positive-income gameplay and the existing two-persona minimum/placeholder contract.

Frontend format, lint, typecheck, 777 tests (2 skipped) and build passed. The existing large-bundle warning remains. Provider tests passed across four Node test files. Installer rendering consistency, all 12 artifact checks, six historical publisher **model** tests and `git diff --check` passed. Both PostgreSQL/WASM suites and the rendered-definition suite passed; the rendered suite required rerunning outside the sandbox after Python child-process creation was denied with `EPERM`. WASM results supplement native evidence; they do not establish concurrency.

## Initial installer rehearsal: failed safely before byte reconciliation

Final evidence: `/tmp/cac-native-release-u2_6fx3y/installer-results.json`. The rehearsal command intentionally exits nonzero because final candidate verification fails.

The representative pre-CMS database contains fourteen synthetic editions, original-style content, real Auth users, an actual completed Day 30 run and responses, a separate active run, ignored unpaid obligations and group membership. All were created inside the owned fixture. No migration ledger history was invented.

Three distinct exercises must not be confused:

1. The **unedited installer** rejects this synthetic target at `CMS-INSTALL-PROJECT` because no production endpoint schedule is fabricated. The transaction leaves no CMS installation.
2. The exact unchanged unconditional gate separately raises `0A000` and leaves no CMS schema or receipt. Gate SHA256 remains `7b87d46793b1789d8ff713eec72c8465ef204197c52f5bb9d9356cc6674e30b5`.
3. An explicitly fixture-only **in-memory body exercise** substitutes the prefix through the gate with an exact random owned-cluster assertion. It does not rewrite the repository artifact or captured reference. All candidate body DDL and final checks execute. An injected failure before receipt verification rolls back. Without injection, final verification fails with `CMS-VERIFY-RUNTIME: pinned runtime differs`, also rolling back the CMS schema and receipt. This is **not** a successful full installer or hosted-precondition rehearsal.

The seven differences are in these runtime identities:

- `group_private.build_bill_calendar(group_sessions,uuid)`
- `group_private.configure_host_session(boolean,integer)`
- `group_private.control_session(uuid,text)`
- `group_private.credit_scheduled_paycheck()`
- `group_private.open_due_bill()`
- `group_private.read_session_state(uuid)`
- `group_private.read_session_state_month(uuid)`

`runtime_diagnostics` compares literal approved hashes to reconstructed definitions and prints exact differences without updating either. The captured reference supplies hashes, not complete approved definitions for these seven functions. Successful native gameplay does not establish byte-equivalence or explain whether every difference is formatting or behavior. No hash was regenerated or blessed.

The rehearsal created a private custom-format `pg_dump` archive of **only its own synthetic fixture**, then restored it into another newly initialized native cluster. Recovery comparisons passed for complete application/group/ledger row values, Auth table fingerprints, function bodies/owners/effective function ACLs, constraints and triggers. `pg_cron` must restore into its configured database, `postgres`; an initial attempt at another database correctly failed, so the final test uses a second new cluster. No existing database is reset or overwritten. This proves synthetic logical recovery, not hosted backup availability, PITR, Storage recovery or production-scale restore time.

Fixture failures found and corrected: missing `group_private` schema USAGE; incomplete replay of original table grants including playthrough INSERT; outdated group paycheck expectation; and pre-CMS PostgREST schema-cache reload. Existing authorization/immutability checks exposed these problems; none was disabled to make tests pass.

## Reproduction and environment

`tools/verify_native_release.py` accepts a PostgreSQL distribution directory and optional Auth/PostgREST binary paths, never an external DSN or existing PGDATA. Each run initializes new PGDATA under `/tmp/cac-native-release-*`, with a random ownership marker, Unix-socket-only PostgreSQL and loopback HTTP services. Cron launch is disabled. pg_net is loaded but its worker targets a nonexistent fixture database, preventing network execution. Child services stop even on test failure; private evidence remains for diagnosis.

Native prerequisites used here:

- PostgreSQL server and server headers `17.11-1.pgdg24.04+2`, extracted from signed-repository packages into `/tmp/cac-native-pg`, without system installation.
- Existing PostgreSQL 17 client tools/PGXS under `/usr/lib/postgresql/17`; compiler/make, libpq, curl and sodium headers/libraries.
- Actual `pgcrypto`, pg_cron 1.6.7, Supabase Vault 0.3.1 and pg_net 0.14.0. The last three were built against the exact 17.11 headers and copied only into the extracted distribution. The newer packaged cron binary was rejected after an ABI mismatch; it is not used.
- Official Linux Auth 2.199.0 release (including its migrations) and static PostgREST 16.6 release. Inputs/checksums are recorded in `tools/native-release-inputs.json`; this is fixture provenance, not approval of any production component upgrade.
- Node 24 and existing frontend TypeScript dependency; Python packages in `tools/requirements-native-release.txt`, installed only into `/tmp/cac-native-python`.

Commands used with those isolated prerequisites:

```bash
PYTHONPATH=/tmp/cac-native-python python3 tools/verify_native_release.py --distribution /tmp/cac-native-pg
PYTHONPATH=/tmp/cac-native-python python3 tools/verify_native_release.py --distribution /tmp/cac-native-pg --installer
```

Both commands now exit zero after fixture byte reconciliation. The installer mode separately proves that the unedited candidate refuses the synthetic target, then tests the fixture-only body, recovery and actual post-install API lifecycle. It does not establish that all hosted preconditions pass. No Docker service is needed. Individual older API entry points require `CAC_NATIVE_CONTEXT` produced by a live parent harness, verify its marker/socket and reject missing/foreign contexts before any requests. `--interactive` is a development convenience; the default runner is automated and records failures through its exit status. Preparing binaries remains platform-specific; the test harness does not install system packages or download anything implicitly.

## Explicit rollout checklist — not execution authorization

1. **Seven-function evidence resolved.** Full definitions/ACLs were obtained through renewed read-only access and match the approved reference. No approved hashes changed. The current deployed worker contract remains unverified: this connector exposes SQL catalog reads, not deployed Edge source retrieval. Obtain that evidence separately before coordinated rollout. No manual SQL validation is delegated to the owner.
2. Complete a passing **full** installer rehearsal on that trustworthy baseline, including exact preconditions, preserved data, final receipt verification, re-execution refusal and restoration. The corrected fixture-only body now passes; the production identity/catalog prefix remains unverified and the release gate unchanged.
3. Inventory real associations as confirmed/ambiguous/missing. All unconfirmed values remain CMS-owned. Tax updates with fixed-dollar response claims remain blocked pending approved copy; starting balances and generated income remain excluded. No inference from names or equal amounts.
4. Review the complete release diff, immutable gate status, installer checksum, worker artifact and all direct/repair callers. Original thirteen migrations are references, not a rollout manifest; never replay/backfill them against the hosted ledger.
5. Obtain approval for a production preservation/recovery operation and installation window. Engineering must verify hosted backup/PITR availability, retention, separate restoration, Auth/Storage/external dependencies and recovery ownership before installation. The synthetic archive does not authorize or replace this.
6. Approve and review a **new release artifact revision** only after the remaining compatibility/recovery evidence passes. The current gate stays untouched; it is not an operator acknowledgement switch.
7. Coordinate SQL and worker deployment explicitly. New SQL accepts `cms-numerical-v1` and rejects catalog payloads; the new worker requires `numerical_refresh_state`, `record_provider_observation` and the shared publisher. New worker/old SQL and old worker/new SQL are incompatible. Keep the old/new mismatch interval bounded and approved; do not assume current hosted worker code or change schedules without authorization. Failed requests must preserve the usable publication. Do not roll back by restoring catalog reconstruction or dropping installed CMS state.
8. Following separate authorization, engineering executes the reviewed installation and owner-only receipt checks, deploys the matching worker, verifies request authentication, dry-run non-mutation, observation persistence, enabled association projection and exact retries. Verify intended selectors and representative gameplay on the approved environment. Confirm scheduled refresh remains functional without creating test editions in production.
9. Observe the first authorized routine refresh and audit/provenance receipt. On failure retain the last usable edition, reject stale work and use the reviewed forward repair or recovery procedure. Do not delete historical editions, responses, unpaid obligations or audit history.

## Evidence limits and approval boundary

The native stack uses genuine PostgreSQL/Auth/PostgREST; its small loopback gateway is not Kong. Realtime, Storage, hosted Edge runtime/network delivery, real provider availability, real schedules, hosted database drift and production-scale behavior are unverified. The worker test transpiles the actual handler with a minimal Deno adapter and offline providers; it is not an Edge deployment test.

The seven hash discrepancies are closed without changing gameplay or approved hashes. **Installer release verification remains incomplete**, because the full production identity/catalog prefix and deployed worker contract are unverified. Production backup/restoration, gate revision, installation, worker deployment and schedule changes remain separately unauthorized. Approval of product ownership decisions does not need reopening.
