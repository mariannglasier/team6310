# Repository instructions — CAC Poverty Exercise

## Project and authority

This repository supports a college capstone application developed with the Community Assistance Center (CAC) in Sandy Springs, Georgia. Use approved product requirements and recorded team decisions. Distinguish requirements, proposals, repository implementation, and independently verified deployment. Do not invent financial rules, production content, or hosted status.

Start with [README.md](README.md), then read the relevant [architecture](docs/architecture.md), [data model](docs/data-model.md), [external integrations](docs/api.md), [security](docs/security.md), [UI specification](design/ui-spec.md), [user flows](design/user-flows.md), and [scenario rules](docs/scenarios.md). Inspect actual code and SQL before making implementation claims.

## Safe repository work

- Keep changes scoped to the requested task. Preserve existing gameplay behavior, historical playthroughs, published editions, and stable logical identifiers.
- Published content versions are immutable. Active and completed playthroughs remain pinned to their starting `version_id`; content changes must not silently alter historical runs.
- Treat database balances and gameplay state as authoritative. Use protected, idempotent database operations; clients must not independently write authoritative financial state.
- Do not rewrite migration history, reset/recreate hosted Supabase, or automatically apply hosted migrations. Review the installation and deployment instructions and exact SQL artifacts before any authorized database operation. Repository migrations do not prove hosted application.
- Keep CMS-managed content publication distinct from numerical source refresh/publication. The JSON game-data catalog remains an input to refresh/build tooling; do not call it retired or assume CMS editing manages its calculation definitions. See [architecture](docs/architecture.md) and [API/data integrations](docs/api.md).
- Preserve the selected React/TypeScript/Vite, Supabase, and Cloudflare Pages architecture. Do not expose service-role keys, provider secrets, or credentials in browser code, Git, docs, or logs. Do not replace anonymous player authentication or add public registration without approval.
- Apply Row Level Security and equivalent authorization to exposed data and realtime access. A route guard, UUID, or join code alone is not authorization.
- Do not collect real household finances or infer participant demographics from simulation choices. Use approved content and numerical sources; generated narrative is not authoritative data.
- `docs/Local-Database-Manual-Testing-Guide.md` is user-maintained; do not edit it. Do not add one-time migration installation commands to routine startup instructions.

## Implementation and verification

For code or database tasks, inspect conventions and affected tests, make small changes, and verify relevant success, failure, and access-denial cases. Frontend checks are run from `frontend/`:

```sh
npm run format:check
npm run lint
npm run typecheck
npm test
npm run build
```

Run checks appropriate to the task and report actual results. These frontend checks do not establish database policy enforcement or deployment. Do not run tests or mutate external systems for documentation-only tasks unless requested. Never claim deployment, security, or feature completion without evidence.

Read [docs/architecture.md](docs/architecture.md) for current system boundaries and [docs/supabase-game-data-setup.md](docs/supabase-game-data-setup.md) for database/game-data operations. Ask for clarification when a necessary behavior is unresolved or authoritative sources conflict; continue independent work that does not depend on that decision.
