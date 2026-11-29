# System architecture

This describes repository implementation. It does not certify that the current branch, migrations, functions, or schedules are deployed to hosted services. The staged installation package explicitly describes its release gates; see [CMS installation](../docs/sql/cms-installation/README.md).

## Overview

```text
Players and staff
       |
React + TypeScript application (Cloudflare Pages architecture)
       | Supabase client / publishable key
Supabase Auth, Postgres + RLS, protected database functions
       |
Edge Functions <---- external data providers
       ^
Supabase Cron schedules selected refresh work
```

## Frontend

React, TypeScript, Vite, and React Router implement public pages, individual gameplay, group sessions, Explore Data, and staff administration. `frontend/src/services/` coordinates backend access and response validation; components render state and collect interactions. The client does not independently author authoritative balances. See the [frontend guide](../frontend/README.md).

## Supabase and access

PostgreSQL stores edition-scoped content, gameplay/group state, numerical associations and observations. Row Level Security limits direct table access. Protected functions validate and commit operations requiring atomicity or elevated access. Players and group participants use anonymous Auth sessions. Staff use Supabase Auth plus database staff authorization. A frontend route guard does not replace database enforcement.

The repository now includes CMS workspace, editing, publication preflight/contract, and atomic publication migrations and services. The staff Editor supports content workspaces and publication review; numerical management and provider evidence have distinct staff read models and operations. The staged four-file CMS installation package is the authoritative installation sequence. Its Stage 01 foundation SQL still carries an explicit safety gate; the package says hosted execution is blocked pending separate approvals. Do not infer installation from migration presence.

## Content editions and historical gameplay

`content_versions` groups edition-scoped personas, scenarios, choices, jobs, facts, expenses, and related content. CMS publication creates or publishes an edition through protected database contracts. A playthrough pins its starting `version_id`; later publication applies to new runs and does not replace the historical edition or responses of an existing run. Numerical updates also produce immutable published editions, subject to the CMS/database association and publication rules. See [data model](data-model.md).

## Publication and numerical maintenance are separate

### CMS content publication

The CMS manages authored content and publication workflow: scenario/persona/job/fact/expense workspaces, draft changes, validation findings, review, and atomic publication. Numerical management supplies staff-facing calculation/source association controls, review read models, and provider evidence. These capabilities do not mean every refresh formula or provider is edited in the CMS.

### Numerical refresh

The game-data refresh Edge Function orchestrates provider retrieval and candidate processing. The active JSON catalog remains consumed by refresh/build tooling and supplies authored card/fact templates and refresh configuration. The maintenance path uses database-managed numerical associations and shared calculation/validation modules; the database gates eligible fields, records provider observations/evidence, validates candidate changes, and publishes the resulting edition. The catalog is not simply the final publisher, and CMS associations do not themselves perform provider calculations.

Explore Data is another separate pipeline, with its own definitions, observations, provider adapters, publication logic, and public read RPCs. See [Data Explorer](data-explorer.md) and its [statistics catalog](explorer-statistics-catalog.md).

## Providers, Edge Functions, and Cron

Repository integrations include BLS, RentCast, EIA, Census, FRED, and Fulton County open data. Provider adapters parse and validate provider-specific results; shared code performs configured derivations. `refresh-game-data` orchestrates game numerical maintenance. `refresh-explorer-statistics` orchestrates Explore Data observations. Supabase Cron migrations define scheduled invocations, but a checked-in schedule is not evidence of hosted installation or current operation.

Provider credentials belong in server-side Edge Function secret configuration, not browser code. See [external integrations](api.md) and [numerical refresh operations](supabase-game-data-setup.md).

## Installation and deployment boundary

Follow [docs/sql/cms-installation/README.md](../docs/sql/cms-installation/README.md) for the staged manual installation order, safety checks, and release prerequisites. It is not authorization to execute SQL. Do not reconstruct migration history, reset hosted Supabase, or automatically apply migrations. Cloudflare Pages release and deep-link behavior require separate deployment verification.
