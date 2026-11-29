# System architecture

This document describes the repository architecture. It does not certify that the current branch, migrations, functions, or schedules are deployed to hosted services. Use deployment records and authorized environment checks for hosted status.

## Overview

```text
Players and staff
       |
React + TypeScript application (Cloudflare Pages architecture)
       | Supabase client / publishable key
Supabase Auth, Postgres + RLS, protected database functions
       |
Server-side Edge Functions <---- external data providers
       ^
Supabase Cron schedules selected refresh work
```

The frontend is under `frontend/`. Database migrations and function code are under `supabase/`. The browser uses the Supabase URL and publishable key; privileged database and provider credentials belong in server-side secret configuration.

## Frontend

React, TypeScript, Vite, and React Router implement public pages, individual gameplay, group sessions, Explore Data, and staff-facing administration. `src/services/` owns backend access and response mapping; components render state and collect interaction. The client does not own authoritative balances or published content. See the [frontend guide](../frontend/README.md).

## Supabase and authorization

PostgreSQL stores edition-scoped content, playthrough/session records, numerical data, and supporting associations. Row Level Security limits table access; protected SQL functions validate and commit operations that need atomicity or elevated access. Migrations define repository history and current intended schema changes, but their presence alone does not prove they were applied to a particular hosted project.

Players and group participants use anonymous Auth sessions. Staff use Supabase Auth plus a separate database authorization check. Frontend route guards improve navigation but do not replace database authorization. See [security requirements](security.md).

## Gameplay and historical editions

A published `content_versions` edition groups the content and numerical values available for new playthroughs. A playthrough stores its starting `version_id`; gameplay reads that edition so later publication does not replace the content in an existing run. Responses and financial changes are committed through protected operations. Group session and participant state are likewise persisted through database-backed services. See [data model](data-model.md) and [scenario rules](scenarios.md).

## Two publication workflows

### CMS content publication

The staff dashboard reads edition-scoped personas, scenarios, jobs, services, and statistics. Staff-facing content and edition publication are handled through the CMS/database content model. The current dashboard panels are primarily a read-only content viewer; do not describe them as a complete editing or publishing workflow without verifying the relevant implementation.

### Numerical source refresh and publication

The game-data refresh path is distinct from CMS editing. The JSON catalog at `supabase/functions/_shared/game-data-catalog.json` supplies authored scenario/fact definitions, price bindings, baselines, household parameters, refresh policy, and provider-related configuration. The refresh Edge Function and shared adapters fetch and validate provider data, derive candidate values, and send a candidate edition to protected database functions. CMS/database numerical associations constrain which fields may be changed; database validation and publication functions record/publish the resulting immutable edition. The CMS does not author all formulas, provider adapters, or refresh policy.

Explore Data has a separate statistics path: provider adapters fetch/derive observations; `refresh-explorer-statistics` orchestrates the work; database recording/publication functions apply the configured statistic rules. Its automatic publication behavior is defined in migrations. Do not conflate Explore Data statistics with scenario price/fact refresh.

## External providers, Edge Functions, and Cron

The repository includes refresh integrations for BLS, RentCast, EIA, Census, FRED, and Fulton County open data. Provider adapters contain endpoint-specific parsing and validation; shared refresh code handles derivations such as CPI adjustments, weighted rents, and population-specific statistics. `refresh-game-data` orchestrates scenario numerical refresh and calls database RPCs. `refresh-explorer-statistics` orchestrates Explore Data observation refresh. Supabase Cron migrations configure scheduled calls in the database; schedule files do not prove the job is installed or currently running in hosted Supabase.

Provider secrets are configured for Edge Functions through Supabase secret management, with variable names documented in `supabase/functions/.env.example`. Never copy secret values into documentation or client configuration. See [API integrations](api.md) and [game-data operations](supabase-game-data-setup.md).

## Installation and deployment boundary

Supabase installation is a staged, manually controlled process. Do not infer installation state from migration files or automatically apply migrations. Review the current setup guide and the user-maintained local database guide before database work. Cloudflare Pages hosting and deep-link behavior also require deployment-specific verification. This repository overview is not deployment authorization.
