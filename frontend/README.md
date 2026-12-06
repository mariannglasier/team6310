# Frontend development guide

The frontend is a React 19, TypeScript, and Vite application. It uses React Router for browser routes and Supabase JS for authenticated data access. The database remains authoritative for protected gameplay state and published content. A component or migration in this repository is not proof of hosted deployment.

## Local development

Use Node.js 24.x and npm. From `frontend/`:

```sh
npm ci
cp .env.example .env.local
npm run dev
```

Configure `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` in the ignored local file with approved development-project values. Public pages may render without them, but backend-backed features need a configured client and corresponding backend. Never put a service-role key or provider credentials in frontend configuration.

Useful commands:

```sh
npm run format:check
npm run lint
npm run typecheck
npm test
npm run build
npm run test:e2e
```

`npm run preview` serves a production build locally; it does not deploy it. Playwright browser checks use `test:e2e`. See `playwright.config.ts` and `playwright.local.config.ts` for the distinction between ordinary and local-backend suites. Frontend tests do not verify hosted RLS, database installation, Edge Function deployment, or Cloudflare routing.

## Application organization

- `src/app/` defines routes, shared paths, and the administrative route boundary.
- `src/pages/public/` contains the landing, information, and Explore Data pages.
- `src/pages/individual/` contains household setup, simulation, employment, bills, recovery, and results flows.
- `src/pages/group/` contains host, participant, voting, bill, and group-result flows.
- `src/pages/admin/` contains staff sign-in and dashboard pages. Dashboard panels display scenario, persona, job, service, and statistic content for an edition; they are not general editing or numerical source-ingestion tools.
- `src/components/` contains shared UI and simulation components; `src/layouts/` provides the application shell.
- `src/hooks/` connects page lifecycle to services; `src/state/` holds transient UI state and client snapshots.
- `src/services/` contains Supabase access, content loading, session and gameplay operations, and mapping/validation of returned data.
- `src/types/` defines frontend domain and read models. These types are not a complete database schema.

Routes are declared in `src/app/AppRoutes.tsx`. Browser-history routing requires the hosting layer to serve the SPA entry document for deep links; hosted behavior must be verified independently.

## Authentication and staff access

Players and group participants use anonymous Supabase Auth sessions. Protected database operations and row-level policies, rather than possession of a run or join identifier, must enforce ownership and membership. Staff sign in with Supabase Auth and require a separate database staff authorization check. The frontend route boundary is a user-interface guard, not a substitute for database authorization. Do not introduce public registration or expose privileged credentials.

## Gameplay and data access

Individual playthrough creation, restoration, scenario decisions, employment actions, and bill operations are coordinated through services and protected database functions. The frontend displays saved state and recaps; it should not independently write authoritative balances or reapply committed effects after refresh. Group services coordinate session membership and voting while database operations enforce roles and shared/individual state boundaries.

Content reads are edition-scoped. A playthrough retains its starting `version_id`; content updates are for new runs and must not rewrite historical run content or responses. Numerical source refresh is separate from staff CMS content publication; see [architecture](../docs/architecture.md) and [external integrations](../docs/api.md).

Use the existing service layer for backend access and keep temporary selection state separate from committed state. Follow the UI and gameplay rules in [design specifications](../design/ui-spec.md) and [user flows](../design/user-flows.md). Do not infer unsupported schema fields from frontend type names.

## Additional references

- [Root project overview](../README.md)
- [Architecture](../docs/architecture.md)
- [Data model](../docs/data-model.md)
- [Security requirements](../docs/security.md)
- [Local database testing guide](../docs/Local-Database-Manual-Testing-Guide.md)
