> **CMS Stage 1 — November 16, 2026:** The dashboard now includes a local-tested draft scenario workspace with explicit complete-edition copying, saved draft reopening, persona/search filters and protected scenario saves. Published-content viewing remains available. No publication or hosted deployment is included. See [the implementation and verification contract](cms-stage1.md).

> **Documentation reconciliation — November 6, 2026:** Separated ordinary and employment event days are approved design, preserving the Day 2 interview/result/immediate reapplication exception. This approval does not authorize gameplay implementation changes.
>
> **Bills approval — November 8, 2026:** Independent bills, fixed per-expense fees incurred once on Ignore, later full settlement, non-ending payment rejection, post-employment Day 2/3 bills, and Day 30 completion with unpaid obligations are approved. See [the bills specification and staged implementation record](bills-system.md). This supersedes the earlier optional-only notices and scenario-based bill flow. Actual content remains designer-supplied. The branch now includes prepared SQL and frontend integration; this is not evidence of hosted deployment. See the staged implementation and verification record.
>
> **Current implementation boundary — updated November 7, 2026:** Employment uses server-controlled `employment_state` JSONB and `submit_employment_action`. The current branch includes protected ordinary direct-balance submissions, saved responses/recaps, atomic restoration and scheduled scenario progression through `submit_scenario_decision`, `restore_scenario_decision` and a progression trigger. The normal simulation uses these services; the development preview is not the only scenario path. This does not implement the 60-card library, expense settlement, unpaid debt, late fees or general branching. Repository code is evidence of implementation, not proof of deployment; see [the reconciliation report](gameplay-documentation-reconciliation.md). Hosted Supabase remains the maintained production database. Do not reconstruct historical migrations, reset or recreate hosted Supabase, automatically apply hosted migrations, replace anonymous authentication, or let clients independently write authoritative balances.

> Phase 2 server-backed employment is implemented locally, pending migration review and deployment. See [migration effects, recovery and verification limits](phase-2-employment.md). Phase 1 local-only descriptions below are historical.

> Phase 1 employment integration: `/simulation` now embeds a provisional employment walkthrough inside the existing financial tracking interface. Supabase creation/loading is retained; gameplay is local and unpersisted. See [behavior, database prerequisites and limitations](phase-1-employment.md). Older foundation-status descriptions below do not describe this new overlay.

# System Architecture — CAC Poverty Exercise

## 1. Purpose and scope

The CAC Poverty Exercise is an educational web application developed by Georgia Tech Team 6310 for the Community Assistance Center (CAC) in Sandy Springs, Georgia. Participants navigate a pre-game stage followed by Days 1–30 and make decisions involving approved scenario categories, housing, food, employment, and unexpected expenses. Ordinary scenarios and job events occupy separate days; the existing Day 2 interview/result/immediate reapplication sequence is the sole same-day exception. The experience demonstrates financial trade-offs and connects simulated outcomes with community statistics and CAC resources. Scenarios need not represent a CAC service; support options require a confirmed applicable service.

Sprint 1 prioritizes the individual simulation. The broader application also includes facilitated group play, interactive data exploration, and an administrative portal for authorized CAC employees.

This document describes the application's intended architecture. The repository contains React Router navigation, labeled placeholder pages, a shared navigation layout, development tooling, a Supabase client module, and Supabase configuration. The `/admin/login` page signs CAC employees in with Supabase Auth (work email and password), and the `/admin/dashboard` route opens only after the database function `public.is_cac_staff()` confirms an active, non-anonymous staff record; otherwise it redirects to sign-in. The dashboard is a read-only viewer of stored content (scenarios with choices and CAC support effects, personas with scheduled expenses, jobs, statistics and scenario links, and CAC service facts), scoped by content edition, with sign-out. It has no editing, draft, approval, or publishing tools yet. Route and service tests mock Auth and cover this flow and its closed boundary; they do not establish database security. The individual placeholder can explicitly prepare an anonymous participant Auth session through the centralized client; it creates no run or application data. Hosted Auth configuration and live verification remain pending. The initial migration file is empty. Simulation features and database protections described below remain implementation requirements.

## 2. Architecture and rationale

The application uses a client-server architecture. React provides the browser interface, Supabase provides backend services, and PostgreSQL stores application data. Cloudflare Pages is the selected frontend hosting platform.

| Component                          | Technology                                                  | Responsibility                                                                                         |
| ---------------------------------- | ----------------------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| Browser interface                  | React 19 and TypeScript                                     | Screens, navigation, temporary selections, accessible controls, and presentation of simulation results |
| Frontend development and build     | Vite 8                                                      | Local development server and production assets                                                         |
| Backend services                   | Supabase                                                    | Data access and protected application operations                                                       |
| Persistent storage                 | PostgreSQL through Supabase                                 | Household content, scenarios, statistics, playthroughs, responses, sessions, and content versions      |
| Session identity and staff sign-in | Supabase Auth                                               | Anonymous player/host sessions and employee authentication                                             |
| Group updates                      | Supabase Realtime                                           | Distribute authorized session and participant updates                                                  |
| Frontend hosting                   | Cloudflare Pages                                            | Serve the built web application                                                                        |
| Verification                       | Vitest, React Testing Library, ESLint, Prettier, TypeScript | Behavior tests, linting, formatting, type checking, and build checks                                   |

React supports reusable interface components across setup, decisions, recaps, and results. TypeScript provides shared typed interfaces for application data. Supabase brings database access, authentication, and realtime services into the selected backend platform. PostgreSQL supports the relationships between content, choices, recorded decisions, and financial state. Separating interface state from protected operations prevents browser-controlled values from determining authoritative outcomes.

### Static system structure

The diagram shows component responsibilities and communication boundaries, rather than a deployed infrastructure inventory.

```mermaid
flowchart TD
    USERS["Players, group hosts, and CAC staff"] --> UI
    subgraph FRONTEND["Frontend — Cloudflare Pages"]
        UI["React and TypeScript interface"]
        PLAY["Setup, decisions, and results"]
        DATA["Educational data exploration"]
        STAFF["Staff content management"]
        UI --> PLAY
        UI --> DATA
        UI --> STAFF
    end
    subgraph BACKEND["Supabase backend"]
        AUTH["Auth and authorization"]
        OPS["Data access and protected operations"]
        RT["Realtime session updates"]
        DB[("PostgreSQL")]
        AUTH --> OPS
        OPS <--> DB
        DB --> RT
    end
    UI <--> AUTH
    PLAY <--> OPS
    DATA <--> OPS
    STAFF <--> OPS
    RT --> PLAY
    SOURCES["Economic APIs and dataset imports"] --> INGEST["Validated data processing"]
    INGEST --> OPS
```

## 3. Frontend responsibilities

### Implemented foundation

A development-only `/dev/integration-test` route can prepare an anonymous session
and insert a test message through the centralized client. The separate
`20261025000000_integration_test.sql` migration defines only a temporary owned-row
table and restrictive anonymous-participant policies; it is not applied
automatically or part of the simulation schema. Live database enforcement remains
unverified until the [manual checks](integration-test.md) are performed.

`frontend/src/app/` defines React Router paths and a dashboard boundary that admits only verified, authorized staff and otherwise redirects to sign-in. `pages/` separates public, individual, group, and admin placeholders; `layouts/` provides the shared shell. `components/ui/` provides reusable controls using specification tokens and locally bundled Roboto. Prototype layout sources are documented in [Prototype reference](../design/prototype-reference.md).

`types/domain.ts` defines initial readonly frontend read models, including branded safe integer USD cents. These are not finalized database DTOs. `state/simulationState.ts` keeps temporary choices separate from a committed service snapshot; it performs no balance calculations, response commits, or calendar advancement. `hooks/useSimulation.ts` supports explicit restoration and ignores stale responses. `services/simulationService.ts` defines an unconnected contract whose default implementation rejects operations. `services/supabase.ts` lazily accesses the existing client so placeholder routes do not require credentials. No prototype fixtures or browser-storage financial logic are used by the frontend.

Backend response validation, ownership, eligibility, edition validation, atomic commitment, idempotency, results retention, and database authorization remain future feature work. Component and reducer tests establish frontend scaffolding behavior only; native dialog browser behavior, responsive visual rendering, deployed deep links, and backend security require their own verification.

### Individual simulation

Implemented record-creation milestone: Review confirmation calls the existing
`start_individual_playthrough` RPC through `services/playthroughService.ts`, after
establishing or verifying the anonymous participant session. Only the persona ID
is sent. The hosted RPC derives ownership, edition, and starting balance, starts
at Day 1, and leaves support, scenario, and employment fields NULL. Its current
contract is documented by the hosted schema export in `docs/database/`.

The returned UUID and household name remain in memory in `SetupProvider`, and
success navigates to `/simulation`, a read-only run display with no gameplay.
Review prevents concurrent clicks and redirects to that placeholder once creation
succeeds. Failure preserves the household selection. The RPC is not idempotent:
an uncertain network result can still mean a row was created, so there is no
automatic retry. Refresh restoration, gameplay, and backend idempotency are not
implemented by this milestone. No schema or migration change is required.

On entry, `services/loadPlaythrough.ts` verifies the existing anonymous session
without creating a new identity, reads the retained run UUID under owner RLS,
and retrieves persona display information using both persona ID and the saved
`version_id`. It never substitutes the newest content edition. `LoadedPlaythrough`
in `types/playthrough.ts` retains every current playthrough column in page state,
converts the balance to integer USD cents, preserves nullable fields, and carries
`employment_state` as an opaque value without defining it. The page displays the
saved household name, balance, day, and status. Missing persona/version data is
reported without inventing household information. Missing/inaccessible runs and
request failures have separate messages; neither triggers creation or retry.
The database remains authoritative; this initial read adds no write operation,
gameplay calculation, or synchronization protocol. The retained UUID is still
memory-only, so full browser refresh recovery remains unimplemented.

The financial tracking interface follows the Figma Make `GameSession.tsx` and
`game-session.css` reference: day timeline, household/balance sidebar, central
simulation placeholder, and upcoming-expense panel. `FinancialTracking` renders
the loaded playthrough and expense resource from the existing page state; it
maintains no duplicate balance/day state. The `/simulation` route omits the shared
setup-page wrapper: only the central content has `stage__panel`, with the financial
panels as siblings and the day header/timeline above the grid. All content scrolls
with the document; the center has no independent scroll container. The redundant
page title and loaded notification are omitted. Other setup routes retain their
existing layout.

The gameplay CSS uses the Figma reference's responsive ranges: at 1151px and above,
three columns use `.75fr / 4.5fr / 1fr` with 180px/220px sidebar minimums and 16px
gaps; at 761–1150px, two columns use `.8fr / 2.5fr` with upcoming information below
the center and a one-row timeline. At 760px and below, household/balance, center,
and upcoming panels stack in that order, with a two-row, 15-column timeline. At
480px and below, center padding tightens to 20px and upcoming content is one column.
The 12px outer margins, 8px main padding, panel sizes, typography, and separators
come from `design/figma-prototype/src/game-session.css`. Existing precise monetary
formatting, unavailable-data messages, and run identifiers remain functional.
The existing application header/footer and avatar artwork are preserved.

After the owned run loads, `services/householdExpenses.ts` reads its pinned-edition
persona expense definitions and run-specific expense occurrences. Available
occurrences supply their own amount, due day, and payment timestamp; names come
only from the selected household's definitions. Recorded payments are displayed
separately. With no occurrences, the UI explicitly labels the saved household
schedule and its first due dates; it does not expand recurrence or infer payment
status. Lists are ordered by due day, with unknown dates last. Expense read
failures do not hide the run's balance or substitute mock data. No runtime mock
financial values are used. Starting-balance, income-received, and expenses-charged
totals remain unavailable because the current loaded state does not supply those
historical totals. This milestone adds reads and presentation only, with no
financial calculations, payment processing, or state synchronization.

The following describes the broader intended simulation behavior.

Setup proceeds through Household and Review. The household selection is explicit. CAC support is deferred: the client will offer it as an option after players complete a regular run without it, so runs are currently without support. Review allows the household to be changed before confirmation; confirmation starts a new run and locks the setup. The household selection is temporary frontend state until a run is created.

The decision screen displays the current day, balance, upcoming expenses, scenario, and applicable choices. Selecting an option changes temporary interface state only. Submitting records the decision and applies its approved consequences once. Scheduled scenarios and income occurrences use one authoritative, idempotent charge/credit path. A required payable event that cannot be paid ends the run with its actual day and reason. The interface displays a successful inline recap only after commitment succeeds.

The recap shows balance before, cost today, balance after, projected balance after upcoming expenses, and circumstance changes. Projected expenses remain distinct from deductions already applied. Individual players Continue after the committed recap to the next day. Ordinary and employment events occupy separate days; after a failed Day 2 interview, its result and immediate reapplication remain on Day 2 before advancing. Automatic income notices do not consume another scenario. Normal completion follows Day 30. End Simulation and inability to pay produce clearly labeled partial summaries. Replay returns to household selection and creates a separate run with fresh state.

CAC support availability and actual assistance use are separate. Enabling support during setup allows relevant assistance choices; it does not automatically grant financial benefits.

### Group simulation

Hosts create sessions with join codes and choose whether CAC support is available. Participants join, vote for one shared household, and mark ready. The winning household supplies one session balance, expense schedule, employment outcome, and scenario state. Participants cast replaceable votes while a round is open; the host closes voting, reveals results, advances the protected shared state, and can end the session. Supabase distributes authorized updates while the backend enforces host ownership and participant membership.

### Educational comparisons and CAC information

The interface shows approved question-linked community statistics and a separate interactive data page. Its measures include decision distributions, ending-balance distributions, CAC support use, and community context. Population statistics and simulation response aggregates have separate labels and sources. Charts use the populations, filters, and denominators defined in the UI specification. Missing comparisons do not prevent gameplay.

The public Explore Data page (`/data`) is a separate data explorer for the six scenario categories. Its topic structure lives in `frontend/src/pages/public/data/dataExplorerContent.ts`; CAC outcome facts come from the newest published content edition through the public `get_published_cac_facts` RPC (the CAC facts staff publish in the CMS); and every other figure is a published statistic read through the two public explorer RPCs, so the page opens an anonymous Auth session like the simulation. The statistics are refreshed from FRED, EIA, Census and Fulton County open data by the `refresh-explorer-statistics` Edge Function on a monthly pg_cron schedule and publish with no staff approval; see `docs/data-explorer.md` and `docs/explorer-statistics-catalog.md`.

Public navigation and results provide client-approved CAC information and donation links. The application does not process donation payments.

### Employee administration

CAC employees sign in using Supabase Auth and must also have staff authorization. The portal supports editing statistics and scenario questions, validates changes, and reports save success only after persistence. New runs use newly saved content; active runs retain their original content version. Sign-out ends protected access.

Interface details, theme tokens, accessibility, loading states, and error behavior are specified in [UI specification](../design/ui-spec.md) and [User flows](../design/user-flows.md).

## 4. Backend and persistence responsibilities

The frontend accesses Supabase through the JavaScript client. Protected backend operations validate ownership, current run state, scenario/choice relationships, CAC support eligibility, and content-version consistency.

Decision commitment calculates consequences from trusted content and updates responses, finances, and progress atomically. Duplicate clicks, retries, and refreshes must not repeat financial effects or response counts. Ended runs and sessions reject further decisions. Same-browser refresh restores committed state, including recaps and results, rather than starting a new run.

The documented application entities are:

| Area                   | Entities                                                                                                                               | Purpose                                                                                            |
| ---------------------- | -------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| Simulation content     | `categories`, `personas`, `persona_categories`, `scenarios`, `scenario_personas`, `service_coverage`, `choices`, `cac_support_effects` | Edition-scoped route coverage, household definitions, scenarios, decisions, and assistance effects |
| Educational statistics | `statistics`, `scenario_statistics`                                                                                                    | Source-backed figures and links to relevant scenarios                                              |
| Gameplay records       | `playthroughs`, `playthrough_expenses`, `player_responses`                                                                             | Run state, bill occurrences, and committed decisions                                               |
| Group coordination     | `group_sessions`                                                                                                                       | Facilitated sessions and participant association                                                   |
| Content history        | `content_versions`, `scenario_generation_requests`, `source_bindings`                                                                  | Immutable published editions, pending drafts, generation review, and resolved-cost provenance      |

Individual playthroughs have no group association; group playthroughs reference their session. Scenarios belong to content versions. Supabase supplies `auth.users` separately from the application entities. Detailed fields and relationships are defined in [Data model](data-model.md); proposed SQL types and constraints there remain proposals rather than an implemented schema.

## 5. External data boundary

[External data and API integration](api.md) identifies Census ACS, HUD Fair Market Rents and Income Limits, BLS occupational wage data, USDA food plans, EIA electricity prices, FRED price indices, FINRA survey data, and CAC-provided community information as intended sources. Monthly checks run at the first midnight in `America/New_York`; refreshes are staged for staff approval.

The data-processing boundary accommodates API retrieval and reviewed dataset imports. It validates inputs and preserves source, units, geography, reporting period, and retrieval/import context. Simulation content references approved economic values, and application rules define their financial effects. External API credentials remain outside browser code.

Community figures provide educational context; simulation aggregates describe recorded runs and responses. Replays do not represent unique people. Data updates preserve reproducible outcomes for existing runs.

## 6. Security and privacy

[Security and privacy](security.md) governs the application's access boundaries:

- Players and hosts use internal Supabase anonymous sessions without entering names, email addresses, or passwords. Staff authentication and authorization are separate capabilities.
- Row Level Security and minimal grants protect every table exposed through the Data API. Private run access requires verified ownership; group controls require verified host authority.
- Protected operations calculate financial effects from trusted content rather than client-supplied balances or costs.
- The browser may contain the Supabase URL and publishable key. Service-role keys, database credentials, and external API secrets remain server-side.
- Public comparison payloads contain aggregates only. Public filtered cohorts smaller than five eligible runs/responses are suppressed as specified in the security document.
- The application uses fictional finances and does not collect participants' real household financial information. Content changes preserve historical references and record staff actions.

These protections apply to database/API calls and realtime subscriptions as well as visible interface controls.

## 7. Development and verification

The frontend uses Node.js 24 and the committed npm lockfile. `frontend/.env.example` defines `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`; `frontend/src/lib/supabaseClient.ts` creates the client and rejects missing values when the module is loaded.

The Frontend CI workflow at `.github/workflows/ci.yml` runs on pushes and pull requests. It installs dependencies with `npm ci`, checks formatting, runs ESLint and TypeScript checks, executes tests, and builds production assets. Current tests cover routing placeholders, shared controls, and UI state/service scaffolding; gameplay and backend tests must be added alongside implementation. CI configuration alone does not establish that a particular run passed.

Agent workflow and verification commands are defined in the root [AGENTS.md](../AGENTS.md).

## 8. Related specifications

- [Data model](data-model.md): entities, relationships, and database design.
- [External data and API integration](api.md): data sources and processing boundaries.
- [Security and privacy](security.md): authentication, authorization, privacy, and protected operations.
- [UI specification](../design/ui-spec.md): screens, presentation, accessibility, and chart definitions.
- [User flows](../design/user-flows.md): setup, gameplay, recovery, group, and staff journeys.
- [CMS CAC facts](cms-cac-facts.md): staff-edited, edition-scoped CAC statistics and their connection to scenario facts.
- [Agent instructions](../AGENTS.md): development process and verification requirements.
