# CAC Poverty Exercise

The CAC Poverty Exercise is a college capstone project built with the Community Assistance Center (CAC) in Sandy Springs, Georgia. It is an educational web application about household budgeting, employment, expenses, and community support. Players make decisions for a simulated household; each playthrough uses a pinned content edition.

## What the repository contains

The application includes individual simulation gameplay, employment and bill decisions, facilitated group sessions, public Explore Data, and a staff CMS/Editor for edition-scoped scenarios, personas, jobs, facts, expenses, and publication review. Numerical source management and evidence have a separate staff workflow. The repository includes Supabase migrations, Edge Functions, provider adapters, installation SQL, and verification tooling.

These describe repository implementation, not a blanket claim that every migration, worker, schedule, or frontend release is installed in hosted services. See the staged [CMS installation guide](docs/sql/cms-installation/README.md) and its explicit release gates before considering database operations.

## Technology

The frontend uses React, TypeScript, Vite, and React Router. Supabase provides PostgreSQL, Auth, Row Level Security, database functions, and Edge Functions. Cloudflare Pages is the selected frontend hosting architecture. Provider credentials and privileged operations remain server-side.

## Start developing

Requirements: Node.js 24.x and npm. From the repository root:

```sh
cd frontend
npm ci
cp .env.example .env.local
```

Set the local Supabase URL and publishable key in `frontend/.env.local` using approved development values. Never put privileged/provider secrets in frontend variables or commit local environment files. Then run `npm run dev`.

From `frontend/`, the standard checks are `npm run format:check`, `npm run lint`, `npm run typecheck`, `npm test`, and `npm run build`. These do not verify hosted database policies or deployment.

## Documentation

- [Documentation index](docs/README.md) — guide to current documentation, operational instructions, and dated evidence.
- [Frontend development guide](frontend/README.md)
- [System architecture](docs/architecture.md)
- [Database model](docs/data-model.md)
- [External data integrations](docs/api.md)
- [Scenario rules and content](docs/scenarios.md)
- [Data Explorer](docs/data-explorer.md) and [statistics catalog](docs/explorer-statistics-catalog.md)
- [Numerical refresh operations](docs/supabase-game-data-setup.md)
- [Four-stage CMS installation package](docs/sql/cms-installation/README.md)
- [Security requirements](docs/security.md)

Dated implementation and verification records preserve history and evidence; follow maintained guides for current procedures and confirm deployment state independently.
