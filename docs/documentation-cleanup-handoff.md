# CAC documentation cleanup handoff

This handoff records the documentation cleanup state as of November 28, 2026. It is intended to let a new developer or ChatGPT conversation continue the work without treating historical reports as current instructions or assuming repository implementation is deployed.

## Objectives and working principles

The cleanup prepares CAC's documentation for a capstone project handoff. It aims to make the current application and workflows understandable to developers, preserve approved requirements and useful project history, and distinguish current implementation from historical proposals and hosted state.

Use these principles in later passes:

- Verify implementation claims against checked-in code, migrations, installation artifacts, and tests. A test or local rehearsal is evidence only for its stated scope.
- Distinguish approved requirements, repository implementation, historical findings, and hosted installation/deployment evidence.
- Preserve useful historical decisions and provenance. Age alone does not make a document disposable.
- Preserve JSON, CSV, HTML, and SQL artifacts unless a task explicitly authorizes changes. Do not reconcile the two CAC datasets without maintainer input.
- Preserve user-maintained database guides and their ownership notices.
- Prefer conservative archival over deletion; check links, tooling, and unique evidence before moving a record.
- Do not execute SQL, contact hosted Supabase, or infer production state unless separately authorized.

## Completed cleanup passes

| Pass | Work completed | Important outcome |
| --- | --- | --- |
| 1 — foundational documentation | Updated [`README.md`](../README.md), [`frontend/README.md`](../frontend/README.md), [`AGENTS.md`](../AGENTS.md), [`architecture.md`](architecture.md), [`data-model.md`](data-model.md), and [`api.md`](api.md). | Replaced scaffold-era introductions with repository-backed onboarding and architecture; separated CMS publication from numerical maintenance and retained deployment caveats. |
| 2 — feature and operations | Updated [`data-explorer.md`](data-explorer.md), [`explorer-statistics-catalog.md`](explorer-statistics-catalog.md), and [`supabase-game-data-setup.md`](supabase-game-data-setup.md). | Reconciled Explore Data's published-only reads and automatic publication with its migration-defined rules; documented numerical refresh as a separate workflow and kept the JSON catalog active. |
| 3A — documentation index | Created [`docs/README.md`](README.md). | Added a lightweight index that labels current guidance, dated evidence, user-maintained procedures, proposals, and source/generated artifacts. |
| 3B — scenario, security, CMS entry | Reconciled [`scenarios.md`](scenarios.md) and [`security.md`](security.md), and reviewed the CMS roadmap as an entry point. | Preserved requirements while marking enforcement and deployment claims according to available evidence; kept anonymous-account retention unapproved. |
| 3C — historical and provenance audit | Read-only audit; no files changed. | Identified historical records and scenario artifacts whose approvals, source citations, migration evidence, and provenance must remain discoverable before archival. |
| 3D — scenario data pipeline | Updated [`scenario-data-sourcing.md`](scenario-data-sourcing.md), [`scenario-draft-library.md`](scenario-draft-library.md), [`supabase-game-data-setup.md`](supabase-game-data-setup.md), and [`docs/README.md`](README.md). | Documented authored Markdown → `scenario-library.mjs` → draft JSON, and generated Markdown/HTML inventory outputs; distinguished those artifacts from gameplay publication and numerical refresh. Recorded that the two CAC datasets are different and unresolved. |
| 3E — maintainer-critical findings | Reconciled the maintained architecture, API, numerical operations, numerical management, and CMS publication guides. | Preserved updater write-authority boundaries, separate publication paths, D019/history safeguards, provider failure behavior, and the November 25 recommendation versus later local implementation evidence. |
| 4A — archival readiness | Read-only audit; no files changed. | Recommended conservative candidate dispositions and checked knowledge preservation and path dependencies before moving anything. |
| 4B — controlled archival | Relocated the PR #21 merge record and publisher compatibility proposal into `docs/investigations/`, preserving contents. Updated inbound links and added historical evidence links to [`docs/README.md`](README.md) and a documentation-index link to the root README. | At that point, the proposal remained unexecuted historical design material and its associated SQL stayed in `docs/sql/`. Pass 4H later removed the three superseded Markdown records; the SQL remains as a review-only artifact. No other historical document was moved in Pass 4B. |
| 4H — removal of superseded records | Removed the completed gameplay reconciliation and PR #21 merge records, plus the superseded unexecuted publisher compatibility proposal. | Their durable findings remain in maintained guides and retained architecture investigations. The SQL compatibility candidate remains unexecuted and review-only; the documentation index links to it with that status. |
| 4C — discrepancy audit | Read-only audit; no files changed. | Confirmed the CPI/EIA accepted-period gap and stale CAC bill inventory wording; findings and next work are summarized below. |

## Documentation entry points

- [`README.md`](../README.md): project overview and developer starting point.
- [`frontend/README.md`](../frontend/README.md): frontend organization, local setup, and checks.
- [`AGENTS.md`](../AGENTS.md): repository work rules and preservation/security constraints for contributors and coding agents.
- [`docs/README.md`](README.md): categorized documentation index; it warns that existence does not imply currency or deployment.
- [`architecture.md`](architecture.md): current system boundaries and major workflows.
- [`data-model.md`](data-model.md): database concepts and edition/gameplay relationships.
- [`api.md`](api.md): external integrations, adapters, and server/database responsibilities.
- [`supabase-game-data-setup.md`](supabase-game-data-setup.md): recurring numerical refresh operations, prerequisites, and limits.
- [`docs/sql/cms-installation/README.md`](sql/cms-installation/README.md): authoritative four-stage manual installation package; it does not authorize hosted execution.
- [`cms-numerical-management.md`](cms-numerical-management.md) and [`cms-publication-design.md`](cms-publication-design.md): staff numerical workflow and content publication contract.
- [`scenarios.md`](scenarios.md), [`security.md`](security.md), and [`bills-system.md`](bills-system.md): requirements and feature behavior; check status notes and implementation evidence carefully.

## Architectural facts maintainers must retain

### Two publication workflows

CMS content publication handles authored content drafts, review, staff authorization, and edition publication. Scenario numerical refresh is a separate service-authorized flow: the worker retrieves provider inputs, calculates candidate values, records observations, and submits an allowlisted plan to protected database publication functions. Explore Data is a third, separate statistics pipeline with its own definitions, observations, automatic-publication rules, and published-only public reads. Do not describe all three as one CMS publication process. See [`architecture.md`](architecture.md), [`api.md`](api.md), and [`supabase-game-data-setup.md`](supabase-game-data-setup.md).

### The JSON catalog remains active

`supabase/functions/refresh-game-data/index.ts` imports `supabase/functions/_shared/game-data-catalog.json`; shared adapters/calculations consume its bindings, baselines, provider configuration, profiles, and logical keys. CMS numerical associations constrain which fields may be written; the catalog does not authorize destinations and CMS does not manage all formulas or provider inputs. The worker's current numerical-only path does not use the catalog as an authored-content publisher. `tools/build-library-edition.mjs` is a retired throwing stub, but that does not retire the worker's JSON dependency. Scenario authoring JSON and generated inventory tools are also not gameplay publication mechanisms. See [`api.md`](api.md#scenario-numerical-maintenance) and [`supabase-game-data-setup.md`](supabase-game-data-setup.md#responsibility-boundaries).

### Provider and database responsibilities

Provider adapters retrieve and validate source responses and perform configured derivations. The Edge Function orchestrates refresh, run/evidence handling, and eligible projections. Database functions validate association definitions, source/head and revision, authorization, field bounds, and publication; they record observations/effects/operations and preserve edition history. A provider response is not itself a published value. Provider freshness rules are source-specific.

### Editions and gameplay preservation

Published editions are immutable. New playthroughs use the current publication; existing playthroughs and group sessions remain pinned to their starting `version_id`. Existing responses and bill receipts/obligations are historical gameplay records and must not be rewritten by later publication. Repository and local test evidence do not prove hosted installation.

### Four-stage installation and safety gates

The four-stage package at [`docs/sql/cms-installation/README.md`](sql/cms-installation/README.md) is the installation reference. Stage 01 points to the existing-database foundation installer, whose unconditional safety gate must remain intact pending separate approvals. Stages 02–04 are sequential and require successful verification of the prior stage; `verify_installation_progress.sql` is a read-only progress check. On failure, stop, retain the error, and verify committed stage state rather than rerunning or editing the package. The README explicitly says hosted execution is blocked; its local rehearsal evidence is not deployment evidence.

## Outstanding technical discrepancies and decisions

These are unresolved tasks, not authorization to change implementation or deployment.

| Topic | Current repository evidence | Follow-up needed |
| --- | --- | --- |
| CPI/EIA accepted-period freshness | The CPI adapter selects the newest valid row returned and applies a fixed baseline; EIA requests one descending-period row and validates its shape/population/units. Neither worker nor publication SQL compares the period with prior accepted history. Wage refresh has both worker and database accepted-year floors. The warning in [`catalog-driven-game-data-dependencies.md`](investigations/catalog-driven-game-data-dependencies.md) remains valid. | Decide provider-specific period/revision semantics, then add safeguards and regression tests or make the limitation prominent in operational guidance. Do not assume the documented warning means hosted code has this behavior. |
| D019 retirement | The staged installation publication preflight contains a D019 retirement safeguard, while the checked-in JSON catalog still includes a D019 definition. The installer package remains gated. | Verify the approved treatment of historical D019 references and obtain authorized target-state evidence before claiming hosted enforcement or removing any catalog/content artifact. |
| CAC bill inventory status | `tools/build-scenario-inventory.mjs` hardcodes “CAC bill settlement remains unfinished”; generated Markdown/HTML repeat it. Current repository migration, frontend, and test evidence implement CAC assistance for due/overdue bills on CAC-enabled individual runs. `docs/bills-system.md` contradicts itself: its opening describes the feature, while later sections say assistance is excluded. | Correct the generator and guide in a separately scoped task, then regenerate both inventory outputs only when explicitly authorized. Keep repository implementation distinct from hosted deployment. Also clarify that a logical bill scenario card and an independent bill occurrence are different concepts. |
| Scenario `sourceHash` mismatch | The checked-in draft JSON reports `bda1…e4c0`; the worker catalog reports `5191…ff6b`. The draft compiler hashes the two Markdown inputs; `buildCatalog` carries `library.sourceHash` forward. This suggests the checked-in worker catalog may not correspond to the current draft artifact, but no regeneration or reconciliation was performed. | Determine expected build provenance and whether a catalog refresh is approved. Do not regenerate either JSON artifact as part of documentation cleanup. |
| CAC data sets | `docs/data/cac-service-facts-2025.json` is a dated snapshot; `frontend/src/data/cac-outcomes.csv` is a separate workbook-derived Explore Data input. They have differing values/units and different consumers. | Reconciliation remains unresolved and requires maintainer review. Do not substitute or consolidate them without that input. |
| Anonymous-account retention | [`unverified/Anon Account Retention.md`](unverified/Anon%20Account%20Retention.md) is an unverified proposal, not approved policy. | Human approval and operational safeguards are required before any retention/cleanup behavior is described as policy or implemented. |

## Archival decisions and path dependencies

### Already relocated or removed

The PR #21 merge record and unexecuted publisher compatibility proposal were relocated during Pass 4B, then removed in Pass 4H after their durable findings were confirmed in maintained guides. The gameplay reconciliation report was also removed in Pass 4H because its current requirements and findings are represented in maintained guides. The associated publisher compatibility SQL remains at [`sql/automatic_publisher_cms_compatibility.sql`](sql/automatic_publisher_cms_compatibility.sql) as an unexecuted, review-only artifact. No other records were removed in Pass 4H.

### Keep in place / directly discoverable

- Keep the four-stage installation directory and files together at their current paths; it is operational, ordered, linked, and protected by a safety gate.
- Keep the database backup and local database testing guides in place; they are user-maintained and carry ownership notices.
- Keep hosted migration/readiness reports, the numerical refresh implementation checkpoint, the minimum-change recommendation, and the scenario-library removal investigation accessible at current paths. They are dated evidence/recommendation, not runbooks or approval to deploy.
- Keep employment phase/handoff records, staff authorization and verification records, and scenario sourcing/authoring documents accessible until their unique approvals, constraints, provenance, and verification scope are demonstrably preserved. Do not treat their old implementation status as current instructions.
- Preserve JSON, CSV, HTML, and SQL source/review artifacts. Some are consumed by scripts/tests or form installation evidence; path changes can break tooling and links even when a Markdown link is absent.

### Remaining archival candidates

Pass 4A was an audit, not a blanket move authorization. Completed phase reports, one-time implementation reports, and older verification records may be archive candidates only after checking inbound references and transferring unique requirements, approvals, provenance, and limitations into maintained guides. Keep the original reports as evidence where they document a decision or performed verification. The generated scenario inventory is an output, not a duplicate of its source inputs; it is referenced by documentation and should not be removed as a cleanup shortcut. No remaining candidate has been moved or deleted.

## Recommended next tasks, in priority order

1. **Resolve CAC bill documentation status:** correct the hardcoded generator statement and contradictory sections of `docs/bills-system.md`; update generated Markdown/HTML through an explicitly scoped task and verify individual-run scope and deployment caveats.
2. **Decide CPI/EIA period policy:** specify accepted-period floors, revision handling, provider fallback, and tests before implementation; document that hosted behavior remains unverified absent authorized evidence.
3. **Investigate scenario catalog provenance:** explain or resolve the draft/worker `sourceHash` divergence through approved artifact-generation review; preserve artifacts until then.
4. **Resolve D019 lifecycle evidence:** confirm intended historical/current treatment and the exact hosted gate state through separately authorized procedures; do not infer it from checked-in SQL.
5. **Continue archival incrementally:** choose a small set of completed reports, map each to authoritative maintained guidance, inspect all repository references/tool consumers, and move only after review. Keep user-maintained documents and source artifacts in place.
6. **Request maintainer decision on CAC dataset reconciliation and anonymous retention** before documenting either as settled policy.

Do not begin another broad architecture review. Each follow-up should have a narrow scope, explicit file boundaries, and evidence appropriate to its claim.
