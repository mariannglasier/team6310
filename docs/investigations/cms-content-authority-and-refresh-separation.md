# CMS content authority and numerical refresh separation

> **Archived point-in-time investigation — November 25, 2026.** Its descriptions of the then-current automatic publisher and proposed compatibility path predate the November 26 shared-copy/numerical-maintenance implementation. For current repository behavior, see [the API write-authority reference](../api.md#numerical-projection-and-copy-boundary), [CMS publication design](../cms-publication-design.md), and [numerical refresh operations](../supabase-game-data-setup.md). This record preserves analysis and evidence from that date; it does not describe hosted deployment.

Investigation only, November 25, 2026. Scope: integrated repository implementation and gated compatibility proposal. The three preceding investigations were read in full before preparing this document and are preserved unchanged. No SQL, provider request, database connection, deployment inspection, generator or installation was executed. Definitions below do not establish deployed behavior.

## 1. Canonical content graph: facts versus intended authority

The intended authority is the published relational graph. The implementation currently grants CMS **editing authority over only part of that graph**. Copying a field does not mean staff can edit it, and a provider-populated column is not inherently authorized for future automatic replacement.

The exact copied set is declared by `cms_create_draft(uuid,text,uuid)` in `supabase/migrations/20261117020650_cms_scenario_workspace.sql:88`: jobs, personas, scenarios, choices, persona_expenses, statistics, cac_support_effects, scenario_statistics, scenario_library_metadata, scenario_fact_copy, scenario_bill_links, scenario_edition_prices. The schema appendix gives each table's captured columns, PK/unique/FK definitions. It is captured repository evidence; the initial schema migration is empty.

| Table / ownership | Actual authored, sourced and derived fields | Required consumers / authority limitation |
| --- | --- | --- |
| content_versions / publication envelope | IDs, number, lifecycle, actor/time/summary; cms_managed added by CMS | Number allocated by trigger; publication time/status protected. Not editable economic content |
| scenarios / edition | title,description,category_id,persona_intent,schedule_type,default_day | Individual eligibility; group sequence; recaps. CMS edits these, including household assignment |
| choices / scenario+edition | choice_text,response_text,balance_change,upfront_cost,requires_cac,next_scenario_id | Submission validates membership, finances and support. All editable; financial ownership depends on explicit source association, not just column type |
| personas / edition | name,description,general_starting_balance,skills; legacy weekly_income/starting_job_id | Setup, employment, assigned scenarios, expenses and groups. CMS edits details/balance/skills, initializes new personas unemployed; it is not a general initial-income/job editor |
| jobs / edition | Authored descriptive/requirement/approval fields and hours; wage/year/source can be externally derived | weekly_gross_income is GENERATED ALWAYS STORED round(wage × hours,2), not authored. CMS can edit wage and provenance too; source ownership is not exclusive in current code |
| persona_expenses / persona+edition | name,amount,first_due_day,repeat_interval_days,late_fee_amount | Individual and group calendars; independent of whether linked scenario is selectable. CMS edits these; amount and fee can have different source ownership |
| scenario_library_metadata / scenario+edition | library_key,engine,enabled,requires_employment | Ordinary selection, recap identity, rent priority and library guards. CMS creates/copies these but does not expose a complete editor |
| scenario_fact_copy / scenario+edition+role | display_text,source_url,reporting_period,copy_kind,verified; semantic_key,evidence | Recaps and contextual reporting. CMS edits a subset; semantic identity/evidence are protected through the current editor, not configurable source bindings |
| statistics / edition | description,value,unit,geography,data_period,source_url,last_reviewed_at | Context/statistical reference data; copied and viewed, not fully editable through current CMS |
| scenario_statistics / relationship+edition | scenario_id,statistic_id,fact_role | Statistical/context relationships; copied, not full editor coverage |
| cac_support_effects / choice+edition | assistance_amount,response_text,explanation | Legacy support content; copied, no complete editor. Ordinary submission rejects unsupported support-effect records |
| scenario_bill_links / relationship+edition | expense_id,scenario_id | Bill description and recap context; copied, no complete link editor |
| scenario_edition_prices / edition singleton | clothing_cost; source_snapshot provider transport JSON | Individual clothing and carry-forward. CMS copies, does not expose price/source configuration |

Shared references outside the copied edition graph: categories, cac_services, cac_service_facts, Auth identities and staff authorization. Their IDs must remain resolvable, but they are not cloned. Explorer observations, external outcome CSVs and runtime records are separate domains. They must not be silently folded into “CMS authored edition.”

### Identity is not one universal logical key

Physical UUIDs are remapped on copy. `cms_private.lineage` preserves source→draft UUID relationships for seven entity families. `library_key` is a logical card key, duplicated across household-specific scenario rows; it is not a universally unique scenario identifier. Choices have no general source-choice-key column. Jobs have edition/SOC uniqueness; source provenance additionally uses area and URL. Facts have role and semantic identity, which are not interchangeable with physical scenario UUID. Price rows use version_id itself as their identity.

Consequently a preservation comparison needs the mapping/relationships, not UUID equality across editions or title matching. The schema appendix includes actual uniqueness restrictions; conceptual logical identity must not be inferred solely from names.

```mermaid
flowchart TD
 V[content_versions] --> J[jobs]
 V --> P[personas]
 J -->|starting_job_id reference| P
 P --> S[scenarios: persona_intent]
 P --> E[persona_expenses]
 S --> C[choices]
 C -->|optional next_scenario_id| S
 S --> M[scenario_library_metadata]
 S --> F[scenario_fact_copy]
 S --> L[scenario_bill_links]
 E --> L
 S --> SS[scenario_statistics]
 ST[statistics] --> SS
 C --> A[cac_support_effects]
 V --> PR[scenario_edition_prices]
```

The arrows express reference/dependency direction for understanding; they do not imply cascading deletion or universal composite-edition enforcement. Actual constraints are in the appendix.

## 2. Publication lifecycle and every identified publication path

### CMS lifecycle

1. Frontend `frontend/src/services/cms.ts` calls protected draft/save/review/publish RPCs. Authoring operations enforce active staff, workspace revision and request identity; scenario/persona/job paths restrict permitted fields.
2. `cms_create_draft` captures the source graph in one SQL statement, inserts new content identity/lineage, copies rows and later choice-order patches. `20261118131554_cms_atomic_publication.sql` removes the original non-CMS-source restriction and allows historical CMS publication copies.
3. `cms_publication_preflight(uuid)` inspects saved content, relationships, route assumptions, jobs, constraints and runtime hashes. Final rules/preflight come from `20261125211451_individual_publication_routing.sql`, layered on minimum-publication behavior. No SQL is run by this investigation.
4. `cms_publish_draft(uuid,integer,uuid,text,jsonb)` final body is `20261118185602_cms_minimum_publication.sql:244–292`: advisory lock, workspace/revision/head checks, content/reference table locks, preflight, transaction-bound permit, publication status/timestamp update, selector agreement check, workspace revision/audit receipt, permit removal. Failure aborts its transaction.
5. `cms_private.version_guard()` protects the CMS transition; content guards and library/job/fact/price guards restrict mutation. These have different scope; the gated installer adds broader all-published protection and metadata freezing, not already assumed installed.
6. Individual setup orders visible versions by number (`contentService.ts:142–163`, relying on RLS); group configuration orders published_at then UUID (`20261118013343_four_character_group_codes.sql:37–44`). `cms_private.publication_heads` explicitly models both. Active playthrough/session records retain version pins and occurrence snapshots.
7. `cms_recover_draft` creates a new draft from the latest publication after an old draft is overtaken; it does not merge old draft edits automatically or mutate historical published content.

### Publication authority inventory

| Caller / writer | Graph behavior | Important boundary |
| --- | --- | --- |
| CMS publish RPC | Publishes existing saved draft graph without catalog regeneration | Staff-authorized, permit/audit-bound; validation gaps remain |
| `refresh-game-data/index.ts:240–248` → `publish_scenario_source_edition(jsonb)` | Copies jobs/personas; rebuilds scenarios/choices/facts/expenses/metadata/links | Current main source publisher, not safe general relational carry-forward |
| Census branch `index.ts:89–155` → same RPC | Modifies previous provider catalog facts, but downstream SQL still reconstructs graph | Numerically/factually scoped HTTP operation does not restrict publisher graph writes |
| Direct service-role publisher RPC | Same SQL behavior, independently of Edge readiness logic | RPC validation is its own boundary; callers can bypass worker retrieval checks |
| `tools/build-library-edition.mjs` → `scenario-library-facts-fixes.sql` | Direct fixed-library construction and publish UPDATE | Bypasses publisher; generated artifact not safe to replay blindly |
| `scenario-library-development.sql` | Earlier explicit library publication artifact | Historical content path; does not become harmless just because not imported by frontend |
| `tools/build-authored-copy-edition.mjs` → `restore-authored-facts.sql` | Payload repair → same automatic RPC → summary UPDATE | Conflicts with proposed published-metadata freeze |
| `birthday-removal-and-coworker-lunch.sql` | Edits provider catalog D046/D052 → same RPC → summary UPDATE | Not a full relational clone; another caller requiring compatibility review |
| Gated compatibility replacement, installer lines 2703–2891 | Copies twelve relational tables, changes projected bound field bundles, publishes | Proposed only; not approved architecture or established deployment |
| Fixtures/API setup helpers and privileged direct SQL | Can insert/publish synthetic editions or directly change status | Test/admin capability, not a production preservation guarantee |

The base/replacement automatic publisher is defined in `20261117003427_scenario_source_refresh.sql` and `20261117004053_fix_source_edition_validation.sql`, then patched by `17053718`, `17061147`, `18020000`, and `18030000`. Earlier definitions must not be treated as simultaneously active alternatives. Historical captured hosted code also has a D019 exclusion absent from main. Explorer publication functions act on statistical observations, not simulation content versions.

```mermaid
flowchart LR
 A[CMS edits] --> D[Relational draft]
 D --> R[Review / publish RPC] --> P[Published graph]
 P --> G[Pinned gameplay]
 P --> Q[Copy source]
 Q --> U[Potential next relational snapshot]
 O[Provider observations and formulas] --> N[Authorized numerical projections]
 N --> U
 X[Current main catalog reconstruction] -->|conflicting authority| P
```

The potential copy/update boundary in this diagram is an option being examined, not implemented replacement behavior.

## 3. Minimum refresh surface: destination and ownership matrix

“Numerical-only” below means a destination can change without rewriting staff-authored prose/relationships, subject to an explicit ownership decision. It does not mean the existing publisher is already restricted that way.

| Observation/input | Transformation | SQL destination / identity | Type and current override behavior |
| --- | --- | --- | --- |
| OEWS hourly median or annual wage | Annual/2080 fallback, validation, currency rounding | jobs.median_hourly_wage; SOC/area series; also wage_year,wage_source_url,last_synced_at in main | Number plus provenance. Main overwrites matching new job by SOC/year; proposal guards wage bundle/coordinates, but omits last_synced_at projection |
| Authored weekly hours | Multiply by hourly, round to cents | jobs.weekly_gross_income generated from hours_per_week | Derived number; hours have no provider binding. Source wage update necessarily changes generated gross but must not change authored hours |
| CPI clothing baseline | baseline × latest/baseline CPI | scenario_edition_prices.clothing_cost; clothing slot | Number; no CMS price editor. Individual run pins price; group remains $60. Proposed binding supports override, main does not compare authored price |
| RentCast listing rent | Bedroom/listing weighted mean × named household share | persona_expenses.amount; D006 household/profile | Number; main reconstructs bill. Proposal amount binding compares value and expense name, not every household relationship |
| EIA residential revenue/customers | revenue × 1,000,000 / customers | persona_expenses.amount; D007 | Number with reporting-period provenance; independent of Explorer price series |
| Other bill baselines and CPI | indexed baseline amount | persona_expenses.amount; card:bill slot | Number; staff values exist but main does not recognize overrides |
| Fee baseline/CPI | indexed fixed fee | persona_expenses.late_fee_amount; card:fee slot | Separate number/binding from principal; schedule and name are authored, not derived from fee |
| Ordinary scenario cost baseline/CPI | positive resolved cost → negative balance effect | choices.balance_change; card/choice key | Number; source keys are not stored as general choice columns. Proposal bundles it with upfront_cost |
| Paid tax preparation CPI | indexed fee; affordability and net-effect calculation | choices.upfront_cost and balance_change; D005 PAID | Paired numbers; source fee must not be confused with a second deduction |
| Tax simulation household baseline/CPI | refund profile minus applicable fee | choices.balance_change; D005 choice and original household locator | Number, but proposed tax binding also replaces response_text. Not retrieved from IRS; profile mapping/reassignment needs decision |
| Starting-balance profile | catalog override (currently Alex 1500) | personas.general_starting_balance; named household | Simulation input, not live external observation. Main replacement is unconditional when override supplied; proposal source slot optional |
| ACS numerical facts | fixed cells → percentages/average, template substitution | scenario_fact_copy.display_text,copy_kind,source_url; logical key/semantic role | **Mixed narrative**. Current SQL stores rendered text, not a standalone numeric value for these facts. A strict no-authored-text refresh cannot update a number inside text without an ownership/rendering boundary |
| CPI year-over-year / EIA fact | observation pair or bill statistic → template text | same general fact fields | Mixed; publisher reconstructs verification/evidence. Proposal projects text/kind/URL, not reporting_period/evidence |
| Observation year/period/source | validated provenance rather than financial formula | source_snapshot/freshness, fact source_url and optional reporting_period | Main fact INSERT omits reporting_period; not automatically coherent with refreshed rendering. Current CMS can edit citation/period, so ownership is unresolved |

No provider binding is established for scenarios.title/description, choices.choice_text, metadata engine/enabled/gating, category/persona assignment, choice destination, expense name/schedule, CAC free-form copy, support amounts, or arbitrary statistics. Externally sourced statistics may be read-only context; that does not make them financial effect inputs. Runtime balances, wages already credited and unpaid obligations are outside the refresh destination surface.

The proposal's `capture/project` implementation (`install...:2472–2560`) binds field bundles: wage owns three fields; fact owns three; tax choice owns two money fields plus response text. Expense principal and fee have distinct bindings. Therefore a column-level allowlist must distinguish **staff-owned**, **source-owned**, **derived**, and **mixed/undecided**; no existing flag grants that ownership universally.

## 4. Existing edition-copy capability and limits

**Yes: CMS has a supported staff RPC for copying the declared twelve-table graph into a new draft. No: main does not have an equivalent maintenance publication RPC that can simply be called as that staff workflow.**

Verified copying mechanics, `20261117020650_cms_scenario_workspace.sql:101–130`:

- Captures all twelve table sets in one statement/MVCC snapshot.
- Creates new CMS-managed draft and workspace; serializes allocation.
- Allocates UUID mappings for jobs, personas, scenarios, choices, expenses, statistics and support effects.
- Rewrites version_id, each owned primary identity and catalog-discovered **single-column** FKs into those families. Unknown/missing owned mapping raises.
- Keeps shared references rather than cloning categories/Auth/service registries.
- Inserts rows in dependency order, explicitly omitting generated columns.
- Later atomic-publication migration permits CMS source versions and copies `cms_private.choice_order` using lineage (`20261118131554_cms_atomic_publication.sql:35–50`).

Consequences and limitations:

1. Optional/custom rows in these twelve sets are selected without fixed card counts. Inactive jobs, disabled metadata, custom facts/expenses and optional relationships are copied rather than regenerated.
2. Generated gross is recomputed; equality requires wage/hours inputs to remain equal or an explicitly authorized wage change. Generated values must not be compared as independently authored data.
3. Relationship preservation is bounded by the fixed table/family lists and FK inspection. Composite relationships and future extension tables are not automatically fully remapped. Success is not proof that an uncopied semantic/JSON reference remains correct.
4. Existing gameplay references are not copied into content or repointed. IDs used inside historical employment JSON remain attached to the old run. A generic UUID search-and-replace would be wrong.
5. `cms_managed` forces active-staff protections; service-role maintenance cannot impersonate staff or arbitrarily acquire CMS publication permits. The copy RPC returns a draft, not an authorized automatic publication.
6. Copied table/column triggers still execute. Invalid price/bill/relationship content can cause rollback; copying is not a bypass of constraints.
7. Snapshot copying and data-source freshness are different. Committed CMS copying copies its source's price row if present. The proposed `ensure_snapshot` can supply the latest provider transport snapshot while retaining a historical source's effective price; that semantic distinction needs explicit review.
8. Private CMS audit/workspace records are not “content to clone” wholesale. Choice order is an exception deliberately carried forward. Proposed bindings need ancestry/mapping, not blind copying of receipt/audit rows.
9. `cms_recover_draft` takes a fresh latest-source copy; it does not preserve all edits from the overtaken draft by merging them.

Missing capability is not merely an INSERT loop: it includes maintenance authorization, a reviewed current source/head, preservation-checked mapping, explicit source ownership, snapshot/observation continuity, validation parity, audit/retry semantics and publication atomicity. This names responsibilities, not a replacement schema.

## 5. Exhaustive catalog authority classification and breakage

| Checked-in catalog field family | Classification / authority boundary | Consumers affected if authoring reconstruction is retired |
| --- | --- | --- |
| schemaVersion | Transport compatibility | Builders/snapshots; no evidence it configures gameplay |
| revision | Fixed publisher validation | Existing SQL rejects unexpected revision/card contract |
| refreshPolicy | Refresh claim/cache completion | Worker policy checks and claim RPC |
| sourceHash | Provenance/compatibility | Builders, repair/inventory, snapshots and generated fact evidence |
| baselinePeriod | Financial formula/retrieval input | CPI request window and indexed prices |
| bindings.*.amount/series/source/baselinePeriod | Financial/retrieval definitions and source-slot identity | refreshCatalog and carry-forward; cannot infer original baseline from current money |
| rentZipCodes | External retrieval configuration | ZIP requests/cache controls |
| rentHouseholds.*.bedrooms/share | Financial allocation/profile keys | weightedRents; named persona association is not generic data |
| provisionalRents | Initial/fallback inputs | Rent continuation/readiness |
| startingBalances | Simulation profile/formula input | Publisher persona replacement; no external retrieval needs it |
| clothing,taxFee,taxRefund,refunds | Financial baseline/effective values and household source keys | Calculations and source projection; not authority to replace narrative |
| taxPolicy | Descriptive/historical metadata | Transported description, not executable formula |
| cards[].key | Logical identity and compatibility | Selectors/recaps/bindings/IDs; retiring narrative does not automatically retire keys |
| cards[].title,description,category | Narrative/construction | Publisher, direct SQL builder, repair and inventory; must cease authority over CMS records under objective |
| cards[].engine,intent | Construction/gating input | Publisher and metadata/profile assignment; equivalent behavior must remain even if this representation ceases authority |
| choices[].key | Source identity/construction | Prices and deterministic IDs; no general relational source key equivalent |
| choices[].text,response,requires_cac | Narrative/authored policy | Publisher/direct builder and repairs; must not silently supersede CMS choices |
| choices[].amount,upfront_cost | Financial baseline/effective input | Projection and current INSERTs; ownership requires association, not mere catalog presence |
| facts[].role,semantic_key | Identity/classification | Fact lookup/projection and recap/context construction |
| facts[].text,template | Authored or mixed rendering content | Census/CPI/EIA renderers, publisher, Census template replacement, repairs; removing them breaks current renderer assumptions |
| facts[].copy_kind,source_url,evidence | Editorial/provenance bundle | Adapters/publisher/repairs; database equivalents exist but preservation is not implemented end-to-end |
| bill.day,amount,fee,source | Schedule construction, financial input, provider method | Current builder/publisher and adapter mapping. Only amounts/method belong intrinsically to numerical refresh; changing days is not a price update |

Refresh adds `wages`, `rents`, `freshness`, `checkedAt`, `censusFacts`, fact observations and related provider result metadata. These are retrieved/calculated results, not original narrative inputs. Some objects are retained merely through structuredClone/transport; “present in payload” is not the same as “necessary for HTTP retrieval.”

Direct consumers requiring reconciliation are `refresh-game-data/index.ts` (static import, Census templates, policy), `game-data.mjs:refreshCatalog` (card/choice/fact loops and binding lookup), `census-facts.mjs:applyCensusFacts`, current publisher SQL, `build-library-edition.mjs`, `build-authored-copy-edition.mjs`, `build-scenario-inventory.mjs`, and their compiler/source tests. The removal investigation's full path index distinguishes direct JSON readers from indirect consumers. Gameplay does not directly import either JSON file, but it consumes their relational outputs and retains metadata/key requirements.

## 6. Testable preservation invariants

These are acceptance properties for an eventual implementation, not claims they pass today. Let G be the explicitly selected published source, G′ the proposed next graph, and m the new version's lineage mapping. Let U be the reviewed source-owned field set for this particular update. Equality below excludes allowed physical IDs/version/audit timestamps and includes FK/semantic relationships under m.

| ID | Invariant and edge cases |
| --- | --- |
| P1 | Every scenario in G has exactly one mapped counterpart in G′ with identical title, description, category, assignment and schedule unless a separately authorized authoring operation—not refresh—changed it |
| P2 | Every choice survives with identical text/response/CAC flag/destination under m, except explicitly approved mixed-field rendering. Choices sharing text must remain distinct; ordering survives |
| P3 | Custom/disabled/unassigned/newly added content survives. “Unused” is not deletion authority; unknown source bindings cannot cause catalog fallback to recreate or replace it |
| P4 | Content absent from G stays absent. Deleted catalog cards/choices/facts/expenses are not resurrected by observations or an older provider snapshot |
| P5 | Expenses retain names, due/recurrence schedules and relationships; independent obligations are not deleted when a scenario is disabled/deleted. Retired D019 ancestry receives explicit retirement validation rather than title-based guesses |
| P6 | Metadata, optional facts, statistics, support records and all their relationships preserve cardinality and values outside U; newly added extension relationships are either accounted for or fail closed |
| P7 | Only explicit destination fields in U may change; generated-column changes are limited to the dependency closure of authorized inputs. Wage refresh cannot change authored hours |
| P8 | Source absent/stale/invalid: retain approved prior usable value or reject; never fabricate fresh provenance or overwrite authored content to make validation pass |
| P9 | Authored overrides remain within their intended ancestry/slot. Sibling historical-source copies are not affected by another branch's override. Renaming does not create a guessed source association; reassignment validates household-dependent tax/rent meaning |
| P10 | Numerical fact text, citation, reporting period, evidence and verification remain consistent under a decided ownership rule. No unapproved narrative replacement is hidden as a numerical update |
| P11 | Every published historical row, active run pin, response and unpaid obligation is unchanged; old edition references—including employment JSON IDs—still resolve |
| P12 | Publication is atomic: all of G′ and its provenance/audit commit together or none do. Failure after any copy/update/validation point leaves both default selectors at the prior usable publication |
| P13 | Concurrent CMS/source publications produce unique numbers and coherent timestamps/heads; stale source/head review fails or is explicitly reconciled. It must not silently apply an old association plan to a new graph |
| P14 | Exact retries return the committed result without duplicate editions/effects; conflicting request identity is rejected. Ready-result reuse after CMS changes does not bypass ownership/head checks |
| P15 | Dry run never publishes or mutates protected CMS content/audit/permits. Whether operational claims/cache/observations may persist is specified separately: current normal dry run already writes those records |
| P16 | Group/individual consumers remain valid for the next graph. Existing group 30-question readiness is exposed rather than “fixed” by inserting filler or weakening CMS ownership |

An isolated test should compare complete row sets/relationships under m, not just counts. Duplicate titles, same amounts, NULL optional FKs, changed coordinates, custom source-free rows, all supported persona counts, capped/recurring bills and partial provider failures are necessary witnesses. These statements do not authorize running those tests here.

## 7. Architectural options compared

### A. Copy relational edition; apply narrowly authorized numerical projections

Required repository boundaries: maintenance publisher/copy permissions and source selection; source association resolution; write-field allowlist; coherent provider snapshot/audit; preflight/runtime parity; and callers/repair tools that stop rebuilding narrative. Existing CMS graph copying is evidence of partial capability, not a service-role shortcut. The gated proposal is one unapproved attempt with known defects, not the definition of this option.

Preservation strength: direct relational copy can preserve arbitrary optional/custom content and links when copy coverage/mapping is complete. Main risks: missing extension tables/composite/semantic links, generated columns, incorrect ancestry, mixed fact/tax prose, override state shared across branches, and an observation plan becoming stale during concurrent CMS publication. Migration complexity is moderate to substantial because existing manually installed effects and authorization boundaries require reconciliation. Operationally it can retain automatic publication, but each publication must still pass complete copy/update preservation checks.

### B. Retain publisher entry point; comprehensively reconstruct from CMS-authoritative data

Required changes: replace catalog-authoritative reconstruction inputs with a faithful CMS graph representation in the publisher/payload construction; preserve optional rows, links, metadata, field ownership, IDs/lineage, order, evidence and generated-column behavior; revise adapters/repair/direct builders consistently. Retaining the function name alone gives no preservation guarantee.

Preservation strength: equivalent only if reconstruction is lossless for the entire supported graph. Failure modes: fixed lists/counts, name/key inference, NULL/default changes, serialization omissions, source/CMS read races, and future schema fields silently lost. Migration complexity is high if both JSON and relational representations remain writable authorities. Operational risk includes payload growth and duplicate representations drifting. The current catalog builder is not already a comprehensive CMS serializer.

### C. Separate observation persistence from edition publication

Required changes: worker/claims/persistence boundaries and consumers for independently stored observations; a reviewed mechanism deciding which observations/associations a later edition publication uses; retries, period/provenance retention and authorization. This need not and must not imply mutating prices on an immutable published edition.

Preservation strength: retrieval alone cannot replace CMS narrative if it lacks content publication authority. However it does **not alone satisfy** the existing automatic publication requirement: a publication path must still consume validated observations and preserve the graph. Failure modes: unpublished observations mistaken for active prices, partial source sets, stale associations, inconsistent observed/effective timestamps and ambiguous override approvals. Migration/operational complexity is substantial because two lifecycles and recoverability must be made coherent. It is a responsibility boundary that may coexist with A or B, not proof that automatic publication should be disabled.

| Criterion | A | B | C |
| --- | --- | --- | --- |
| Natural authored-content input | Existing relational graph | Must become a lossless CMS-derived graph, not current catalog | Retrieval has no authored-content input; publication still needs one |
| Existing implementation reuse | CMS copy mechanics, not its staff identity | Current RPC/caller shape, not fixed reconstruction semantics | Existing adapter/result/cache separation is only partial |
| Main preservation risk | Incomplete copy/ownership plan | Incomplete reserialization/reconstruction | Observation/publication lifecycle divergence |
| Immutable edition requirement | Compatible if new graph is published atomically | Compatible if reconstruction is complete/atomic | Not solved by observation storage alone |
| Selection | Not selected here | Not selected here | Not selected here |

## 8. Exact unresolved decisions

1. Which numerical fields are source-owned after staff changes, and what establishes/revokes that ownership? The current editor permits financial edits; a field name is not authorization.
2. Are numerical facts/tax response strings staff prose, source-rendered templates, or mixed content with explicit ownership? Their present storage prevents claiming that all numerical updates are text-free.
3. What source identity survives persona renaming, scenario reassignment and changing job coordinates? Existing household names/card keys are not a complete general association model.
4. Which graph extensions/shared registries count as publication-owned content, and what policy preserves references to them?
5. How should old-source drafts and independently advanced observations interact without cross-branch overrides or silent rebasing?
6. What counts as an approved effective source snapshot when some providers carry forward and others update? What provenance fields must change together?
7. Which administrative repair/direct publication paths remain supported? Their summary UPDATEs and catalog reconstruction conflict with the proposal's protections.
8. Which group readiness constraints must gate a canonical publication? No group engine redesign is authorized by this investigation.
9. How is the two-persona minimum reconciled with current CMS's one-persona acceptance and legacy publisher's four-persona requirement?
10. Which database baseline/effects are actually installed? This cannot be determined without separately authorized discovery; historical captures and repository code are not interchangeable.

## Schema evidence appendix

The following exact columns/default/generated markers and PK/unique/FK definitions are extracted from `docs/sql/cms_hosted_reference_20261125.json` by reading JSON only. They establish the captured representation, not a live database. CMS additions (`cms_managed`, private lineage/order/permits) are supplied by the cited migrations, not fabricated into that earlier capture.

### public.content_versions

```text
version_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
version_number smallint NOT NULL
status text
created_by uuid DEFAULT/EXPRESSION gen_random_uuid()
created_at timestamp with time zone
published_at timestamp with time zone
change_summary text
content_versions_pkey: PRIMARY KEY (version_id)
```

### public.jobs

```text
job_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
version_id uuid
soc_code text NOT NULL
title text NOT NULL
description text
area_code text NOT NULL DEFAULT/EXPRESSION '12060'::text
area_name text NOT NULL DEFAULT/EXPRESSION 'Atlanta-Sandy Springs-Roswell, GA'::text
geography_level text NOT NULL DEFAULT/EXPRESSION 'MSA'::text
wage_year integer
median_hourly_wage numeric(10,2)
hours_per_week numeric(5,2) NOT NULL DEFAULT/EXPRESSION 40
weekly_gross_income numeric(12,2) DEFAULT/EXPRESSION round((median_hourly_wage * hours_per_week), 2) GENERATED s
entry_education text
related_experience text
on_job_training text
simulation_requirements jsonb NOT NULL DEFAULT/EXPRESSION '{}'::jsonb
wage_source_url text NOT NULL DEFAULT/EXPRESSION 'https://www.bls.gov/oes/tables.htm'::text
requirements_source_url text
reviewed_at timestamp with time zone
last_synced_at timestamp with time zone
is_approved boolean NOT NULL DEFAULT/EXPRESSION false
is_active boolean NOT NULL DEFAULT/EXPRESSION false
created_at timestamp with time zone NOT NULL DEFAULT/EXPRESSION now()
needs_english_skills boolean
needs_computer_skills boolean
jobs_pkey: PRIMARY KEY (job_id)
jobs_version_id_soc_code_key: UNIQUE (version_id, soc_code)
jobs_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id)
```

### public.personas

```text
persona_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
name text NOT NULL
description text
general_starting_balance numeric
weekly_income numeric
version_id uuid
starting_job_id uuid
has_english_skills boolean
has_computer_skills boolean
personas_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE
personas_pkey: PRIMARY KEY (persona_id)
personas_starting_job_id_fkey: FOREIGN KEY (starting_job_id) REFERENCES jobs(job_id)
```

### public.scenarios

```text
scenario_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
title text NOT NULL
description text
default_day smallint
version_id uuid
category_id uuid
persona_intent uuid
schedule_type text
scenarios_pkey: PRIMARY KEY (scenario_id)
scenarios_category_id_fkey: FOREIGN KEY (category_id) REFERENCES categories(category_id) ON UPDATE RESTRICT ON DELETE RESTRICT
scenarios_persona_intent_fkey: FOREIGN KEY (persona_intent) REFERENCES personas(persona_id) ON UPDATE RESTRICT ON DELETE RESTRICT
scenarios_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE RESTRICT ON DELETE RESTRICT
```

### public.choices

```text
choice_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
scenario_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
choice_text text
balance_change numeric
response_text text
next_scenario_id uuid DEFAULT/EXPRESSION gen_random_uuid()
version_id uuid DEFAULT/EXPRESSION gen_random_uuid()
requires_cac boolean NOT NULL DEFAULT/EXPRESSION false
upfront_cost numeric NOT NULL DEFAULT/EXPRESSION 0
choices_pkey: PRIMARY KEY (choice_id)
choices_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE
choices_scenario_id_fkey: FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id) ON UPDATE CASCADE ON DELETE CASCADE
choices_next_scenario_id_fkey: FOREIGN KEY (next_scenario_id) REFERENCES scenarios(scenario_id) ON UPDATE CASCADE ON DELETE CASCADE
```

### public.persona_expenses

```text
expense_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
persona_id uuid NOT NULL
name text NOT NULL
amount numeric NOT NULL
first_due_day smallint NOT NULL
repeat_interval_days smallint
version_id uuid NOT NULL
late_fee_amount numeric NOT NULL
persona_expenses_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE
persona_expenses_pkey: PRIMARY KEY (expense_id)
persona_expenses_persona_id_fkey: FOREIGN KEY (persona_id) REFERENCES personas(persona_id) ON UPDATE CASCADE ON DELETE CASCADE
persona_expenses_bill_edition_key: UNIQUE (expense_id, version_id)
```

### public.statistics

```text
statistic_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
description text NOT NULL
value numeric
unit text
geography text
data_period text
source_url text
last_reviewed_at timestamp with time zone
version_id uuid DEFAULT/EXPRESSION gen_random_uuid()
statistics_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id)
statistics_pkey: PRIMARY KEY (statistic_id)
```

### public.cac_support_effects

```text
support_effect_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
choice_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
assistance_amount numeric
response_text text
explanation text
version_id uuid DEFAULT/EXPRESSION gen_random_uuid()
cac_support_effects_pkey: PRIMARY KEY (support_effect_id)
cac_support_effects_choice_id_fkey: FOREIGN KEY (choice_id) REFERENCES choices(choice_id) ON UPDATE CASCADE ON DELETE CASCADE
cac_support_effects_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE
```

### public.scenario_statistics

```text
scenario_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
statistic_id uuid NOT NULL DEFAULT/EXPRESSION gen_random_uuid()
version_id uuid DEFAULT/EXPRESSION gen_random_uuid()
fact_role text
scenario_statistics_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id) ON UPDATE CASCADE ON DELETE CASCADE
scenario_statistics_pkey: PRIMARY KEY (scenario_id)
scenario_statistics_scenario_id_fkey: FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id) ON UPDATE CASCADE ON DELETE CASCADE
scenario_statistics_statistic_id_fkey: FOREIGN KEY (statistic_id) REFERENCES statistics(statistic_id) ON UPDATE CASCADE ON DELETE CASCADE
```

### public.scenario_library_metadata

```text
scenario_id uuid NOT NULL
version_id uuid NOT NULL
library_key text NOT NULL
engine text NOT NULL
requires_employment boolean NOT NULL DEFAULT/EXPRESSION false
enabled boolean NOT NULL DEFAULT/EXPRESSION true
scenario_library_metadata_pkey: PRIMARY KEY (scenario_id)
scenario_library_metadata_version_id_library_key_scenario_i_key: UNIQUE (version_id, library_key, scenario_id)
scenario_library_metadata_scenario_id_fkey: FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id)
scenario_library_metadata_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id)
```

### public.scenario_fact_copy

```text
scenario_id uuid NOT NULL
version_id uuid NOT NULL
fact_role text NOT NULL
semantic_key text NOT NULL
display_text text NOT NULL
source_url text NOT NULL
reporting_period text
evidence jsonb NOT NULL DEFAULT/EXPRESSION '{}'::jsonb
copy_kind text NOT NULL DEFAULT/EXPRESSION 'fact'::text
verified boolean NOT NULL DEFAULT/EXPRESSION false
scenario_fact_copy_pkey: PRIMARY KEY (scenario_id, version_id, fact_role)
scenario_fact_copy_scenario_id_fkey: FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id)
scenario_fact_copy_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id)
```

### public.scenario_bill_links

```text
expense_id uuid NOT NULL
scenario_id uuid NOT NULL
version_id uuid NOT NULL
scenario_bill_links_pkey: PRIMARY KEY (expense_id)
scenario_bill_links_expense_id_fkey: FOREIGN KEY (expense_id) REFERENCES persona_expenses(expense_id)
scenario_bill_links_scenario_id_fkey: FOREIGN KEY (scenario_id) REFERENCES scenarios(scenario_id)
scenario_bill_links_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id)
```

### public.scenario_edition_prices

```text
version_id uuid NOT NULL
clothing_cost numeric NOT NULL
source_snapshot jsonb NOT NULL
scenario_edition_prices_pkey: PRIMARY KEY (version_id)
scenario_edition_prices_version_id_fkey: FOREIGN KEY (version_id) REFERENCES content_versions(version_id)
```

## Final assessment

**Proven from repository evidence:** CMS copying covers a declared twelve-table relational graph with explicit remapping and generated-column handling; main automatic publication does not preserve that graph; numerical updates are mixed with narrative/provenance construction in the current call chain; the gated proposal is not sufficient evidence of an approved or correct preservation architecture.

**Unknown:** deployed definitions/data, completeness of the declared graph for future extensions, required mixed-text ownership, actual source-association coverage and integrated PostgreSQL behavior. No execution claim is made.

**Decisions required before implementation:** source-owned fields and override scope, ownership/rendering of numerical prose, stable association meaning after edits, supported publication/repair paths, observation-to-effective-publication semantics, and the required validation contract. Those decisions—not a wholesale schema redesign or automatic hash regeneration—determine the exact forward repository changes.
