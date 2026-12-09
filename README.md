# CAC Poverty Exercise

The CAC Poverty Exercise is a browser-based simulation developed by Georgia Tech Team 6310 for the Community Assistance Center (CAC) in Sandy Springs, Georgia. Participants make decisions for a simulated household as they navigate employment, bills, and unexpected expenses over 30 days. CAC can use the exercise for individual learning or facilitated group workshops.

## Customer handoff

| Document | What it covers |
| --- | --- |
| [Release Notes](RELEASE_NOTES.md) | Version 1.0 features, development fixes, known limitations, and hosted release status |
| [Install Guide](INSTALL_GUIDE.md) | Getting the source, configuring Supabase, running locally, publishing the web app, and troubleshooting |

## Using the application

Open the web address supplied by CAC. Participants need an internet connection and a current browser.

- **Individual play:** Select **Start simulation**, choose a household and whether CAC support is available, and follow the prompts. Review the outcome after each decision before continuing.
- **Group workshop:** The facilitator selects **Host a group** and shares the join code. Participants select **Join a group** and enter that code on their own devices. The facilitator advances the session.
- **Explore Data:** Open the interactive scenes to view published community statistics and their sources.
- **Staff:** Open the site's staff sign-in at `/admin/login` using a CAC-authorized account to manage simulation content.

For deployment access or account help, contact the CAC administrator responsible for the application. For a software issue, record the page, steps, and error text. Report it through the project repository without including credentials or participant information. [GitHub issues](https://github.com/mariannglasier/team6310/issues)

## Version 1.0 features

| Area | What the release provides |
| --- | --- |
| Individual simulation | Household selection, CAC support settings, a pre-game job search, interviews and reapplication, scheduled wages, day-by-day decisions, and a running balance. Choices commit when activated and show a receipt before Continue. |
| Bills and results | Scheduled expenses, pay or ignore decisions, one-time late fees, and later full settlement. Results show progress and decisions after completion or an early ending. Eligible anonymous results support comparisons. Replay starts a fresh run. |
| Group workshops | Host setup and join codes, household voting and readiness, timed voting on jobs and scenarios, facilitator-controlled advancement, a shared balance, and a closing review and replay. |
| Explore Data | Interactive scenes for housing, food, employment, youth, finances, and clothing. Published figures show their geography, period, and source where applicable. |
| CAC staff tools | Authorized staff can work with draft editions of households, jobs, scenarios, choices, bills, and recap content. Publishing an edition routes new sessions to it and preserves the starting edition of active sessions. |
| Data maintenance | Scheduled workers can refresh published source statistics and validated financial inputs. If a source is unavailable, the last usable value can be carried forward. |
| Public information | The landing page links to CAC learning and donation resources. The site also provides Sources and Privacy pages. |

## Known issues and handoff limits

- **Hosted rollout.** Confirm the installed database changes for group ballot reopening, random job tie resolution, linked bill recap creation, and anonymous-session retention before relying on those features in production. The recorded migration history differs from the repository, so the database maintainer needs to review the target-specific rollout. [Retention rollout record](docs/anonymous-gameplay-retention.md#operator-rollout)
- **Group review.** The closing review reports saved scenario tallies. Employment votes are omitted, and a full page reload after the session finishes does not restore its review. [Group session notes](docs/group-join-codes.md)
- **Participant recovery.** An anonymous session is tied to the browser. Clearing site data or switching browsers can prevent recovery. Offline play and cross-device participant recovery are unavailable.
- **Data coverage.** Missing or stale source data can leave the last usable figure in place. Explore Data displays published statistics assigned to scenes. [Explorer coverage](docs/data-explorer.md)

## Bugs fixed during development

| Area | Bugs and corrections recorded in the repository |
| --- | --- |
| Individual gameplay | Employment submissions failed to read a hosted response format. Placeholder scenarios appeared alongside bills. CAC staff accounts could not start individual gameplay. [Employment fix](https://github.com/mariannglasier/team6310/commit/29f9754) · [Bill rendering fix](https://github.com/mariannglasier/team6310/commit/5f117f2) · [Staff gameplay fix](https://github.com/mariannglasier/team6310/commit/d7f8532) |
| Group gameplay | Voting and recap behavior needed correction. Tied and empty scenario ballots gained a reopen action. The prior ending screen was replaced with a saved review and replay flow. [Voting fix](https://github.com/mariannglasier/team6310/pull/47) · [Revotes](https://github.com/mariannglasier/team6310/pull/45) · [Ending review](https://github.com/mariannglasier/team6310/commit/760aea4) |
| Staff editor | Fixed failed popup saves, incomplete popup-link deletion behavior, failed draft cloning, and broken navigation between bills and linked recap scenarios. [Popup save](https://github.com/mariannglasier/team6310/commit/f7899f6) · [Popup links](https://github.com/mariannglasier/team6310/commit/26b0738) · [Cloning](https://github.com/mariannglasier/team6310/commit/3cfa1e7) · [Bill recaps](https://github.com/mariannglasier/team6310/pull/46) |
| Publication and verification | Newly published editions could fail to route to individual gameplay. Formatting and lint errors interrupted frontend CI. [Edition routing](docs/cms-day1-publication-fix.md) · [CI repair](https://github.com/mariannglasier/team6310/pull/40) |

The release notes record the 1.0 source baseline and deployment status. The repository history contains additional development fixes and verification changes. [Release Notes](RELEASE_NOTES.md) · [Development history](https://github.com/mariannglasier/team6310/commits/0c75617/)

## Design and source code

- [Detailed Design Document (PDF)](docs/DETAILED_DESIGN.pdf)
- [Web application source](frontend/src)
- [Database migrations, functions, and tests](supabase)
- [Source data integrations](integrations)
