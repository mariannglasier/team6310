# Decision: minimum-change automatic numerical refresh

Recommendation only, November 25, 2026. All four preceding investigations were read in full. Evidence is repository capability, not verified deployment. No implementation, SQL, provider requests, generators or database operations were performed. This document does not approve installation of the gated compatibility proposal.

## Recommended architecture

**Adapt the existing relational copy and publication mechanisms into shared private internals, with distinct staff and maintenance authorization entry points. Keep current provider adapters/calculations, but remove their authority to construct authored content.**

A maintenance request must select the current published relational graph, copy it completely, apply an explicitly authorized numerical change plan, validate both gameplay compatibility and preservation, then publish atomically through the shared publication lifecycle. No scenario, choice, expense or fact may be invented from a catalog when the corresponding current relational row is absent.

This is the smallest credible change because `cms_create_draft` already captures twelve tables in one statement, remaps identities/FKs and omits generated columns (`20261117020650_cms_scenario_workspace.sql:88–130`). The atomic-publication patch supports CMS sources and choice order (`20261118131554_cms_atomic_publication.sql:35–50`). Final `cms_publish_draft` already has locking, review, validation, permits, selector agreement and audit (`20261118185602_cms_minimum_publication.sql:244–292`). Reuse these mechanisms rather than introduce another independent copy loop, validator and status-flip path.

**Not reusable unchanged:** public CMS RPCs. They require active staff, create staff-owned workspaces, use Auth-linked actor records and enforce staff-only triggers. A service-role caller cannot legitimately impersonate staff. Setting cms_managed=false solely to avoid these checks is not acceptable. Refactoring must preserve public staff checks and explicitly authorize a narrow, transaction/version-bound maintenance operation inside the same protections. Maintenance must not acquire a general ability to edit existing CMS drafts.

The gated proposal supplies useful examples of source projection, ancestry and receipts, but duplicates publication and has unresolved preservation defects. It is neither the implementation specification nor a shortcut to approval.

### Comparison of viable approaches

| Approach | Feasibility / cost | Decision |
| --- | --- | --- |
| Adapt relational copy/publication | Existing graph and transactional mechanisms can be factored; authorization/audit changes and copy completeness need integration tests | **Recommended.** Most direct preservation contract and least need to serialize authored content again |
| Rework existing publisher around faithful CMS-derived graph | Can preserve public maintenance RPC name, but a full JSON reconstruction layer must retain every optional field, relationship and future extension | Retain entry-point compatibility where practical, **not** a second authored-graph serialization authority. No smaller proven implementation than sharing copy internals |
| Separate observation persistence from publication | Strong responsibility boundary, but a separately orchestrated observation platform adds state/operations and still needs a safe automatic publisher | Keep logical separation and capture observations/provenance needed for retries. Do not build a general observation platform as prerequisite. Automatic publication remains required |

## Reuse unchanged versus modify

### Reusable unchanged behavior/components

- Provider parsers, validation and calculations: `game-data.mjs:monthlyCpi`, `cpiPrice`, `electricityBill`, `rentcastMarket`, `weightedRents`, `refreshWages`; `census-facts.mjs:fetchCensusFacts`. Their extraction/identity rules must remain covered by existing tests. New parameter plumbing may be needed; this is not a promise that the entire module remains byte-identical.
- Existing CPI baselines, rent allocation and tax simulation formulas in `integrations/game_data/catalog.mjs`, retained as approved input definitions rather than narrative authority.
- Employment/scenario/bill/group gameplay RPCs and run/session edition pins. No gameplay redesign is needed for content preservation.
- PostgreSQL-generated weekly income: `20261027063526_add_curated_bls_jobs_and_employment_links.sql:16`. Preserve authored hours and omit the generated column on copy.
- Current source claim/cache mechanisms and provider failures/carry-forward behavior, subject to the existing dry-run policy. Source retrieval need not reconstruct scenarios.

### Exact change boundaries

| Component | Required change, bounded to the decision |
| --- | --- |
| `cms_create_draft`, `cms_private.lineage`, `choice_order` (`20261117020650`, patched by `20261118131554`) | Extract reusable graph capture/remapping/copy behavior. Keep staff wrapper unchanged in authority. Cover custom rows, optional links and generated columns; do not expose an unauthenticated generic copier |
| `cms_publication_preflight`, `publication_route`, `publication_events`, `publication_rule` (final routing migration `20261125211451`) | Share content validation through an internal authorized caller; preserve checklist. Reconcile capped bills/private FKs, current runtime contracts and two-persona requirement. Remove raw player/group row exposure from diagnostics |
| `cms_publish_draft`, `cms_private.version_guard`, `content_guard`, `publication_permits`, `publications` | Factor one finalization mechanism. Introduce explicit maintenance authorization/audit semantics, not fake staff Auth users or generic bypass flags. Preserve actor/revision/request/source/transaction binding and published immutability |
| `publish_scenario_source_edition(jsonb)` (effective main replacement `20261117004053` plus later patches) | Preserve a reviewed maintenance entry point if useful, but replace catalog reconstruction with shared graph-copy/validation/finalization calls. Remove fixed card/four-persona/name regeneration requirements. Keep historical rows untouched |
| `refresh-game-data/index.ts:89–155,157–248` | Pass validated observations/source-slot values and source/head identity rather than authored construction payload. Scope Census explicitly. Review ready-result reuse against changed CMS head; preserve authorized automatic operation |
| `game-data.mjs:refreshCatalog` and `census-facts.mjs:applyCensusFacts` | Separate numerical results/provenance from card/choice/fact mutation. Retain calculations, error handling and carry-forward; numerical renderer inputs must not replace arbitrary staff text |
| Source association resolution (currently catalog keys; proposal `capture/project/resolve_bindings/ancestors`) | Establish only reviewed existing source→destination slots. Do not infer associations by title/name or install the proposal as-is. Fix branch scope and relationship/coordinate identity before reuse |
| `scenario_edition_prices.source_snapshot`, refresh results and retry/audit records | Retain provider-compatible continuation data and provenance independently from the authored graph; record observed versus effective values/source parent explicitly in the publication evidence |
| `tools/build_cms_installation.py` and single-file installer | Ultimately render the reviewed shared definitions and explicit expected contracts; fix snapshot SQL and earlier review defects. Keep unconditional gate throughout this preparation; do not regenerate captured hosted evidence |

These are forward-change targets. The original thirteen CMS migrations, committed routing fix and historical main migrations remain evidence, not files to rewrite during implementation.

## Smallest numerical allowlist

Every permitted write requires an explicit, validated association and ownership decision for that slot. Presence of a catalog value, a BLS URL or an unchanged-looking number is not authorization.

| Destination | Permitted numerical responsibility | Boundaries |
| --- | --- | --- |
| jobs.median_hourly_wage | Validated OEWS wage | Stable SOC/area association; never change hours, title, skills, approval or requirements |
| scenario_edition_prices.clothing_cost | Existing indexed clothing input | Preserve individual pinning and current group behavior |
| persona_expenses.amount | Associated rent/EIA/indexed bill amount | Never change name, due day, recurrence or household assignment |
| persona_expenses.late_fee_amount | Separately associated indexed fixed fee | Not inferred from principal; no new fee rules |
| choices.balance_change | Associated ordinary cost or approved tax net calculation | Never change choice text, CAC flag, destination or scenario assignment |
| choices.upfront_cost | Explicit associated affordability/paid-fee amount | Preserve its relationship to signed effect; not a second deduction |

Generated `jobs.weekly_gross_income` may change only as the dependency consequence of authorized wage input. It is not a direct update target. `personas.general_starting_balance` is **excluded from routine provider writes by default**: the current Alex override is a fixed simulation profile input, not an externally retrieved observation. Retain the approved baseline in content; any future refreshable starting-balance association requires an explicit decision.

Necessary provenance is a separate allowlist, not arbitrary editorial access: observation period/year, provider identity, retrieval time and effective source references must accompany the authorized value in snapshot/audit evidence. Updating relational `wage_year`, `wage_source_url` or `last_synced_at` requires the slot's explicit provenance ownership and consistent coordinate validation; do not silently overwrite a staff citation. Current main updates all four wage fields (`20261117061147_monthly_carry_forward.sql:24–35`); the proposal omits last_synced_at from its wage projection.

### Mixed fields: decision required before complete rollout

- `scenario_fact_copy.display_text`, `copy_kind`, `source_url`, `reporting_period`, `evidence`, `verified`: ACS/CPI/EIA currently update rendered text, not a separate numerical fact column. **Default preservation: unchanged authored fields.** Whether and how a source-owned numerical rendering may update them remains an explicit ownership decision.
- Tax `choices.response_text`: the proposal updates it alongside refund/fee money. That is narrative authority and is excluded from the numerical allowlist. Decide how approved financial updates stay consistent with displayed monetary statements before enabling those affected slots.
- Static CAC facts, scenario descriptions, choice text, schedules, metadata and support relationships are never numerical refresh targets.

Unresolved mixed ownership must fail visibly for an affected publication that cannot remain coherent; it must not be resolved by silently replacing prose, falsifying freshness or dropping a required numerical update. This is a rollout prerequisite, not permission to disable automatic publication generally.

## Observation, snapshot and effective-value relationship

Provider observations describe what was retrieved, for which geography/period, with which outcome. Calculation results describe proposed effective values for associated slots. Authored overrides may keep an effective content value different from the newest provider value. The provider snapshot must not be treated as authoritative authored content.

A successful publication must retain its exact source graph/head, observation/calculation inputs, associations, applied values, skipped/overridden values, provenance and result identity. A failed retrieval may retain validated prior usable observations under existing carry-forward policy, with truthful period/status. New observations must not be labeled applied merely because they were fetched. Active gameplay continues reading its pinned published values.

Reuse existing operational result/cache and price snapshot formats where compatible; do not require a new generalized data platform. The exact minimal durable association/audit representation still needs specification, particularly because current CMS audit actor fields require Auth users while maintenance has a different principal. No replacement schema is selected here.

## Publication contract

1. **Authorization:** separate staff and service-role entry checks, shared protected internals; no staff impersonation, no broad CMS permit, no automatic change to an existing editor draft.
2. **Concurrency:** retain advisory key `(6310,1115)`; choose/revalidate source and associations under the publication transaction. An old payload must not silently bind to a newly published graph. Source changes require recalculation/review of the change plan or a deterministic retry failure.
3. **Atomicity:** copy, remap, apply allowed fields, validate, audit and finalize in one transaction. Earlier provider cache writes may survive failure; partial content or advanced default must not.
4. **Ordering:** retain allocation guard/uniqueness; use one monotonic publication-time rule across callers; verify individual/group default agreement before commit. Do not change gameplay selectors to hide disagreement.
5. **Validation:** combine existing gameplay checks with full graph-preservation checks under lineage. Row counts alone do not establish preservation. Schema extensions or unresolved mappings must fail closed.
6. **Retries:** exact operation identity binds source, observations, association plan and parameters; retries return original result, conflicting reuse fails. A no-op observation check must not rebuild content; whether unchanged effective values warrant a new edition is an explicit operational decision, not a route to narrative regeneration.
7. **Audit/immutability:** distinguish staff and maintenance principals; record source/result and numerical delta/provenance; preserve historical records and runs. Repair metadata must be supplied before publication, never UPDATEd afterward.
8. **Dry run:** cannot publish or mutate protected CMS records. Existing normal dry runs persist operational claims/cache/results (`index.ts:224–243`); keep or revise that operational behavior explicitly, independently of protected content.

## Retire alternative authoring authorities

| Existing path | Required disposition |
| --- | --- |
| Catalog-driven scenario/choice/fact/expense INSERT loops in automatic publisher | Retire as routine refresh authority; retain numerical/provider input definitions |
| `build-library-edition.mjs` and generated `scenario-library-facts-fixes.sql` / older development SQL | Stop treating direct rebuild-and-publish output as a supported ongoing content authority; historical artifacts stay preserved |
| `build-authored-copy-edition.mjs` / `restore-authored-facts.sql` | Reconcile with the authorized preservation path; remove catalog narrative replacement and trailing published-summary UPDATE from any supported future caller |
| `birthday-removal-and-coworker-lunch.sql` | Historical one-time content correction, not a reusable refresh alternative; same post-publication update problem |
| Census worker's template/semantic/evidence replacement from imported catalog (`index.ts:120–133`) | Must not regain narrative authority through the “facts-only” path |
| Catalog/Markdown compiler | May remain historical/bootstrap/source-definition tooling; no implicit authority over live CMS-authored graph |

Tests and documentation requiring change: `integrations/game_data/{game-data,census-facts}.test.mjs`; SQL `scenario-source-refresh.sql`, CMS publication/routing suites and fixtures; `tools/test_cms_publication_local_api.py`; importer/source tests where contracts change; artifact/model tests; affected worker/publisher/setup documentation. Keep pure adapter tests, but replace fixed reconstructed-library assertions with graph-preservation assertions. No unrelated Explorer redesign is required.

## Dependency-ordered implementation recommendation

1. **Settle the bounded ownership contract:** approve numerical/provenance allowlists, mixed fact/tax rendering policy, association meaning after rename/reassignment, override ancestry and same-value/no-op semantics. Reconcile the two-persona minimum. These are decisions needed for safe code, not a new CMS interface project.
2. **Define preservation fixtures/assertions before changing publication:** custom/disabled/deleted rows, optional links, shared references, choice order, generated columns and old run pins. Specify field-level equality under lineage plus authorized deltas.
3. **Extract shared private copy/validation/finalization from CMS:** keep staff wrapper authorization and semantics; add narrow maintenance authorization/audit support. First prove a no-numerical-change maintenance copy preserves the complete graph.
4. **Separate adapter results from narrative construction:** retain calculations and observation provenance, resolve reviewed associations and produce a typed/allowlisted numerical change plan. No catalog-based row creation fallback.
5. **Replace maintenance publisher internals and reconcile all callers:** same protected lifecycle; current Edge modes, retries, repair/direct builder paths must not leave an alternative catalog publication authority.
6. **Reconcile the single-file installer only after definitions/tests stabilize:** preserve hosted-only differences and historical fingerprints; independently review changed function contracts and install prerequisites. The old proposal remains gated, not automatically installed.
7. **Separately authorize an isolated PostgreSQL/API rehearsal and recovery verification.** No hosted rollout is implied by implementing or passing offline tests.

## Acceptance tests and evidence limits

Required PostgreSQL/API acceptance properties:

- A numerical refresh preserves every authored row's non-authorized fields and all edges under a one-to-one lineage mapping—not merely counts. Duplicate titles and identical monetary amounts must not collapse identities.
- Edited scenario/choice/fact copy, citations, custom bills/recurrence, disabled metadata, support/statistic links and choice order survive unchanged.
- Deleted content stays deleted; newly added or renamed content is not recreated/rebound by catalog identity. Unmapped content survives without invented formulas.
- Only allowlisted associated numerical/provenance fields change; wage recomputes generated gross without altering authored hours.
- Override on branch A does not suppress an untouched sibling branch B. Scenario reassignment cannot use a former household's tax/rent identity; changed wage coordinates cannot register via an unverifiable carried-forward URL.
- Automatic refresh → CMS publication → refresh, and the reverse, retain content and coherent publication heads. Existing old runs/responses/unpaid bills/group sessions remain byte-identical.
- Inject failures after copy, projection, validation, audit and finalization; no partial edition/default is committed. Retry after worker completion-PATCH failure returns the original result.
- Concurrent CMS/source requests, stale ready-result reuse, conflicting retries and provider carry-forward retain truthful source/effective provenance.
- Staff access denial, cross-player diagnostic privacy, maintenance inability to edit existing CMS drafts, immutable published content and dry-run non-publication are tested at the actual permission boundary.
- Existing individual Day 1 fallback, employment/bills and Day 30; existing group behavior; D019 retirement; no caller bypassing shared publication protections.

**Proven repository capabilities:** twelve-table copy/remap, generated-column exclusion, staff revision/receipt checks, transaction-bound permits, gameplay preflight and selector verification; standalone provider calculations and operational persistence already exist.

**Not proven:** that these internals can be factored with identical authorization behavior, that every relevant extension relationship is copied, that current source mappings are complete/correct, or that integrated publication passes PostgreSQL/API/concurrency tests. The gated proposal's static tests prove none of those. Its known malformed snapshot, privacy and binding defects must not be imported as accepted behavior.

**Decision:** reuse and narrowly adapt the relational copy/publication lifecycle; preserve adapter mathematics; revoke catalog reconstruction as a content authority. Mixed-field ownership and maintenance authorization/audit semantics must be decided before implementation can satisfy the complete requirement safely.
