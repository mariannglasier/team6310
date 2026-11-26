> **Current November 17 content:** The active catalog has 50 cards after retiring D052 Maya's birthday. Edition 13 includes coworker-lunch wording and its approved shared-meals fact. Bills now show their stored descriptions with selectable options and Submit decision. See [the current change record](docs/bill-and-lunch-presentation.md). Earlier dated notes below describe prior editions.

> **November 16 facts and prices revision.** The approved changes from facts fixes.docx and facts fixes part 2.pdf are implemented in the source catalog, prepared edition artifact, monthly source adapters and Supabase setup guide. The active catalog has 51 cards. D016/D017/D023/D031/D037/D038/D041/D057/D060 are retired and every household owns a car. See [setup and current verification limits](docs/supabase-game-data-setup.md). Hosted edition 6 with six-ZIP weighted rent and CPI-adjusted household tax credits is deployed. Automatic refreshes use JSON APIs, with BLS inflation for prices lacking a dedicated API. The monthly schedule is active. Live BLS/EIA retrieval passed. RentCast data is cached following the November 17 authorized request. The monthly refresh also publishes validated wages and carries forward prior values when sources fail. Last updated marks retained values. PolicyEngine credentials are no longer required.

> **Scenario library integration ? November 9, 2026:** The hosted development edition 2 (`cba0ec75-2dbf-d329-324c-c6bae6a374e2`) is published. Start a new game to use the library; existing runs remain on their original edition. All 60 logical cards are stored, with household-specific ordinary routes, required Day 18 taxes and independent bills. Car-dependent cards stay disabled until ownership is configured. Committed employment, scenario and bill screens show general context/facts at the bottom, plus an available CAC fact in CAC mode. Draft prices are explicitly authorized for this development edition. Unresolved numerical facts use labeled authored context instead of invented statistics. Bill CAC coverage and automatic source refresh remain unfinished. See [the sourcing and implementation record](docs/scenario-data-sourcing.md#development-gameplay-integration---november-9-2026).
>
> Verification: 288 frontend tests passed (2 opt-in local tests skipped), compiler tests, lint, typecheck and production build; rollback-only database checks completed Day 30 for all households in both modes and verified ownership, retries, tax uniqueness and fee affordability. Four desktop/mobile browser cases completed successfully; the Windows test-server shutdown hung afterward and was interrupted. No test identities or runs were retained.

> Phase 2 server-backed employment is implemented locally, pending migration review and deployment. See [migration effects, recovery and verification limits](docs/phase-2-employment.md). Phase 1 local-only descriptions below are historical.

> Phase 1 employment integration: `/simulation` now embeds a provisional employment walkthrough inside the existing financial tracking interface. Supabase creation/loading is retained; gameplay is local and unpersisted. See [behavior, database prerequisites and limitations](docs/phase-1-employment.md). Older foundation-status descriptions below do not describe this new overlay.

## Development Environment Setup

### Frontend foundation status

React Router connects the responsive landing page and clearly labeled feature placeholders. The landing page links Start simulation, Join a group, and Host a group to existing routes; Learn/Donate use team-approved CAC websites. Explore Data opens `/data`, a static, illustrative data explorer (see [docs/data-explorer.md](docs/data-explorer.md)); it makes no API calls yet. Simulation, internal CAC information, and staff features remain scaffolding. Run `npm ci` in `frontend/` after pulling dependency changes.

| Route | Placeholder |
| --- | --- |
| `/` | Responsive landing page with team-supplied copy |
| `/learn` | CAC information; approved content/destination pending |
| `/data` | Explore Data: static, illustrative explorer for six topics (no API calls) |
| `/donate` | Donation; approved external destination pending |
| `/simulation/introduction` | Legacy URL redirects to `/simulation/individual` |
| `/simulation/individual` | Select an approved published household; Start simulation confirms it through the existing protected start RPC and opens pre-game job search |
| `/simulation/review` | Legacy bookmark redirects to household selection or the existing active run |
| `/simulation` | Server-backed employment flow, saved balance and history totals, automatic payday feedback, and placeholder ordinary scenarios; backend deployment prerequisites still apply |
| `/simulation/results` | Results/summary |
| `/group/host`, `/group/join` | Host and participant entry |
| `/admin/login` | Employee sign-in; no credential collection yet |
| `/admin/dashboard` | Reserved dashboard; redirects to sign-in |
| Any unmatched path | Page-not-found fallback |

The administrative route boundary denies all dashboard entry until trusted Supabase authentication and separately verified staff authorization are integrated. It is only a UI structure and does not establish backend access control. No protected application data is loaded. The individual placeholder can explicitly establish an anonymous participant Auth session; this creates no simulation run or application row. See the frontend guide for local and hosted Auth prerequisites.

Current frontend structure:

```text
frontend/src/
  app/          Route definitions, shared paths, closed admin boundary
  components/   Shared page wrapper and ui/ components
  hooks/        Explicit restoration and temporary choice selection
  layouts/      Shared navigation, content area, and footer
  pages/
    public/     Landing, information, donation, and fallback placeholders
    individual/ Individual simulation and results placeholders
    group/      Host and participant placeholders
    admin/      Sign-in and reserved dashboard placeholders
  assets/       Local assets
  lib/          Existing Supabase client
  services/     Lazy Supabase access and unconnected simulation contract
  state/        UI selection and service-snapshot reducer
  types/        Initial frontend domain/read models
  test/         Test setup
```

Shared UI components include buttons/router links, forms, text/textarea/select fields, radio cards, navigation, page sections, a controlled native dialog, and four-step setup progress. Roboto 400/500/700 is bundled locally. The exported prototype in `design/figma-prototype/` supplies basic layout references only; repository specifications define behavior and tokens.

The landing page adapts the exported hero/three-card layout with team-supplied copy and repository tokens. It uses the CAC logo and supplied food-pantry photo locally, plus house, receipt, and bar-chart card icons. Text is in `frontend/src/pages/public/landingContent.ts`; approved external destinations are in `frontend/src/app/externalLinks.ts`. No other pages were created for the landing story. Run `npm run test:e2e` in `frontend/` for Chrome checks at desktop, tablet, mobile, and 320px widths. See the frontend guide for browser setup and screenshots.

See [Frontend component and architecture guide](frontend/README.md) for usage, extension boundaries, and remaining verification. Frontend read models are not finalized database rows. Simulation service methods deliberately reject calls until protected backend operations are integrated; no local-storage simulation or financial engine was copied from the prototype.

Routing uses browser history. The deployment must serve the SPA entry document for application deep links; confirm that behavior on Cloudflare Pages before claiming deployed refresh support. Local route tests use a memory router. Public pages do not require Supabase credentials. Explicit participant session preparation on the individual placeholder requires the environment values below; it reuses the lazy centralized client.

### Prerequisites

Before running the project, make sure you have the following installed:

- [Node.js](https://nodejs.org/) (version 24.x)
- npm (included with Node.js)
- [Git](https://git-scm.com/downloads)

### 1. Clone the Repository

Clone the repository to your local machine:

```bash
git clone https://github.com/mariannglasier/team6310.git
```

Navigate to the project directory:

```bash
cd team6310
```

### 2. Install Dependencies

Navigate to the frontend directory containing `package.json`:

```bash
cd frontend
```

Install the required dependencies:

```bash
npm ci
```

### 3. Configure Environment Variables

This project uses Supabase for backend services. Before running the application, configure your local environment variables.

1. In the `frontend` directory, locate the `.env.example` file.
2. Create a copy of `.env.example` and rename it to `.env.local`.
3. Open `.env.local` and replace the placeholder values with your Supabase project credentials.
4. Save the file before starting the development server.

The environment variables should follow the structure provided in `.env.example`.

**Note:** Contact a team member if you need access to the Supabase project credentials. Do not commit `.env.local` to GitHub, as it contains environment-specific configuration. Ensure `.env.local` is included in `.gitignore`.

### 4. Start the Development Server

Once the dependencies and environment variables are configured, run:

```bash
npm run dev
```

Open the local URL displayed in the terminal (typically `http://localhost:5173/`) to view the application.

The development server supports hot module replacement, allowing changes to appear automatically in the browser.

### 4. Run Tests and Code Quality Checks

The following commands are available:

| Command | Description |
|---|---|
| `npm run dev` | Start the development server |
| `npm run build` | Type-check and build the application for production |
| `npm run preview` | Preview the production build locally |
| `npm run test` | Run tests using Vitest |
| `npm run test:watch` | Run tests in watch mode |
| `npm run lint` | Check code for ESLint issues |
| `npm run typecheck` | Check TypeScript types |
| `npm run format` | Format code using Prettier |
| `npm run format:check` | Check code formatting without modifying files |

### 5. Stop the Development Server

Press `Ctrl + C` in the terminal to stop the server.

### Troubleshooting

**Missing dependencies:** Run `npm install` again from the frontend directory.

**Port already in use:** Vite may automatically select another available port. Check the terminal for the correct URL.

**PowerShell execution policy error (Windows):** If PowerShell blocks npm commands, use `npm.cmd install` and `npm.cmd run dev`, or run the commands in Command Prompt.

## BLS wage synchronization

`integrations/bls_oews/` provides read-only BLS OEWS API/file diagnostics for the eight configured Atlanta occupations. Direct job-only draft staging is retired: the CLI requires `--dry-run`, and its database adapter permits GET only. The repository's `refresh-game-data` worker now uses confirmed source associations and shared CMS copy/validation/publication for automatic numerical changes. This describes repository implementation, not hosted installation. See [the implementation checkpoint](docs/architecture/numerical-refresh-implementation-progress.md).

### Where the data comes from and how jobs map

- Measure: median hourly wage, Atlanta-Sandy Springs-Roswell, GA metro (`12060`), cross-industry, latest annual OEWS release (reference month May). Official source: <https://www.bls.gov/oes/tables.htm>; reference profile: <https://data.bls.gov/oesprofile/>.
- Automated path: the BLS Public Data API (the OEWS files on `bls.gov` reject scripted downloads with HTTP 403). The latest published year is detected at run time, not hardcoded.
- Fallback: download the official OEWS metropolitan `.xlsx` (for example `MSA_M2025_dl.xlsx`) in a browser and pass `--file`.
- Mapping (matched to `public.jobs` by `soc_code` and `version_id`): 35-3023 Fast Food Worker; 41-2011 Cashier; 41-2031 Retail Sales Associate; 53-7065 Warehouse Stocker; 37-2011 Janitor / Cleaner; 31-1120 Home Health / Personal Care Aide; 43-4051 Customer Service Representative; 43-9061 General Office Clerk. Edit `integrations/bls_oews/config.py` only with team approval.
- Diagnostic writes: none. The maintenance publisher may change only an explicitly associated `jobs.median_hourly_wage`; PostgreSQL derives gross income from the unchanged authored hours. New observation provenance is stored separately from authored job metadata.

### Run locally

Requires Python 3.11+. From the repository root:

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r integrations/bls_oews/requirements.txt
python -m pytest integrations/bls_oews/tests -q

# Fetch and validate only; nothing is written. Works without Supabase credentials
# (database comparison is then skipped).
python -m integrations.bls_oews.bls_oews_sync --dry-run

# Compare against the database (still read-only) once credentials are set:
python -m integrations.bls_oews.bls_oews_sync --dry-run

# Use a manually downloaded official file instead of the API:
python -m integrations.bls_oews.bls_oews_sync --dry-run --file ~/Downloads/MSA_M2025_dl.xlsx
```

Options: `--version-id <uuid>` targets a specific content version; `--year` is required if the file name has no `M20YY`; `--source-url` sets provenance for `--file` runs. Exit codes: `0` success, `1` some diagnostic wages were missing or invalid, `2` missing configuration, `3` source/database error or protected-content violation.

### Environment variables

| Variable | Required | Notes |
| --- | --- | --- |
| `SUPABASE_URL` | Database dry-runs | Project URL (`https://<ref>.supabase.co`). |
| `SUPABASE_SERVICE_ROLE_KEY` | Database dry-runs | Privileged server-side key. Never put it in `frontend/`, any `VITE_*` variable, Git, docs, or logs. |
| `BLS_API_KEY` | Optional | Free BLS registration key; raises API limits. |

For local runs, export them in your shell or keep them in an untracked file (for example `integrations/bls_oews/.env`, which `.gitignore` excludes) and load it with `set -a; source integrations/bls_oews/.env; set +a`. Use placeholders only in committed files.

### Scheduled workflow

The repository's Supabase `refresh-game-data` worker retains automatic publication for confirmed effective numerical changes. No schedule is changed here. `.github/workflows/bls_oews_sync.yml` is manual and read-only; it cannot create drafts or publish. Source associations and affected tax copy require explicit staff confirmation before their write paths are enabled. The single-file installer remains gated and requires a coordinated worker/SQL rollout after separate rehearsal and authorization.

### CAC administrator review and approval

Review diagnostic before/after values and source coordinates. Author jobs and working hours through the CMS. Confirm source associations on a CMS draft only after reviewing the source/calculation contract; manually changed values remain overrides until explicitly resumed. Existing runs retain their original edition and unpaid obligations. Never repair or edit a published job in place.

### Troubleshooting

- `CONFIGURATION ERROR: Missing required environment variable(s)`: set `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` (or GitHub Actions secrets).
- `BLS API did not succeed` / `REQUEST_NOT_PROCESSED`: daily API limit or outage. Retry later, set `BLS_API_KEY`, or use `--file`.
- HTTP 403 from `bls.gov`: expected for scripts; download the file in a browser and use `--file`.
- `no valid <year> median hourly wage published` / suppressed (`*`, `#`): BLS did not publish a usable value for that occupation and area. The stored wage is left unchanged; ask CAC whether to choose another occupation.
- `hourly median ... disagrees with annual median`: ambiguous source data was rejected; verify against the OEWS profile before proceeding.
- `release ... is older than stored wage_year`: a stale release was ignored.
- `Direct job-only draft staging is retired`: use `--dry-run` for diagnostics. Live numerical changes belong to the protected automatic refresh path.
- `no job row in version`: the importer never inserts jobs into an existing version; ask staff to add the missing CAC job row.

## Group session join codes (November 9, 2026)

Host a Group now creates/restores a database-backed waiting session and displays
its shareable join code. Join a Group enrolls an anonymous player using that code.
See [implementation, connection and verification](docs/group-join-codes.md).
Group gameplay and host advancement are not implemented by this change.
