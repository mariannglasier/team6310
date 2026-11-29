# CMS publication: Day 1 compatibility correction

## Verified cause

`EmploymentGame`'s **Start Day 1** calls `EmploymentPanel.send`, then
`submitEmployment`, then `submit_employment_action(uuid,uuid,integer,jsonb)`.
The RPC updates employment stage from `application-result` to `day`.
The BEFORE UPDATE trigger `manage_scheduled_scenario_progression()` rejected
that update. SQLSTATE P0001 becomes the frontend's generic server-rejection
message; it is not evidence of stale progress.

Commit `746a6db` introduced the edition-wide library routing switch before the
CMS existed, explicitly retaining the old scheduler for earlier editions. Library
pool scheduling is existing gameplay functionality; CMS authoring should not
change whether unrelated copied scenarios are eligible.

Local source 9002 and copied publication 9006 have four scenarios without library
metadata. Publication 9007 added an unassigned Day 1 D061, with metadata created
by `cms_save_scenario()`. Its mere presence switched the whole edition to an
inner-join selector. Copied scenarios disappeared, and D061 remained ineligible
because persona assignment is required. The first ordinary day then had no
candidate. The frontend placeholder only renders after a successful server
commit with no current scenario; the exception prevented reaching it.

The stored publication report already identified the empty Day 1 route. The
minimum-publication migration changed exhaustion from a blocker to a warning
without changing runtime. It also downgraded actual malformed reachable-content
and no-answer errors. The regression demonstrated that those errors could pass
publication until this correction restored their blocker severities.

## Correction

The forward migration and identical SQL Editor artifact are:

- `supabase/migrations/20261125211451_individual_publication_routing.sql`
- `docs/sql/fix_individual_cms_publication_routing.sql`

One internal, non-client-callable eligibility query,
`public.individual_scenario_candidates(uuid,uuid,integer,boolean)`, replaces the
edition-wide mode switch. Both runtime and publication route inspection use it.
It retains persona assignment, edition identity, scheduled priority, enabled and
engine restrictions, employment eligibility, and the non-scheduled D005 exclusion.
Metadata-free scheduled scenarios remain selectable. Metadata-free non-scheduled
scenarios do not become pool content. Unassigned scenarios remain excluded.

The existing trigger retains published-edition checks, bill precedence, employment
and ordinary-day separation, no-repeat filtering and committed-answer guards.
An empty optional day leaves `current_scenario_id` null, allowing the existing
placeholder. No synthetic database scenario, answer, financial effect or separate
CMS gameplay engine is introduced. Scheduled alternatives use the existing
library selector's deterministic priority/tie-break ordering consistently; the
old metadata-free multiple-slot rejection is replaced by the existing checklist's
scheduled-alternatives warning. No edition-specific routing mode remains.

`cms_private.publication_route` shares eligibility with runtime; it is a
conservative reachability analysis across hiring paths, not an execution trace
of randomized selections or already-submitted responses. Missing optional content
is not a publication blocker. Malformed *reachable* content and missing ordinary
answers are blockers. Existing checklist rules remain present. The runtime
contract checks the previous trigger against its recorded contract before
replacement, then records only the literal changed trigger and new helper from
this reviewed transaction; other runtime hashes are not regenerated.

Existing functions changed: `manage_scheduled_scenario_progression`,
`cms_private.publication_route`, `cms_private.publication_rule`, and
`cms_publication_preflight`. One helper is created, with EXECUTE revoked from
PUBLIC and application roles. CREATE OR REPLACE preserves existing function
ownership and grants. Existing trigger bindings remain unchanged.

No published content, Auth data, edition allocation, source bindings, automatic
publisher, D019 retirement, group functions, financial RPCs or historical data
is changed by the installation. Existing runs retain their edition pins but use
the corrected shared selector on subsequent transitions. This intentionally also
allows sparse library editions to reach the existing placeholder.

## Deployment and preservation

For an existing CMS v2 local database, review and execute the SQL Editor artifact
as one transaction. It requires the existing CMS tables/runtime contract. It is
not a CMS bootstrap or a hosted deployment instruction. It does not write the
Supabase migration ledger. Re-execution fails transactionally because the helper
already exists; it does not silently reinterpret a partial installation.

Any statement failure rolls the transaction back; stop and inspect the error.
After successful installation, do not replay historical migrations or rewrite
published content to undo it. A reversal would require a reviewed forward patch.

The main installer remains gated and unchanged. Before eventual release, its
final runtime/route/preflight definitions and pinned runtime expectations must
incorporate this correction; appending an unconditional hash regeneration is not
acceptable. Its hosted source-refresh adaptations must be retained when folding
these definitions. This work establishes no automatic-publisher compatibility or
hosted rollout safety.

## Execution evidence and limits

An isolated database `cms_routing_rehearsal_v4_20261125` was populated from a
read-only dump of local public, cms_private, group_private and auth schemas/data.
Initial full-clone attempts failed on supabase_admin ownership and platform
log_min_messages permissions; application-only cloning succeeded after omitting
the fresh database's empty public schema. Ownership/ACL restoration was omitted,
so this is functional PostgreSQL testing, not hosted role/permission parity.
No credentials or row dumps were printed. Incomplete rehearsal databases remain
separate from the original; cleanup was not performed against the original.

`supabase/tests/individual-cms-routing.sql` runs in a rollback-only transaction
against that disposable clone. It tests the actual original RPC exception using
the original trigger in a subtransaction, corrected Day 1, duplicate requests,
bill-count preservation, edition pins, copied scheduled cards, a full Day 30
journey with actual bill/scenario/employment RPCs, a fresh draft/publication/new
run, disabled/engine/employment restrictions, unassigned exclusion, and an actual
preflight blocker for malformed reachable choices. Temporary publication and
journey records are rolled back. It deliberately does not test group routing.

The frontend regression in `EmploymentTransitions.test.tsx` checks Start Day 1
through committed state to the placeholder. These are automated component and
PostgreSQL tests, not a manual browser playthrough. No hosted tests were run.

The correction was subsequently installed in the existing local `postgres`
database using the standalone artifact, without migration-ledger writes or
application-RPC calls there. Read-only count and deterministic full-row hash
comparisons against the rolled-back clone matched across all 27 public tables;
155 existing playthroughs remain. The non-group runtime-contract mismatch count
is zero. Local installation therefore changes function definitions and the two
specified runtime-contract entries, not historical content or gameplay rows.

Frontend verification: format check, lint, typecheck, full test suite (557 passed,
2 skipped) and build passed. Build retains the existing large-bundle warning.
The original 13 CMS migrations and the gated main installation artifact remain
unchanged. No commit, push, hosted connection, or hosted execution occurred.
