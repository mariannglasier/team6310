# CAC Poverty Exercise

The CAC Poverty Exercise is a college capstone project built with the Community Assistance Center (CAC) in Sandy Springs, Georgia. It is an educational web application about household budgeting, employment, expenses, and community support. Players make decisions for a simulated household; the application records outcomes against the content edition used for that playthrough.

## What the repository contains

The application includes individual simulation gameplay, employment and bill decisions, group sessions, a public Explore Data experience, and staff-facing content administration. The staff dashboard provides read-only views of published content. The repository also contains database migrations, source refresh Edge Functions, and tools for preparing scenario content and numerical editions.

These capabilities are present in the repository. This README does not establish which code, migrations, functions, or scheduled jobs are currently deployed to a hosted environment. Consult the deployment and verification records before relying on hosted availability.

## Technology

The frontend uses React, TypeScript, Vite, and React Router. Supabase provides PostgreSQL, Auth, Row Level Security, database functions, and Edge Functions. Cloudflare Pages is the selected frontend hosting architecture. External numerical data is retrieved by server-side functions; provider keys are not used in browser code.

## Start developing

Requirements: Node.js 24.x and npm. From the repository root:

```sh
cd frontend
npm ci
cp .env.example .env.local
```

Set the local Supabase URL and publishable key in `frontend/.env.local` using the project’s approved development configuration. Never put service-role or provider secrets in frontend variables or commit local environment files. Then run:

```sh
npm run dev
```

Run frontend checks from `frontend/` with `npm run format:check`, `npm run lint`, `npm run typecheck`, `npm test`, and `npm run build`. Local checks do not verify hosted database policies or deployment.

## Documentation

- [Frontend development guide](frontend/README.md)
- [System architecture](docs/architecture.md)
- [Database model](docs/data-model.md)
- [External data integrations](docs/api.md)
- [Scenario rules and content](docs/scenarios.md)
- [Database installation and game-data operations](docs/supabase-game-data-setup.md)
- [Security requirements](docs/security.md)

The repository also contains dated implementation and verification records. Treat them as historical evidence unless a document explicitly describes a current procedure.
