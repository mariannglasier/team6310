# CAC Documentation Index

Use this index to find project guides and supporting records. A document's presence does not mean its content is current or deployed. Current guides describe repository behavior and procedures; dated reports record evidence at a point in time. Product approval, implementation evidence, and hosted deployment evidence are different things.

## Getting started and project overview

- [Project README](../README.md) — CAC Poverty Exercise overview, capabilities, stack, quick start, and links for new developers.
- [Frontend development guide](../frontend/README.md) — frontend structure, local setup, services, routes, and checks.
- [Repository instructions](../AGENTS.md) — scoped implementation, security, data-preservation, and verification rules for contributors and coding agents.

## Foundational architecture and technical references

- [System architecture](architecture.md) — current repository components and boundaries, including CMS versus numerical publication.
- [Database and data model](data-model.md) — verified overview of major database concepts; consult migrations for exact schema.
- [External data integrations](api.md) — provider adapters, refresh orchestration, observations, and publication boundaries.
- [Security requirements](security.md) — privacy, authorization, and data-handling expectations. Check implementation-specific claims against current migrations and code.
- [Scenario rules](scenarios.md) — approved gameplay and content requirements, with dated implementation notes that may need reconciliation.

## Features and product behavior

- [Bills system](bills-system.md) — approved bill behavior and implementation evidence.
- [Give Up](give-up.md) — individual-run exit behavior and its verification record.
- [Group join codes and sessions](group-join-codes.md) — approved join/readiness behavior and implementation notes; check the document's status sections for limits.
- [Receipt recaps](receipt-recaps.md) — saved decision and result recap presentation requirements.
- [Persona illustrations](persona-illustrations.md) — adding or replacing frontend household artwork without changing gameplay data.
- [Data Explorer](data-explorer.md) — public Explore Data frontend, its data sources, reads, and rendering.

Feature documents may combine requirements and implementation history. Follow their status labels and linked current code; do not treat an approval record alone as proof of implementation.

## CMS and Editor

The CMS documentation is distributed across feature specifications and implementation records; there is no separate replacement guide in this index.

- [CMS roadmap](cms-roadmap.md) — product direction and prioritization; review dated items against the integrated Editor before treating them as open work.
- [CMS publication design](cms-publication-design.md) — publication contract and implementation history.
- [CMS persistence](cms-persistence.md) — workspace and save/persistence design; explicitly dated and may not cover later UX expansion.
- [Numerical management workflow](cms-numerical-management.md) — staff-facing calculation and source association workflows.
- [Scenario fact authoring](cms-scenario-facts.md), [job editor](cms-job-editor.md), [persona editor design](cms-persona-editor-design.md), and [Editor information policy](cms-editor-information-policy.md) — focused specifications and implementation notes; check each document's status/date.
- [Four-stage CMS installation package](sql/cms-installation/README.md) — authoritative manual installation sequence and safety gates. It states hosted execution is blocked pending separate approvals; it is not deployment authorization.

## Numerical data, providers, and Explore Data

- [Numerical game-data refresh operations](supabase-game-data-setup.md) — recurring scenario numerical refresh responsibilities and prerequisites. This is separate from database installation.
- [Explore Data statistics catalog](explorer-statistics-catalog.md) — migration-defined statistics, sources, provider behavior, and publication rules.
- [Census fact integration](census-fact-integration.md) — scenario Census adapter details; check its scope and status before using it as an operational procedure.
- [Scenario data sourcing](scenario-data-sourcing.md) — detailed scenario baselines, provenance, and unresolved source requirements; it includes historical and pending material.
- [Scenario source bindings](scenario-source-bindings.md) — dated binding inventory; confirm against current catalog and database definitions.
- [Catalog dependency investigation](investigations/catalog-driven-game-data-dependencies.md) — point-in-time analysis of the JSON catalog and maintenance path, including the CPI/EIA accepted-period freshness gap; not a runbook.

The JSON game-data catalog remains an active input to refresh/build tooling. Provider retrieval/calculation code, CMS-managed numerical associations, observations, and database publication are separate parts of the workflow. See [architecture](architecture.md), [API integrations](api.md), and the refresh guide for current repository boundaries.

## Database operations and deployment

- [CMS installation README](sql/cms-installation/README.md) — the four-stage manual installation reference. Preserve its Stage 01 safety gate and approval boundaries. The package does not establish hosted installation.
- [Database backup guide](Manual-Database-Backup-Guide.md) — **user-maintained** instructions; it notes that restore capability is not documented. Do not edit casually or assume a backup is recoverable without a separately verified restore process.
- [Local database manual testing guide](Local-Database-Manual-Testing-Guide.md) — **user-maintained** local workflow; its opening notice prohibits agent edits.
- [Local Supabase verification workflow](local-supabase-verification.md) — isolated local-stack commands and safety checks, with dated verification results; it never targets hosted Supabase.
- [Local scenario preview and fixture workflow](phase-3-local-decisions.md) — specialist development-only fixture instructions; not the normal gameplay path or hosted installation procedure.
- [Temporary integration test](integration-test.md) — development-only diagnostic notes; verify current availability before use.
- [Numerical refresh native verification](numerical-refresh-native-verification.md) — dated rehearsal and rollout evidence, not installation instructions or deployment authorization.

## Historical investigations and verification evidence

These records explain prior decisions, compatibility findings, and checks performed at the time. They are useful for preserving rationale and evidence, but are not automatically current instructions. Verify dates, environment, and supersession notices before relying on them.

- [Architecture records](architecture/) — current numerical-refresh checkpoint/recommendation and the scenario-library dependency investigation; dated analyses are historical evidence, not all approved decisions.
- [CMS and hosted migration investigations](investigations/) — compatibility, migration safety, readiness, and provenance reports.
- [Host-exit lifecycle prototype proposal](investigations/host-exit-ends-group-session-prototype-plan.md) — unadopted design exploration. Its proposed close-on-refresh behavior conflicts with the approved refresh-restoration requirement and current implementation; see [group sessions](group-join-codes.md) for current behavior.
- [CMS content authority and refresh separation](investigations/cms-content-authority-and-refresh-separation.md), [main content and source systems](investigations/main-content-and-source-systems-investigation.md), and [updater write-authority trace](investigations/updater-write-authority-investigation.md) — archived November 25 investigations of the pre-November 26 updater. They preserve historical analysis; current write authority is in [the API guide](api.md#numerical-projection-and-copy-boundary).
- [Hosted CMS execution readiness](investigations/hosted-cms-final-execution-readiness.md) — dated November 27, 2026 readiness evidence; not a statement of current hosted status.
- [Numerical refresh implementation checkpoint](architecture/numerical-refresh-implementation-progress.md) — November 26 local implementation and verification evidence; not deployment authorization.
- [Minimum-change refresh recommendation](architecture/automatic-refresh-minimum-change-decision.md) — November 25 recommendation only, not an approved installation decision.
- [Scenario-library removal investigation](architecture/scenario-library-removal-investigation.md) — dated dependency and preservation analysis, including D019; not a current removal plan.
- [Automatic publisher/CMS compatibility SQL candidate](sql/automatic_publisher_cms_compatibility.sql) — unexecuted, review-only historical artifact; not an operational installation procedure.
- [Hosted schema compatibility](hosted-schema-compatibility.md) and [local schema reconciliation](investigations/local-schema-reconciliation-2026-11-13.md) — dated compatibility and local catalog evidence; do not infer present hosted state.
- [CMS migration merge audit](cms-migration-merge-audit.md) and [CMS existing-database installation analysis](cms-existing-database-installation.md) — historical review material. The staged package linked above is the installation reference.
- [Hosted-schema compatibility and local verification](hosted-schema-compatibility.md) — employment migration compatibility, local implementation/API/browser evidence, and a deployment-review recommendation; it is not deployment authorization.
- [Local schema reconciliation](investigations/local-schema-reconciliation-2026-11-13.md), [Stage 1 local verification](investigations/staff-individual-stage1-local-verification.md), [Stage 3 API verification](investigations/staff-individual-stage3-api-verification.md), and [Stage 4 browser verification](investigations/staff-individual-stage4-browser-verification.md) — dated local evidence; these are not proof of hosted deployment.
- [Content correction and publishing records](investigations/) — [authored fact and bill corrections](investigations/authored-fact-and-bill-corrections.md), [facts fixes part 2](investigations/facts-fixes-part-2.md), and [bill and lunch presentation](investigations/bill-and-lunch-presentation.md) preserve dated approval, edition, and verification evidence. Current authored content and operating rules live in [scenario data sourcing](scenario-data-sourcing.md), [scenario draft library](scenario-draft-library.md), and [the bills guide](bills-system.md); historical reports do not establish current hosted status.
- [Monthly price coverage audit](investigations/monthly-price-coverage-audit.md) — November 17, 2026 snapshot of catalog coverage, observed deployment status, and gaps at that time. It is not a current refresh guide or statement of current hosted status.
- Other dated content/source reports include [starting balance decision](alex-starting-balance.md) and [price/fact inventory](scenario-price-and-fact-inventory.md). Treat their values and status as historical unless confirmed by current artifacts.

## Scenario content, sourcing, and machine-readable data

- [Scenario draft library](scenario-draft-library.md) and [scenario data sourcing](scenario-data-sourcing.md) — authored Markdown inputs compiled by `tools/scenario-library.mjs` into [`scenario-library-draft.json`](data/scenario-library-draft.json). The generated artifact currently has 50 active cards; the Markdown retains 60 D-key sections, including retired entries. These are draft/review artifacts, not published gameplay content.
- [CAC fact pairings](scenario-cac-fact-pairings.md) and [`scenario-cac-fact-pairings.json`](data/scenario-cac-fact-pairings.json) — dated review references; they do not create CMS links or publication state.
- [`cac-service-facts-2025.json`](data/cac-service-facts-2025.json) — dated database snapshot used in scenario fact review, not a live feed. Explore Data separately reads [`frontend/src/data/cac-outcomes.csv`](../frontend/src/data/cac-outcomes.csv), a workbook-derived dataset. The two datasets differ and have not been reconciled; do not substitute them.
- [Scenario prices and fact inventory](scenario-price-and-fact-inventory.md) and [HTML inventory](scenario-price-and-fact-inventory.html) — generated outputs of `tools/build-scenario-inventory.mjs`; the HTML adds search and filtering. They are review artifacts, not independent source data.

Machine-readable files may be authored sources, snapshots, or generated outputs. Do not modify them based only on a related Markdown summary; confirm their role and consumers first.

## Design references and unverified proposals

- [UI specification](../design/ui-spec.md) and [user flows](../design/user-flows.md) — product and interaction requirements; compare with implementation when describing shipped behavior.
- [`design/figma-prototype/`](../design/figma-prototype/) — prototype code and notes; reference material, not automatically the current product specification.
- [`unverified/`](unverified/) — anonymous-account retention and client/server synchronization proposals. They are explicitly unverified, not approved requirements or descriptions of shipped functionality.
