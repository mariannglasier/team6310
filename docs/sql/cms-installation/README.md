# Manual hosted CMS installation

**Prepared for review. Hosted execution is blocked.** Step 01 still contains the original unconditional safety gate. Leave it intact. Obtain separate approval for the gate's release disposition, the hosted preflight, the backup, and the worker cutover before using SQL Editor. The follow-on files are ready for disposable testing and review.

## File order and expected results

Open the verified project's SQL Editor as `postgres` in database `postgres`. After approval, paste and run **one whole file at a time**, including its transaction and final result. Keep a record of the filename, checksum, operator, UTC time and result. Use the read-only progress file after each committed step and before opening the CMS or resuming any writer.

| Order | File | Starting state | Success |
| --- | --- | --- | --- |
| 01 | [CMS foundation](../install_cms_on_existing_database.sql) | The exact reviewed pre-CMS hosted baseline. The current file is gated and must stay a review artifact until separately approved. | Receipt `cms-hosted-install-v1`, `runtime_hashes_match = true`, `preservation_matches_install_time = true`. |
| 02 | [Numerical staff management](02_numerical_staff_management.sql) | Verified step 01 only. No staff or later numerical objects. | `02 · committed and verified`. Calculation selection, draft connection changes, field reads and fact source preview are installed. |
| 03 | [Numerical review read models](03_numerical_review_read_models.sql) | Verified steps 01–02 only. | `03 · committed and verified`. Overview and audit/history review are installed. |
| 04 | [Numerical source evidence](04_numerical_source_evidence.sql) | Verified steps 01–03 only. | `04 · committed and verified`. Current frontend field details and provider evidence are installed. |
| After each step | [Verify installation progress](verify_installation_progress.sql) | No writes since the foundation snapshot. | Foundation receipt, both true verification flags, and `last_verified_stage` equal to the completed step. A complete installation reports `4`. |

The progress file starts a read-only transaction. It checks the foundation receipt, the expected order, the function bodies, argument contracts, selected function attributes and grants, the association status constraint and the wage geography trigger. It raises an error on incomplete or unexpected stage objects. The stage number is derived from verified catalog state. Steps 02–04 create no extra tracking table or migration ledger entries. The original foundation receipt remains immutable. The checks intentionally reject changes from the foundation preservation snapshot. Run them before writes resume and retain their output as installation evidence.

The staged files use the original migration bodies under their own transactions with pre- and post-checks. They share the publication advisory lock and request PostgREST cache reload on commit. Each later step has a five-second lock timeout and a 45-second statement timeout. Allow time for the SQL Editor to return. These limits do not guarantee a particular Dashboard runtime. Avoid running during active authoring, gameplay or refresh. Stop if a real rehearsal shows any file cannot fit the planned window. The local archive display helper and replay fixture are outside this installation.

## Before the window

- Verify the project, PostgreSQL version, owner role, reviewed artifact checksum and fresh read-only catalog preflight. Compare the actual 85 routine definitions, roles, ACLs, RLS, existing guards and captured application catalog, not just migration timestamps. Check heads, duplicate edition numbers, allocation capacity and partial state. Stop on drift. The November 27 audit is a baseline, not a current connection check. [Hosted audit](../../investigations/pre-migration-numerical-cms-safety-audit.md)
- Record a recoverable UTC backup/PITR point and confirm retention, restoration permissions, data-loss tolerance and a named recovery operator. Test restoration on an isolated target with external effects disabled. Verify Auth and staff, roles and ACLs, schedules and configuration, and separately recover any Storage object bytes. Record the measured recovery time. Preserve evidence securely. [Recovery plan](../../investigations/hosted-cms-manual-migration-plan.md#backup-and-recovery-checklist)
- Capture baseline row counts and ordered fingerprints for editions and heads, scenarios, choices, fact copy, jobs and wage metadata, prices, expenses, pins, responses, bills and obligations, existing refresh history and migration ledger. Verify existing individual and group runtime fingerprints separately.
- Agree on a quiet window covering **all** steps and their verification. Confirm there are no in-flight or ready legacy operations that can race the new contract. Keep CMS authoring, gameplay writes and refresh writers outside the installation interval through an approved operational procedure. This package contains no worker, cron, credential or provider changes.

This lightweight prerequisite query is read-only. It corroborates the SQL Editor role, project database and expected absence of CMS before step 01. It does not replace the foundation's full preflight. If step 01 reports an error, the same query helps distinguish an uninstalled target from a possible committed installation.

```sql
BEGIN READ ONLY;
SELECT current_database(), current_user, current_setting('server_version'),
       to_regnamespace('cms_private') AS cms_schema,
       to_regclass('cms_private.installations') AS receipt_table,
       to_regprocedure('public.numerical_refresh_state()') AS numerical_state_rpc;
ROLLBACK;
```

## If a file fails

Stop and keep the original error. Do not run the next file, run a highlighted fragment, or rerun step 01 over a partial installation. If a transaction is still aborted, roll it back in the same session. After reconnecting, run the read-only progress check when a foundation receipt may exist. If the receipt is absent, confirm absence of `cms_private` and review the foundation error. An unexplained receipt or catalog mismatch requires review. A Dashboard timeout does not tell you whether COMMIT happened.

A failed later step rolls back that step. Previously committed steps remain. After the cause is understood and the progress file confirms the exact earlier stage, the authorized operator can retry only the failed step with the reviewed file. If instead the progress file confirms the attempted step committed, record the result and continue from that verified stage. Do not delete rows, drop CMS tables, edit the migration ledger or force a reinstall. An incompatible partial state needs separately reviewed forward repair or recovery approval.

## Final acceptance

With writers still held, confirm progress stage 4 and the foundation receipt. Compare the preserved fingerprints and historical pins, including wage and clothing prices, facts, response history, unpaid obligations and Auth/staff. Confirm no seeded associations, new draft or edition, or changes to schedule or ledger. Check the published admin reader and staff RPC discovery after cache reload. In separately authorized acceptance, verify staff access and nonstaff denial. Do not use live provider refresh as a smoke test. Use the isolated tests for mutation and publication scenarios. [Existing owner verification and recovery instructions](../../cms-existing-database-installation.md#post-install-verification)

The worker must use the reviewed service-only `numerical_refresh_state()`, `record_provider_observation(uuid,text,jsonb)`, and `publish_scenario_source_edition(jsonb)` APIs. Its provider definition contract is `numerical-provider-v1`. The publication envelope is `cms-numerical-v1`, with request ID, source edition, association revision, and exact observations. The database must reject legacy catalog payloads. Verify the actually deployed build, active scheduler target/authentication and pending operation/retry compatibility before allowing refresh. The SQL does not deploy Edge code and cannot make the worker cutover atomic. A worker dry run can still reach providers. Tax stays disabled and no associations are seeded. CPI configuration and fact templates remain future work.

## Reproducing the package and checks

The foundation is unchanged. Run the following locally from the repository root. The staged renderer's `--check` compares generated files without rewriting them. Omit `--check` only when intentionally updating the staged output from reviewed sources.

```sh
python3 -B tools/build_cms_installation.py --check
python3 -B tools/test_cms_installation_artifact.py
python3 -B tools/build_cms_numerical_installation.py --check
python3 -B tools/test_cms_numerical_installation.py
python3 -B tools/test_hosted_group_runtime_fixture.py
node --test --test-isolation=none integrations/game_data/*.test.mjs
```

The owned native harness runs the proposed three stages and the rollback-only staff workflow after the existing foundation body rehearsal. The harness accepts a distribution path, creates new private PGDATA, and checks its marker. It never takes an external DSN. The fixture-only foundation path exercises the reviewed install body while the separate gate check verifies refusal. [Native prerequisites and harness](../../numerical-refresh-native-verification.md)

```sh
PYTHONPATH=/tmp/cac-native-python python3 -B tools/verify_native_release.py \
  --distribution /tmp/cac-native-pg --installer --case numerical_staff_management
```

## Verification recorded for this package

- Offline foundation and staged renderer checks passed. All 12 foundation artifact tests, 3 staged artifact tests, the captured runtime fixture test and 36 offline provider/projection tests passed.
- Sequential rehearsal used fresh, network-disabled PostgreSQL 17.11 containers with private sockets, unique markers, fresh PGDATA, and disabled cron and pg_net execution. The original gate rejected. The fixture-only foundation body passed and the checked-in stages ran unedited. Supabase Auth and PostgREST service processes were not used for this package's native run. SQL role and fixture claim checks covered staff, ordinary authenticated, anonymous and service roles, including private-ledger denial. The rollback-only workflow exercised draft creation, wage confirmation, pause/resume, a manual override and reconfirmation, fact evidence preview, publication without accepted observations, service-role observation/effect publication, exact retry, and old and new wage reads. Workflow changes were rolled back and the application graph was unchanged.
- Timings on the synthetic fixture were 0.192 s for the foundation body, 0.070 s for stage 02, 0.078 s for stage 03 and 0.079 s for stage 04. Injected pre-commit failures rolled back the foundation and each later stage. Out-of-order and duplicate application failed. Progress verification passed after every stage and the graph fingerprints matched. These measurements exclude hosted preconditions, platform overhead and production-shaped lock contention.
- The full native harness's live Auth/PostgREST path and Dashboard runtime are still release checks. Disposable verification does not establish hosted compatibility. No hosted SQL, providers, migrations, schedule changes or deployments were run.

## Changed-file inventory

| Change | Files |
| --- | --- |
| New operator package | `docs/sql/cms-installation/README.md`, `02_numerical_staff_management.sql`, `03_numerical_review_read_models.sql`, `04_numerical_source_evidence.sql`, `verify_installation_progress.sql` in that directory |
| New deterministic tooling and checks | `tools/build_cms_numerical_installation.py`, `tools/test_cms_numerical_installation.py`, `tools/native_numerical_installation.py` |
| Existing disposable harness | `tools/native_installer_rehearsal.py`, `tools/native_release_baseline.py` |
| Pre-existing untracked reports preserved | `docs/investigations/catalog-driven-game-data-dependencies.md`, `docs/investigations/hosted-cms-manual-migration-plan.md` |

The foundation SQL, historical migrations and approved fingerprints are unchanged.
