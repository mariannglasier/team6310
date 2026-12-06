# Hosted CMS upgrade for CPI and fact text replacement

Use this package on Supabase project `uucneyuspeqpygiucfvr`, where the four CMS installation stages and Popup Events are already installed. The earlier CMS installer and its progress verifier are for the original installation.

## Run the upgrade

1. **Pause refresh.** In the correct Supabase Dashboard project, open **Cron → Jobs**. Disable `refresh-scenario-prices-monthly` with its active toggle. Keep the job and its existing schedule, command, and authentication. Check the job's history and the `refresh-game-data` Edge Function logs for any invocation still in progress. The Cron request can finish before the Edge Function does. Stop manual refreshes and hold staff editing and gameplay writes for the window. [Supabase Cron](https://supabase.com/docs/guides/cron/quickstart)
2. **Save a fresh backup.** Back up the current database after writers are quiet, including schema, data, roles/grants, and migration history. Use your [manual export guide](../../Manual-Database-Backup-Guide.md) and keep the files private. Save the currently deployed Edge Function source separately. A backup from before Popup Events and CMS activity omits later records. Confirm the export completed and that you have a restore procedure before proceeding.
3. **Check the starting state.** In the same project's **SQL Editor**, use the `postgres` role. Open [verify.sql](verify.sql) locally, paste the entire file into a new query, and run it. Expect **Expected pre-upgrade schema**, `cms-numerical-v1`, `runtime_hashes_match = true`, `cron_active = false`, and both activity counts at zero. Save the output for comparison.
4. **Run the SQL.** Open [upgrade.sql](upgrade.sql) locally. Paste the entire file into another new SQL Editor query and click **Run** once. Wait for **CMS CPI and fact upgrade committed**. All updates run in one transaction. The script checks the starting state and compares fingerprints of retained content and gameplay rows before committing.
5. **Verify in a new query.** Run [verify.sql](verify.sql) again. Expect **CMS CPI and fact upgrade verified**, `cms-numerical-v2`, and matching runtime hashes. Compare the edition, playthrough, group-session, workspace, and popup counts with step 3.
6. **Deploy the matching Edge Functions with Cron still off.** Deploy `refresh-game-data` and `preview-scenario-fact` from the reviewed merged checkout, with their shared imports. Use the existing Supabase CLI login and these commands from the repository root, or your established deployment procedure. [Supabase Edge Function deployment](https://supabase.com/docs/guides/functions/deploy)

   ```sh
   supabase functions deploy refresh-game-data --project-ref uucneyuspeqpygiucfvr
   supabase functions deploy preview-scenario-fact --project-ref uucneyuspeqpygiucfvr
   ```

   In **Edge Functions**, confirm both deployments succeeded. Check the deployed worker source or compare the downloaded bundle to the reviewed checkout. In the v2 path, `maintenance-refresh.mjs` sends the state’s contract and `configuration_fingerprint` to `publish_scenario_source_edition`. The fact preview has its own signed-in staff check. Keep the existing function authentication settings and provider credentials. A refresh test or dry run can contact providers.
7. **Reopen and resume.** With the matching CMS build, reopen an existing draft and check the CPI selector, the fact wrench, and Popup Events. Then re-enable the **same** Cron job using the active toggle. Confirm the job is enabled with its original timing and check its next normal run in Cron history and Edge Function logs. The SQL and the new worker keep using the existing job.

## If anything fails

Keep Cron off. Save the result or error. On an error, disconnect, or timeout, run **verify.sql** in a fresh query before doing anything else. If it reports **CMS CPI and fact upgrade verified**, the upgrade committed. If it reports **Expected pre-upgrade schema** with the same counts, investigate the failure and retry the full file only after the cause is resolved and the original query is no longer running. For any other result, stop for review. Running a highlighted fragment, altering the migration ledger, or rerunning the old installer can leave the schema incompatible.

## Scope and verification

The package keeps existing edition and gameplay data, CMS workspaces, and popup rows. It retires the obsolete choice-order, draft receipt, lineage, and numerical history tables. The script stops if numerical associations or provider/history records have appeared since the audit. The old association audit events and other retired CMS bookkeeping should be kept in the backup if needed later.

The script includes the clothing editor and choice eligibility correction. The separate configured-bill-schedule/optional-facts and unaffordable-ending migrations remain outside this CPI and fact upgrade. The already installed publication-review route optimization and Popup Events are prerequisites. The archived wage fixture helper remains local, and tax automation stays disabled.

Rehearsal used PostgreSQL 17.11 in an isolated, network-disabled container, a schema-only hosted backup, and synthetic edition, playthrough, group session, draft, and popup records. The final upgrade SQL refused an active Cron job, rolled back fully after an injected failure just before commit, committed in 0.23 seconds on the fixture, and rejected a second application. The verifier confirmed the v2 schema and identical counts after commit. The general CPI publication and ACS geographic cache tests also passed. Hosted SQL Editor timing, backup recoverability, Edge deployment, and live provider behavior remain operator checks.

To check deterministic rendering, run `python3 tools/build_hosted_cpi_fact_upgrade.py --check`.
