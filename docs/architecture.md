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

The `refresh-game-data` Edge Function imports the active JSON simulation catalog. In the current maintenance path it supplies provider/calculation bindings, baselines, household and ZIP inputs, policy, and logical keys needed by adapters. Shared code retrieves and derives candidate values. The worker's `numericalOnly` path returns calculations and observations before the old catalog narrative-construction path; the JSON catalog is therefore still an active dependency, but it does not publish CMS-authored content or authorize database destinations.

Edition-local CMS numerical associations bind a supported calculation to a specific field and source definition. Only confirmed, non-overridden, definition-compatible associations can produce eligible observations. The service-only database publisher checks the source edition and association revision, applies its field allowlist, records immutable observation/effect/operation evidence, and publishes through the edition lifecycle. Provider retrieval, observations, and a published numerical edition are distinct states. See [external integrations](api.md#scenario-numerical-maintenance) and [refresh operations](supabase-game-data-setup.md).

The CMS content publisher remains a separate staff-authorized workflow for saved editorial drafts. The two paths share protected database copy/validation/finalization internals, but the automatic numerical path does not impersonate staff or accept arbitrary catalog content. See [CMS publication design](cms-publication-design.md) and [staff numerical management](cms-numerical-management.md).

Explore Data is another separate pipeline, with its own definitions, observations, provider adapters, publication logic, and public read RPCs. See [Data Explorer](data-explorer.md) and its [statistics catalog](explorer-statistics-catalog.md).

## Providers, Edge Functions, and Cron

Repository integrations include BLS, RentCast, EIA, Census, FRED, and Fulton County open data. Provider adapters parse and validate provider-specific results; shared code performs configured derivations. `refresh-game-data` orchestrates game numerical maintenance. `refresh-explorer-statistics` orchestrates Explore Data observations. Supabase Cron migrations define scheduled invocations, but a checked-in schedule is not evidence of hosted installation or current operation.

Provider credentials belong in server-side Edge Function secret configuration, not browser code. See [external integrations](api.md) and [numerical refresh operations](supabase-game-data-setup.md).

Detailed implementation and local verification evidence is recorded in the [numerical refresh implementation checkpoint](architecture/numerical-refresh-implementation-progress.md). It documents repository/test evidence, not hosted installation or deployment.

## Installation and deployment boundary

Follow [docs/sql/cms-installation/README.md](../docs/sql/cms-installation/README.md) for the staged manual installation order, safety checks, and release prerequisites. It is not authorization to execute SQL. Do not reconstruct migration history, reset hosted Supabase, or automatically apply migrations. Cloudflare Pages release and deep-link behavior require separate deployment verification.
