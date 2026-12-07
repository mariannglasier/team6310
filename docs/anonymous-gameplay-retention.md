# Anonymous gameplay retention

The approved policy uses 30 days of meaningful inactivity. Starting or reopening an individual run and saving gameplay progress count as activity. In a workshop, enrollment, votes, and changes to session state count as activity. Background session refresh and group polling leave the retention clock alone. Existing gameplay rows get a 30-day grace period when the migration is installed.

- Expired active individual runs owned by anonymous users, including ownerless active individual runs, are deleted with their responses, expenses, and dependent gameplay records.
- Completed and early-ended individual runs keep their responses and expenses after the owner link is cleared. Their eligible answers continue to contribute to the protected results-screen comparison. Comparisons use terminal individual runs and preserve the existing scenario, edition, household, assistance, and own-run exclusion rules. No cleanup of terminal individual histories is scheduled.
- An abandoned unfinished workshop is deleted along with its linked runs, memberships, votes, and gameplay records. Current workshop memberships and open debriefs protect associated Auth identities from scheduled deletion. Participant IDs remain linked to their votes if Auth is removed independently.
- Closed group sessions keep their game outcome. Vote rows expire 30 days after closure. While available, votes appear in the existing host and participant debrief. The migration makes no change to administrative access.

## Operator rollout

The migration was prepared for local development. Hosted rollout and scheduling require a separate operator action. Deploy the database migration before deploying the frontend that calls the activity RPC.

The December 7 hosted preflight found a different migration ledger from the repository. Main has duplicate versions `20261207120000` and `20261207180000`. Hosted already records the Explorer migrations at `20261207181430` and `20261207184547`. It also has CMS edition-deletion objects without the corresponding repository migration version in the ledger. Use a reviewed, target-specific migration manifest. A blanket `db push --include-all` could replay installed changes. On a baseline where neither feature exists, run retention before published edition deletion, which patches `retention_private.stamp_run()`.

The retention job operates on gameplay and Auth rows. A separately authorized CMS edition deletion can move or discard terminal run rows under its own rules and can retain anonymized group vote summaries in its edition history. Those summaries are outside the 30-day raw-vote purge.

Run the preview as the database owner and inspect the counts before approving the first production cleanup.

```sql
select retention_private.cleanup();
```

The preview returns only counts. Actual cleanup runs as a transaction and fails promptly if gameplay holds an incompatible lock. Use a quiet time for the schedule and retry lock contention later. Take any required backup before enabling destructive maintenance. Run this schedule command only after approving the preview. The schedule below runs at 04:15 UTC on a standard hosted Cron configuration.

```sql
select cron.schedule(
  'anonymous-gameplay-retention',
  '15 4 * * *',
  'select retention_private.cleanup(false);'
);
```

Check Supabase Cron run history for failures. Unschedule with `select cron.unschedule('anonymous-gameplay-retention');` to pause deletions. A new preview is safe while the schedule is paused.

## Local verification

Apply the retention migration to the development database, then run `supabase/tests/anonymous-gameplay-retention.sql` against local published content. It verifies cleanup, preservation, peer comparisons, and group debriefs, then rolls back its fixture data.
