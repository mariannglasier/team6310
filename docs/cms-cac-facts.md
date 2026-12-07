# CMS CAC facts

With the Live edition workflow, only staff publication of a highest-numbered
edition can mirror CAC values into the shared registry. Publishing an older
edition, automatic numerical publication, and selecting a different Live
edition leave the registry unchanged. An edition with no saved CAC facts
continues to show the shared baseline.

CAC staff can update CAC service statistics inside a CMS draft. The change stays in
the draft until the draft is published, then it is frozen with the edition. This
document records the design, the implementation in the repository, and what has and
has not been verified. The migration was applied to the hosted project on December 6, 2026
at the project owner's direction; see [Hosted status](#hosted-status).

## Behavior

- A **CAC facts** tab sits next to Scenarios, Personas, Jobs, Popup Events and
  Automatic updates in the draft workspace. It is not a separate admin dashboard tab.
- Staff pick a reporting year and enter values, or add a new year (2000 through next
  year). Any subset of the existing 66 statistics may be entered. Staff cannot add or
  remove services or fact types, so the simulation's set of facts cannot break.
- Every row shows its value, unit, year and last updated time. Rows never edited show
  "Original import". Saving first shows a review of old and new values, then commits
  through a protected operation; the editor reloads the draft after a successful save.
- A published edition shows its CAC facts read-only.

## Storage and reach

| Piece | Behavior |
| --- | --- |
| `public.cac_edition_facts` | Edition-owned rows keyed by `(version_id, service_key, fact_key, reporting_year)` with `value`, `unit`, `last_updated_at`, `last_updated_by`. RLS enabled, no client grants, `cms_private.content_guard` blocks changes to published editions. |
| `public.cac_services` / `public.cac_service_facts` | Shared registry. Staff and clients never write it directly. Publishing an edition that holds CAC rows copies its new or changed values into the registry in the same transaction (see "Registry mirror"). An edition with no `cac_edition_facts` rows reads the registry as its baseline. |
| First CAC edit in a draft | Stores the draft's complete set (baseline or inherited values), then applies the edit. Later drafts copy the previous edition's rows with their last-updated stamps. |
| Scenario connection | A scenario's CAC fact can be connected to a statistic family `{kind:'cac', service_key, fact_key}`. Publication renders its text from the latest year the edition holds, with tokens `{value}`, `{unit}`, `{period}` and `{display_value}` (for example `$796,416.64`). Existing `{kind:'cac', id}` connections stay pinned to that registry row. |
| Players | Players read the frozen `scenario_fact_copy` text from their pinned edition and never read `cac_edition_facts` or the registry. |

A statistic entered for a new year becomes the latest year for that statistic only;
statistics left blank keep their previous latest year.

## Protected operations

- `cms_set_cac_facts(version, revision, request, year, entries)` is staff-only. It locks the
  workspace, requires an unpublished CMS draft and a matching revision (`40001` on a stale
  draft), validates the year, 1 to 500 entries, non-negative values with at most six
  decimals, known and unique facts, writes atomically, stamps changed rows, and advances the
  revision. Re-entering identical values changes nothing and does not advance the revision.
- `cms_cac_fact_options(version)` lists statistic families with their latest year for the
  connection picker. `cms_preview_fact_template(source, template, version)` previews a family
  connection against that draft.
- `cms_read_draft` additionally returns `cac_facts`, `cac_services` and `cac_facts_baseline`.
- All of these are executable by `authenticated` only and call `cms_private.require_staff()`.
  Authentication alone does not grant access.

## Implementation record

- Migration: `supabase/migrations/20261206050000_cac_edition_facts.sql`. It registers the new
  table in the draft creation, snapshot, copy, verification, preflight, publication and deletion
  operations through guarded definition patches that fail if any expected text has drifted.
- Tests: `supabase/tests/cac-edition-facts.sql` (rollback-only) and frontend tests for
  `CacFactsEditor`, `FactConnection`, `ScenarioWorkspace` and the `cms.ts` service wrappers.
- The Services panel on the main dashboard shows the shared registry with a "Last updated"
  column: the publication date of the edition that last changed the value; for a value never changed by an edition it shows the date its service was confirmed (the registry stores no import date per fact).
  Showing an unpublished edition's CAC facts there is not implemented.

## Migration versions

The repository files are versioned `20261206050000` to `20261206080000`. The hosted project
recorded the same four changes under the names `cac_edition_facts`, `cac_registry_mirror`,
`cac_registry_write_guard` and `cac_remove_fact_year`. `20261206090000_public_cac_facts.sql` is recorded
on hosted as `public_cac_facts`. Do not run `supabase db push` against hosted
for these files; the hosted history must be reconciled first.

## Removing a year

`public.cms_remove_cac_fact_year(version, revision, request, year)` (migration
`20261206080000_cac_remove_fact_year.sql`, test `supabase/tests/cac-remove-fact-year.sql`) removes
every statistic for one reporting year from a draft. It is staff-only, draft-only and checks the
revision like the save action. Removing a year the draft doesn't hold is refused. The first removal
stores the draft's complete set, so the year is removed from the draft alone.

- The CAC facts tab offers "Remove <year> from this draft" for a saved year. It is hidden for a new
  year, unavailable with unsaved edits, and absent from published editions. It asks for
  confirmation first.
- Connected scenario text renders from the latest remaining year when the draft is published.
- Publication never deletes from the shared registry. Removing a year from the registry is a
  separate, reviewed database step, because the write guard blocks every other change.
- A retry after success is refused with the stale-draft message rather than applied twice.
- Status: applied to hosted (December 6, 2026) and used for the cleanup below.

## Hosted cleanup (December 6, 2026)

- Applied `cac_remove_fact_year` to hosted. Read-only checks confirmed the function is staff-only:
  `authenticated` can run it, `anon` and `service_role` cannot.
- Created an unpublished draft from the then-newest edition and removed the 2026 year from it
  (66 rows, all 2025, identical to the source's 2025 rows). A rolled-back preview showed the
  connected texts rendering from 2025.
- Published that draft as the next edition. Its texts contain no placeholder values, and the
  shared registry was unchanged by the publish.
- One-time registry cleanup: deleted the 30 shared-table rows that the earlier publication had
  stamped, after checking that no connection referenced them by ID. The write-guard triggers were
  disabled only inside that transaction and re-enabled before it committed. The registry is back to
  66 rows, none stamped.

## Registry mirror

Migration `supabase/migrations/20261206060000_cac_registry_mirror.sql`; test
`supabase/tests/cac-registry-mirror.sql`.

- `public.cac_service_facts` gained `last_updated_at` and `last_updated_version_id` (no foreign key,
  because content copy operations refuse unreviewed references to `content_versions`).
- `cms_private.publish_content_draft` calls `cms_private.mirror_cac_facts(version, published_at)`
  right after the edition becomes published, inside the publication transaction. A failed mirror
  fails the publication.
- The mirror inserts new `(service, fact, year)` rows and updates a row only when its value
  differs, stamping it with the publication time and edition. Titles and units of existing rows are
  not rewritten, nothing is deleted, repeating it changes nothing, and an edition without its own
  CAC rows changes nothing. Only publication can run it (no client role has execute permission),
  and it refuses any edition that is not the one just published.
- The edition remains the source of truth; the registry is derived. A draft's first CAC edit keeps
  the registry's last-updated time for inherited values.
- **Rule: change CAC statistics only in the CAC facts tab of a draft.** Migration
  `20261206070000_cac_registry_write_guard.sql` enforces it: triggers on `cac_service_facts` reject
  every insert, update, delete and truncate (error 42501, "CAC statistics change only through the
  CAC facts tab of a CMS draft") unless it comes from the mirror inside publication. This also
  covers the table owner, the service role and dashboard edits. A deliberate maintenance change
  needs a database owner to disable the triggers first, and the registry then no longer matches
  the editions until the next publish. This keeps the registry from drifting from editions that
  already hold their own rows.
- Caveats: legacy connections pinned to a registry id see in-place corrections in later drafts. An
  edition row's `last_updated_at` is the staff edit time, while the registry's is the publication
  time. Initial imports or new services must be loaded by a database owner with the triggers
  disabled.

## Audit and connection plan

A read-only audit of edition 22 and a validated plan for connecting 30 library keys are in
[cms-cac-fact-audit.md](cms-cac-fact-audit.md). The plan was applied to an unpublished draft, not published.

## Verification and limits

- The SQL suite passed against a disposable local Postgres 17 database built from the hosted
  catalog's table, constraint, index, trigger, policy, function and grant definitions (read
  through read-only queries) plus the baseline CAC rows, with the migration applied on top. It
  covers staff allow and revoked/non-staff/anonymous denial, closed table access, stale revision,
  invalid values, duplicates and unknown facts, atomic rollback, subset and new-year entry,
  baseline fallback, draft isolation, latest-year connections, legacy pinning, preflight blocking
  for an unresolvable connected fact, freezing on publication and carry-forward.
- That local database has no hosted scenario content and uses a stand-in `auth` schema, so a full
  end-to-end publication, the other CMS SQL suites, and behavior against the real hosted project
  were not run. Several older `supabase/tests/cms-*.sql` suites reference `cms_private.lineage`,
  which no longer exists in the hosted schema, and could not be used as regression checks.

## Hosted status

- December 6, 2026: the migration was applied to the hosted project (recorded as
  `cac_edition_facts`). Read-only checks afterwards confirmed the table has RLS and no client
  grants, `anon` cannot run the new operations, `authenticated` can run `cms_set_cac_facts` and
  the new `cms_read_draft`, the old draft reader and `cms_private.cac_facts` are not executable by
  clients, the table is empty, and the shared registry still has its 66 rows.
- A new unpublished draft was created from edition 22 (`11def934-8735-4da7-811f-ae251f4ed360`,
  "CAC fact connections (edition 22)") and 102 CAC passages (30 library keys) were connected to
  their fact families. The draft was created and the connections saved through database
  operations run under an existing staff account, not through the CMS interface. Checks before
  commit: each template renders identically through the hosted resolver, and publication review
  findings did not increase. Afterwards a rolled-back publish-time render left all 102 texts
  unchanged, the review reported no blockers, and edition 22 still has no connections.
- That draft was later published as edition 23 (see the December 6 note below).
- December 6, 2026, after the mirror migration was applied to hosted (recorded as
  `cac_registry_mirror`): read-only checks confirmed the two new columns, `authenticated` can read
  them, `anon` cannot, no client role can execute the mirror or write the registry, and publication
  calls the mirror. A rolled-back publication of a throwaway draft from the newest edition changed
  an edited value, stamped it with the publication time and edition, added new-year rows without
  deleting any, and left the registry at 66 unstamped rows and no leftover edition after rollback.
  The Supabase security advisor reported nothing for the new objects.
- Placeholder 2026 CAC rows were published in two test editions and copied into the shared registry
  by the second. They were removed on December 6, 2026 (see "Hosted cleanup" below). Both editions
  remain as history, with their playthroughs and responses.
- December 6, 2026, after the write guard was applied to hosted (recorded as
  `cac_registry_write_guard`): in a rolled-back transaction, direct update, delete, truncate and
  insert on the registry were all rejected, and publishing a throwaway draft still mirrored its
  edited value. The registry remained at 66 unstamped rows afterwards. Local test
  `cac-registry-mirror.sql` now includes the direct-write checks; it failed without the guard and
  passes with it.

## Explore Data

The public Explore Data page (`/data`) shows CAC outcomes from published editions instead of a
bundled CSV, which was removed on December 6, 2026.

- `public.get_published_cac_facts()` (migration `20261206090000_public_cac_facts.sql`, test
  `supabase/tests/cac-published-facts.sql`) returns the newest year of every statistic in the newest
  published edition. That is the edition new playthroughs start on, chosen by `published_at desc,
  version_id`. An edition with no `cac_edition_facts` rows reads the shared registry, the same baseline rule
  as `cms_private.cac_facts`. It takes no arguments, never reads drafts, and returns only
  `service_key`, `fact_key`, `fact_title`, `reporting_year`, `value` and `unit`. `anon`,
  `authenticated` and `service_role` can execute it; table grants are unchanged.
- Publishing an edition with changed CAC facts updates the page without a frontend release. The
  browser caches the response for up to 5 minutes, so a visitor may see the earlier value until then
  or until the page reloads. Removing a year in a published edition also shows on the page because it
  reads the edition, not the registry, which never deletes.
- Players are unaffected: playthroughs still read frozen text from their pinned edition.
- The page's wording and the statistics chosen for each topic live in
  `frontend/src/pages/public/data/cacFacts.ts`; see [data-explorer.md](data-explorer.md).
- Verification: the rollback-only SQL suite passed in the disposable local database (registry
  fallback, draft isolation, newest edition, newest year, six-column shape, anon execute and anon
  table denial). Hosted, December 6, 2026: applied as `public_cac_facts`. Read-only checks found
  edition 25 is the newest published edition, the function returns 66 rows that all match its
  `cac_edition_facts` values (all 2025), `anon` can execute it, and `anon` cannot select
  `cac_edition_facts`. A REST call with the publishable key and no session returned the 66 rows,
  and a direct table read was denied (42501).

## Audit and connection plan

A read-only audit of edition 22 and a validated plan for connecting 30 library keys are in
[cms-cac-fact-audit.md](cms-cac-fact-audit.md). The plan was applied to an unpublished draft, not published.

## Verification and limits

- The SQL suite passed against a disposable local Postgres 17 database built from the hosted
  catalog's table, constraint, index, trigger, policy, function and grant definitions (read
  through read-only queries) plus the baseline CAC rows, with the migration applied on top. It
  covers staff allow and revoked/non-staff/anonymous denial, closed table access, stale revision,
  invalid values, duplicates and unknown facts, atomic rollback, subset and new-year entry,
  baseline fallback, draft isolation, latest-year connections, legacy pinning, preflight blocking
  for an unresolvable connected fact, freezing on publication and carry-forward.
- That local database has no hosted scenario content and uses a stand-in `auth` schema, so a full
  end-to-end publication, the other CMS SQL suites, and behavior against the real hosted project
  were not run. Several older `supabase/tests/cms-*.sql` suites reference `cms_private.lineage`,
  which no longer exists in the hosted schema, and could not be used as regression checks.

## Hosted status

- December 6, 2026: the migration was applied to the hosted project (recorded as
  `cac_edition_facts`). Read-only checks afterwards confirmed the table has RLS and no client
  grants, `anon` cannot run the new operations, `authenticated` can run `cms_set_cac_facts` and
  the new `cms_read_draft`, the old draft reader and `cms_private.cac_facts` are not executable by
  clients, the table is empty, and the shared registry still has its 66 rows.
- A new unpublished draft was created from edition 22 (`11def934-8735-4da7-811f-ae251f4ed360`,
  "CAC fact connections (edition 22)") and 102 CAC passages (30 library keys) were connected to
  their fact families. The draft was created and the connections saved through database
  operations run under an existing staff account, not through the CMS interface. Checks before
  commit: each template renders identically through the hosted resolver, and publication review
  findings did not increase. Afterwards a rolled-back publish-time render left all 102 texts
  unchanged, the review reported no blockers, and edition 22 still has no connections.
- That draft was later published as edition 23 (see the December 6 note below).
- December 6, 2026, after the mirror migration was applied to hosted (recorded as
  `cac_registry_mirror`): read-only checks confirmed the two new columns, `authenticated` can read
  them, `anon` cannot, no client role can execute the mirror or write the registry, and publication
  calls the mirror. A rolled-back publication of a throwaway draft from the newest edition changed
  an edited value, stamped it with the publication time and edition, added new-year rows without
  deleting any, and left the registry at 66 unstamped rows and no leftover edition after rollback.
  The Supabase security advisor reported nothing for the new objects.
- Placeholder 2026 CAC rows were published in two test editions and copied into the shared registry
  by the second. They were removed on December 6, 2026 (see "Hosted cleanup" below). Both editions
  remain as history, with their playthroughs and responses.
- December 6, 2026, after the write guard was applied to hosted (recorded as
  `cac_registry_write_guard`): in a rolled-back transaction, direct update, delete, truncate and
  insert on the registry were all rejected, and publishing a throwaway draft still mirrored its
  edited value. The registry remained at 66 unstamped rows afterwards. Local test
  `cac-registry-mirror.sql` now includes the direct-write checks; it failed without the guard and
  passes with it.
