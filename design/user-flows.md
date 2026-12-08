> **Documentation reconciliation — November 6, 2026:** Separated ordinary and employment event days are approved design, preserving the Day 2 interview/result/immediate reapplication exception. This approval does not authorize gameplay implementation changes.
>
> **Bills approval — November 8, 2026:** Independent bills, fixed per-expense fees incurred once on Ignore, later full settlement, non-ending payment rejection, post-employment Day 2/3 bills, and Day 30 completion with unpaid obligations are approved. See [the bills specification and staged implementation record](../docs/bills-system.md). This supersedes the earlier optional-only notices and scenario-based bill flow. Actual content remains designer-supplied. The branch now includes prepared SQL and frontend integration; this is not evidence of hosted deployment. See the staged implementation and verification record.
>
> **Current implementation boundary — updated November 7, 2026:** Employment uses server-controlled `employment_state` JSONB and `submit_employment_action`. The current branch includes protected ordinary direct-balance submissions, saved responses/recaps, atomic restoration and scheduled scenario progression through `submit_scenario_decision`, `restore_scenario_decision` and a progression trigger. The normal simulation uses these services; the development preview is not the only scenario path. This does not implement the 60-card library, expense settlement, unpaid debt, late fees or general branching. Repository code is evidence of implementation, not proof of deployment; see [the reconciliation report](../docs/gameplay-documentation-reconciliation.md). Hosted Supabase remains the maintained production database. Do not reconstruct historical migrations, reset or recreate hosted Supabase, automatically apply hosted migrations, replace anonymous authentication, or let clients independently write authoritative balances.

# CAC Poverty Simulation — User Flows

## Purpose and authority

This standing specification defines user journeys and state transitions for individual play, group play, data exploration, and CAC administration. Use [UI specification](./ui-spec.md) for screen structure and interactions. Agents can use both files without external images or conversation history. Financial calculations, content schemas, API contracts, and authorization are governed by the corresponding technical specifications.

## Roles

| Role              | Responsibilities                                                                         |
| ----------------- | ---------------------------------------------------------------------------------------- |
| Individual player | Set up an anonymous household run, make decisions, review results, replay                |
| Group participant | Vote on decisions for one shared household in a host-controlled session                  |
| Group host        | Create a session, close voting, advance the shared simulation, and facilitate discussion |
| CAC administrator | Authenticate and edit statistics and scenario questions                                  |

## Individual journey

```mermaid
flowchart TD
    L["Landing"] --> H["Choose household"]
    H --> R["Start simulation: confirm and create run"]
    R --> J["Pre-game job search"]
    J --> D["Make a scenario decision"]
    D --> A["Review inline recap"]
    A --> N{"Day 30 completed?"}
    N -->|No: Continue| D
    N -->|Yes| E["Results summary"]
    D -->|End Simulation| E
    A -->|End Simulation| E
    E -->|Replay| H
    E -->|Explore data| V["Interactive data page"]
    E -->|Return Home| L
```

## Setup

1. Start simulation on the landing page opens household/persona selection directly. Until that screen is implemented, it opens the Individual simulation placeholder. No intermediate Introduction page is shown; the legacy introduction URL redirects to the individual route.
2. No household is selected by default. Select one approved profile to enable Start simulation.
3. Start simulation confirms the household and creates a fresh run through the protected start operation, then opens pre-game job search. No Review screen intervenes. Lock controls during creation; show errors without claiming success and retain the selection for explicit retry.
4. Legacy Review URLs redirect to household selection, or to the existing active run. Revisiting setup must not create another run.
5. The new run uses the selected persona and approved published `version_id`. Weekly income starts at $0. Regular runs start without support. Either individual ending offers a fresh CAC replay. Employment and assistance state belong to the run.
6. Once started, the player cannot inspect or edit setup. The active run offers End Simulation rather than Back to Review.

Setup Back actions preserve choices. Changing a household before confirmation uses that household's starting values when the run is initialized; it does not create a financial transaction.

## Pre-game employment sequence

Before Day 1, show approved job options the persona qualifies for, their weekly incomes, and (when CAC is enabled) approved preparation choices. Preparation is recorded explicitly and does not itself grant assistance or employment. Show the pre-game result and the general fact, plus the CAC fact in CAC mode, before Day 1.

On Day 2, offer the approved professional-clothing choices. The specified preparation-and-clothing combinations determine the first interview result; purchased or CAC-provided professional clothing becomes run state and is not charged again. After a failure, prompt the player to reapply for a different eligible job without skipping the Day 2 result. On Day 3, if required by the route, reuse owned professional clothing and show only the applicable clothing choice; the player gets the different eligible job regardless of the available clothing selection. The job catalog and preparation details remain unresolved; see [scenarios.md](../docs/scenarios.md).

After hiring, weekly income is paid seven days after the hiring day, not immediately. On an income due day, show a brief income notification and apply the credit before presenting scenarios. The tax-filing scenario is non-scheduled: “Try my best” has no refund or deduction; CAC assistance gives the specified $1,000 refund immediately; and the paid-preparer choice first checks whether the player can afford the fee. If not, end the run before applying any fee or refund consequence. The preparer fee amount remains unresolved.

## Daily decision and recap

Approved November 4, 2026: income notifications overlay the day's scenario and require no extra click. Animate only the displayed balance after the server confirms its credit. Preserve same-day Day 2 failure/result/reapplication, then continue to Day 3; successful Day 2 hiring also continues to Day 3. The Day 3 interview recap continues to Day 4. No redundant ordinary placeholder appears on either interview day. Refresh resumes committed state, including automatic transitions, without repeating financial effects. See the UI specification for the revised copy, button cards, profile, timeline and desktop-fit requirements.

```mermaid
flowchart TD
    Q["Load current day's question"] --> V["Select one option"]
    V --> T["Submit decision"]
    T --> O{"Submission succeeds?"}
    O -->|No| F["Show error and preserve choice"]
    F --> T
    O -->|Yes| U["Record choice and apply effects once"]
    U --> R["Show inline recap"]
    R --> C["Player or host advances"]
```

1. Display the current day, available balance, upcoming expenses, scenario, and applicable decision options.
2. Selecting an option updates selection only. It does not change money or response counts.
3. Submit Decision records the option under its question and applies the approved financial/situational effects exactly once. Block repeated commits from clicks, retries, or refreshes.
4. Show the inline recap beneath the cards, preserving the selected option. Include immediate consequence, financial breakdown, projected balance after upcoming expenses, and circumstance changes.
5. Submitted choices become read-only. Include an approved question-linked comparison when available.
6. Individual players select Continue Simulation after the committed recap to advance to the next day. Ordinary scenarios and job events must not share a day. Preserve the existing exception: after a failed Day 2 interview, show its result and immediate same-day reapplication, then advance to the conditional Day 3 interview. No unrelated scenario shares either interview day. Automatic payday notifications are not scenarios. Advancing never reapplies the previous choice.
7. Completion of the Day 30 question leads to the results summary after its recap. The day counter remains within the 30-day month.

The UI consumes balances, scheduled income, end-of-day scenarios, and consequences from the simulation model. Upcoming-expense projections are separate from actual deductions. Automatic income is credited in a brief notification before that day's scenarios; scheduled and non-scheduled scenarios use the same scenario interaction flow. An attempted unaffordable optional choice or an unaffordable/missed required payment ends the run without recording an unaffordable charge. Do not use player identity to calculate finances or introduce new financial policies in the frontend. Normal completion is Day 30; players can also choose End Simulation.

## CAC support

Store the support setting at confirmation and keep it fixed for the run. With support, relevant questions offer assistance options, such as visiting the CAC market when food is low. Without support, those options are excluded. Availability is separate from actual use, and assistance is capped to the eligible remaining expense.

Assistance affects the household only when its corresponding choice is submitted. Apply the scenario's approved assistance effect; choosing support during setup alone does not grant a benefit. Track actual use separately from availability. The ending summary can therefore distinguish support disabled, available but unused, and used.

## Anonymous persistence and refresh

Use an anonymous run identifier rather than a name, email, or player account. Save enough state to restore the run in the same browser: household, support setting, content version, current day/question, financial and circumstance state, submitted decisions, and whether a recap is being displayed.

On refresh, restore the latest committed state. A committed decision returns to its recap without another deduction or response count. A completed or ended run returns to its results. An active group participant reconnects to the same group and participant state. Refresh must not create a new run or reset progress.

## Ending and replay

| Trigger                   | Result                                                       |
| ------------------------- | ------------------------------------------------------------ |
| Day 30 question completed | Full results with 30 days completed                          |
| Player confirms Give Up   | Partial results with actual progress and completed decisions |
| Host ends the group early | Each participant receives results for their completed work   |

An ended run no longer accepts decisions. Partial summaries must be labeled as early endings and must not imply the player completed the month. Include balance, decisions/consequences, support availability/use, and applicable comparisons. Unanswered questions have no invented choices or outcomes.

Approved November 12, 2026: active individual gameplay provides a red Give Up
button below the finance sidebar at 761px and above, and below all simulation
components at 760px and below. The existing modal asks **Give Up?** and **Are you
sure you want to give up on this simulation?**, with Cancel and red Give Up
actions. Confirmation pauses automatic advancement; Cancel submits nothing.
Pending or uncertain gameplay and financial reconciliation block termination.
The action is available immediately after Start simulation, before See who's
hiring. It preserves actual progress, bills, financial state and employment data;
it does not initialize employment. A run ended from the fresh marker displays
the existing early-ending results with **Before Day 1**, its actual balance, and
ordinary replay. CAC replay is also available from this early ending.
See [the implementation and verification record](../docs/give-up.md) for the
local/hosted deployment boundary.

Assisted replay opens a CAC enrollment approval dialog from the individual results or group host ending. It recounts the appointment and document review, then explains the services CAC clients can receive, including food, clothing and home goods, bill assistance, the Empowerment Center, tax filing help, and children’s programs. Back to results dismisses it. Continue to assisted replay starts the existing replay flow.

Replay clears the previous selected run and its matching browser locator before returning to household selection with no household selected. Invalidate pending restoration so refresh cannot reselect the old run. The player chooses a household and confirms with Start simulation. Preserve the chosen CAC replay source in owner-scoped browser storage across refresh; the protected initialization operation still validates eligibility. A new run uses the published content available when it starts and resets finances, day, expense state, circumstances and decision history. Preserve the previous run as a separate result rather than overwriting its response records.

The shared header and footer CAC/home logos open the landing page; there is no dedicated terminal Return Home control. For completed or ended individual runs, verify saved status and await `SetupProvider.leavePlaythrough()` cleanup before navigation. For active runs, preserve the selected run and locator for resumption; navigation does not terminate gameplay. Cleanup retains historical records and anonymous authentication, touches no unrelated storage, and reports recoverable failures without navigating away. Donate to CAC and Visit CAC Site use configured CAC-approved links. View Data Visualization opens a separate interactive data page. The obsolete employment-specific End Walkthrough button remains removed; Give Up belongs to the overall simulation layout.

## Comparison and data exploration

After a decision, retrieve approved statistics associated with its question. Show value, unit, geography, data period, and source. Keep these separate from the player's choice and anonymous response aggregates.

Anonymous response counts or percentages must relate to the correct question and be labeled as simulation responses, not representative community research. Missing statistics or zero responses produce an unavailable-data state and do not block gameplay.

The shared header's Explore Data link opens the public data explorer (`/data`): follow the topic path (or use Next), test a challenge in the scene, switch to See CAC impact, and switch between community data and CAC outcomes beneath. It requires no run and shows no player data. See UI specification section 9A.

View Data Visualization opens a separate interactive page with four measures: decision distribution, ending balance distribution, CAC support use, and community context. Use the chart definitions and color tokens in the UI specification.

1. Initialize the household filter to the current run's household and show both CAC support settings for applicable comparisons. Initialize question-based views to an answered question.
2. Changing Household narrows decision/support-use results; ending balances always compare one household at a time.
3. Changing CAC support setting filters decision results or shows ending-balance support groups separately. The support-use measure always calculates usage among support-enabled completed runs.
4. Changing Question selects the decision distribution and its linked community context. Do not show this filter for aggregate ending-balance or support-use views.
5. Update eligible counts, percentages, and chart labels with every filter change. Offer a reset action. Controls change the view only; they never modify the run.
6. For each question, include committed responses from completed and early-ended runs. Count one response per run and use the filtered question response count as the percentage denominator.
7. For ending balances, use only completed Day 30 runs of the selected household, separating support settings. For support use, count completed support-enabled runs with at least one assistance choice against all eligible completed support-enabled runs. Show sample sizes for each measure/group.
8. Keep community statistics separately sourced and labeled. Aggregate only compatible content definitions; do not mix changed option meanings or different household financial configurations as equivalent data.
9. Label group-session comparisons as current-session results and public comparisons as anonymous player results. Show a clear empty state when no eligible data exists.
10. Provide navigation back to results and home; neither action changes saved decisions.

## Group journey

1. The host selects Host a Group, creates a session, and receives a shareable join code.
2. Participants select Join a Group and enter the code. Validate the session and show a readable error for invalid codes.
3. The host chooses whether CAC support is available. Each participant votes for a household and marks ready. A unique highest tally determines the shared household. If everyone is ready and households tie for first, the facilitator reopens voting for all households and participants vote and mark ready again.
4. Before Day 1, the group votes through the employment sequence: optional CAC preparation, job application, professional clothing, interview result, and—after a first-interview failure—a different job and follow-up interview.
5. The winning choices update one protected shared employment state and balance. Buying professional clothing costs the approved $60 once; CAC clothing is available only in support-enabled sessions. Support availability alone grants no benefit.
6. The host closes each voting round, reveals its tally, and advances the shared session. Participants may replace their own vote while voting remains open.
7. Days 1–30 use the selected household's scenarios, balance, expense schedule, and shared decision outcomes. The host may end the game early and the session retains actual shared progress.
8. At the end, show the shared group result and support a facilitated debrief.

Host advancement must not fabricate a participant vote or change a submitted choice. Keep the shared session and each participant's current vote through refresh.

## Employee administration

1. Employee Admin opens staff sign-in. Enter work email and password, then Sign In.
2. Authenticate through Supabase Auth and verify CAC staff authorization. Failed authentication or denied authorization keeps protected content inaccessible.
3. Open the dashboard and choose Statistics or Scenario Questions. Scenario work is organized by the six approved categories, edition-scoped persona/category and scenario/persona applicability, and explicit service coverage.
4. Inspect the record and its related display locations, status, and last-updated information.
5. Edit either content type. Statistics preserve their source/context and question associations. Question changes preserve valid choice and scenario relationships.
6. Save validated edits as pending draft content. Show success only after persistence succeeds; on failure retain edits and display an error. Generation requests produce one scenario and allow at most three total model attempts.
7. Staff approve and publish a complete immutable edition through a protected operation. New simulations use it; active simulations retain the starting `version_id`, including after refresh. Keep content referenced by existing runs accessible according to the data model.
8. Main Site returns to the public site. Sign Out ends authentication and prevents subsequent protected access.

Staff authentication does not require player authentication. Public players remain anonymous.

## Errors and recovery

| Condition                             | Behavior                                                              |
| ------------------------------------- | --------------------------------------------------------------------- |
| Missing household/support choice      | Keep Continue unavailable; identify the required selection            |
| Required content retrieval fails      | Show Retry and prevent advancement using incomplete content           |
| Decision submission fails             | Preserve selection, show error, and do not display a successful recap |
| Repeated submission or restored recap | Reuse committed result; do not repeat effects or response counts      |
| Comparison data is missing            | Show unavailable state or omit comparison; continue gameplay          |
| Browser refresh                       | Restore the existing run and its current screen state                 |
| Invalid group code                    | Explain failure and allow correction                                  |
| Group session ended                   | Show applicable results; disallow further submission                  |
| Unauthorized staff access             | Keep protected records inaccessible and show readable feedback        |
| Admin save fails                      | Retain edits and do not apply them to newly started simulations       |

## Verification criteria

Verify setup validation, direct household confirmation, legacy Review redirects, immutable active setup, pre-game employment flow, support opportunities and capped use tracking, separated ordinary/employment event days with the Day 2 interview/result/immediate reapplication exception, automatic payday feedback, scheduled income, refresh recovery, duplicate-safe submission, required-event early endings, Day 30 summaries, replay through new setup, separate interactive data exploration, shared group household/finances/employment, protected host advancement, replaceable participant votes, early host termination, staff authorization, pending-edition approval, and version isolation for existing runs. Verify keyboard navigation and responsive layouts as specified in the UI file.
