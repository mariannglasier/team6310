# Release Notes

## Version 1.0 · December 8, 2026

First customer handoff release. These notes cover the source through [commit 0c75617](https://github.com/mariannglasier/team6310/commit/0c75617). Hosted availability depends on the deployed web build and database version.

### Features

- **Individual simulation.** Choose a household and CAC support setting. Apply for jobs, make household decisions, and track wages, expenses, and account balance. Pay bills or defer them with a one-time late fee, then settle outstanding bills later. Decision receipts explain outcomes before play advances. An active session can resume in the same browser, and replay starts a fresh run.
- **Facilitated group play.** Hosts create sessions and share join codes. Participants vote on household, employment, and scenario decisions. The facilitator advances play, and the ending review shows saved scenario vote totals and the group's result.
- **Explore Data.** Interactive scenes present published statistics about housing, food, employment, youth, finances, and clothing. Entries include the geography, reporting period, and source where applicable.
- **Staff content management.** Authorized CAC staff can work on draft editions for households, jobs, scenarios, bills, and feedback. Publication makes the edition available to new sessions while active sessions retain their starting content.
- **Data maintenance.** Scheduled refresh code retrieves updated source data. Configured, validated numerical changes can publish automatically, and an unavailable source can leave the last usable value in place.

### Bugs fixed during development

- Fixed group voting and added facilitator controls to reopen scenario ballots after a tie or when no votes were cast. [Group voting and recap fixes](https://github.com/mariannglasier/team6310/pull/47) · [Ballot reopening](https://github.com/mariannglasier/team6310/pull/45)
- Repaired staff navigation between household bills and their linked scenario recaps. Added a way to create the linked recap after saving pending household edits. [CMS fixes](https://github.com/mariannglasier/team6310/pull/46)
- Corrected individual gameplay routing so new runs use the published CMS edition. [Individual publication routing fix](docs/sql/fix_individual_cms_publication_routing.sql)

### Known defects and limitations

| Area | Impact at handoff |
| --- | --- |
| Latest database-backed fixes | Confirm the target Supabase project has the matching database updates for group ballot reopening, random job tie resolution, and linked bill recap creation. Hosted installation of these changes was unverified for this handoff. |
| Group review | Saved scenario tallies are available in the ending review. Employment voting history is omitted, and a full reload after a session finishes does not restore its ending review. [Group session notes](docs/group-join-codes.md#group-ending-review--november-16-2026) |
| Participant continuity | Player access depends on an anonymous session in the browser. Clearing site data or switching browsers can prevent recovery. Offline play and cross-device participant recovery are unavailable. |
| Source coverage | Some figures are retained when a source is delayed or unavailable. Explore Data displays figures that have been published and assigned to a scene. [Explore Data coverage](docs/data-explorer.md) |

See the [Install Guide](INSTALL_GUIDE.md) for deployment and acceptance checks.
