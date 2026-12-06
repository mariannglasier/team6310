# Scenario library authority: dependencies and removal implications

Investigation only, November 25, 2026. Evidence: integrated repository sources, Git history and captured catalog metadata. No database connections, SQL execution, generator execution, implementation changes or commits. The companion [main content and source systems investigation](../investigations/main-content-and-source-systems-investigation.md) is preserved as historical evidence. “Current” in this report means final repository definitions at that time, not verified deployment; later numerical-maintenance implementation is documented in the maintained guides.

The intended direction is treated as the question's premise: CMS-authored relational content must not be replaced by developer catalog content. This report identifies dependencies and preservation obligations; it does not prescribe a replacement schema, interface or implementation sequence.

## 1. `scenario-library-draft.json`: what depends on it

### Generation and direct consumers

The file is itself generated. `tools/scenario-library.mjs:compileLibrary` (line 70) parses `docs/scenario-draft-library.md` and `docs/scenario-data-sourcing.md`. Its CLI at lines 151–175 writes the JSON; `--check` verifies it without regeneration. It loops through D001–D060, excluding `retiredScenarioKeys`, assigns engine classes by number range, marks D005 mandatory and hashes the Markdown inputs. The exported compiler's tests read the Markdown, **not the generated JSON**.

Direct executable consumers:

| Consumer | Exact use | Needs content or only identifiers? |
| --- | --- | --- |
| `tools/build-library-edition.mjs:5–8` | Reads JSON, calls `buildCatalog`, emits SQL and compiled catalog | Full authored content plus financial/classification interpretation |
| `tools/build-scenario-inventory.mjs:9` | Combines JSON, committed SQL, sourcing document, service facts and compiled catalog into documentation | Full descriptive/evidence data, not gameplay execution |
| `integrations/game_data/game-data.test.mjs:17–22` | Builds a catalog for adapter/formula tests | Source definitions plus scenario/fact fixtures |
| `integrations/game_data/census-facts.test.mjs:18` | Builds catalog scenarios/facts for Census tests | Card/semantic IDs and templates, not the full authoring workflow |
| `tools/scenario-library.mjs` CLI | Writes or checks the JSON | Output identity/serialization, not a runtime read |

There is no direct React gameplay import of this file. The Edge worker consumes its compiled descendant, not this JSON. Historical SQL generated from it is self-contained and does not read the file when executed. The complete literal-reference inventory below distinguishes executable consumers from documentation references.

### Information categories and database equivalents

| JSON information | Purpose | Database/CMS equivalent | Loss if only this artifact disappears |
| --- | --- | --- | --- |
| `key`, title, category, situation | Logical identity and narrative | metadata.library_key; scenarios.title/category_id/description | Existing rows survive, but builds/inventories lose their input |
| `type`, engine, personaIntent | Classification and household targeting | metadata.engine; scenarios.persona_intent; partial mapping only | Original broad ALL/CAR/EMPLOYED intent is flattened into household-specific rows |
| eligibility, timing, mandatory | Authoring prose and intended behavior | schedule/default_day and requires_employment cover only parts | No faithful structured database copy of all prose/intent |
| choices.key/text/responseText/requiresCac | Answer identity/copy/support gating | choices fields; no equivalent choice logical-key column | Source choice keys are not fully recoverable from arbitrary CMS choice rows |
| choices.draftExpression/draftCents/outcome | Draft financial expression and explanatory outcome | balance_change/upfront_cost and response_text cover executable effects, not all original expressions | Expressions/conditions cannot be inferred reliably from final money |
| generalFact/cacFact | Text, source URLs, semantic identity, verification/source notes | scenario_fact_copy and sometimes statistics/service relationships | The publisher does not preserve all source notes as equivalent evidence |
| baselineNotes/publicationBlockers | Editorial provenance/checklist suggestions | No exact CMS-managed equivalent | Information remains in source Markdown, not necessarily relational records |
| schemaVersion/status/sourceHash | Artifact format/state/provenance | Provider snapshot preserves some transport provenance; CMS has separate workflow state | Generator provenance is not a gameplay rule |

Most authoring information is **not exclusive to the JSON**: it is parsed from the two Markdown sources. However, it may be absent from the database, and generated classifications/parsed expressions are not necessarily retained elsewhere in the same structured form. The external CPI series, baseline overrides, rent profiles and bill amounts do not all originate in this JSON: `integrations/game_data/catalog.mjs` supplies independent code-authored definitions.

Verified use outside automatic publication: direct SQL library construction, content inventory/report generation and tests. No package/Vite step directly regenerates this library during normal frontend build. Regeneration is an explicit script invocation.

## 2. `game-data-catalog.json`: artifact and runtime configuration

`tools/build-library-edition.mjs:125–135` writes both `supabase/content/scenario-library-facts-fixes.sql` and `supabase/functions/_shared/game-data-catalog.json`; it also writes `docs/scenario-source-bindings.md`. With `GAME_DATA_SNAPSHOT`, it can use the supplied snapshot catalog instead of freshly compiling the library. It is not automatically rebuilt for every refresh.

Direct consumers:

- `supabase/functions/refresh-game-data/index.ts:1`: static JSON import. The worker reads policy/revision, cards, bindings, profiles and baselines, and gives the catalog to `refreshCatalog` and Census logic. Removing the file breaks that import/build.
- `tools/build-authored-copy-edition.mjs:5`: reads the catalog as templates/source identity for generated repair SQL.
- `tools/build-scenario-inventory.mjs:36`: compares compiled content and financial/source definitions in documentation.
- `tools/build-library-edition.mjs`: producer, not a normal read of the checked-in catalog path.

`integrations/game_data/catalog.mjs:buildCatalog` combines authored JSON with **independent hardcoded input**: CPI suffix mappings, revised choice amounts, bill days/fees, fixed tax profiles, rent ZIPs/shares, clothing baseline, starting-balance override and refresh policy. Therefore the checked-in file is simultaneously a **generated artifact**, **deployed runtime configuration**, and **transported authoring source**. It is not independently edited by a supported authoring UI, although manual divergence is technically possible and deployed bundles may lag source files.

| Fields | Actual need |
| --- | --- |
| bindings.amount/series/source/baselinePeriod, wage job coordinates, rentZipCodes/rentHouseholds/provisionalRents, baselinePeriod | Retrieval/formula inputs; not scenario prose |
| clothing/taxFee/refunds/startingBalances | Initial/effective monetary profile inputs; need explicit ownership, not assumed API observations |
| cards.key, choice keys, fact semantic keys | Join/lookup identities used by adapters and publisher |
| fact templates and source metadata | Required by the current fact renderer, although not by the underlying Census/CPI HTTP request |
| card title/description/category/engine/intent, choice text/response, CAC authored copy | Primarily relational-content construction; provider retrieval does not intrinsically require these strings |
| revision/refreshPolicy/sourceHash/freshness | Validation, retry/policy and provenance controls |

The updater could technically be supplied supported source definitions separately from authored narrative, but **the existing code cannot simply use arbitrary database content instead**. The worker passes job rows from the database and previous provider snapshots, yet its adapters expect the catalog's existing identifiers, templates and profiles; main's publisher requires the catalog graph. Removing authoring payloads without changing those consumers is not supported. This is a dependency conclusion, not a proposed replacement design.

```mermaid
flowchart TD
 M[Draft and sourcing Markdown] --> P[compileLibrary]
 P --> J[scenario-library-draft.json]
 J --> B[buildCatalog plus code-authored formula definitions]
 B --> G[build-library-edition]
 G --> C[game-data-catalog.json]
 G --> S[Direct publication SQL]
 C --> E[refresh-game-data Edge worker]
 E --> A[Provider adapters and prior snapshots]
 A --> R[Resolved catalog]
 R --> U[Main automatic publisher: rebuild]
 C --> T[Authored-copy repair generator]
 J --> I[Inventory and tests]
 C --> I
 U --> D[Relational gameplay content]
 S --> D
 D --> V[Gameplay RPCs]
```

## 3. `scenario_library_metadata`: introduction, full role and dependencies

### Schema and history

Introduced by `supabase/migrations/20261109181822_library_routing.sql:5`, in commit `746a6db` (“Integrate development scenario library and committed recap fact cards”). The migration comment explicitly retained old scheduling for editions without library metadata. Historical interpretation: this was an integration bridge for a library/pool and recap model, not a declaration that metadata should remain the authoring authority forever. The comment and diff support that interpretation; no separate complete historical decision record is assumed.

```sql
CREATE TABLE public.scenario_library_metadata (
 scenario_id uuid PRIMARY KEY REFERENCES public.scenarios(scenario_id),
 version_id uuid NOT NULL REFERENCES public.content_versions(version_id),
 library_key text NOT NULL CHECK(library_key ~ '^D[0-9]{3}$'),
 engine text NOT NULL CHECK(engine IN ('ordinary','employment','bill')),
 requires_employment boolean NOT NULL DEFAULT false,
 enabled boolean NOT NULL DEFAULT true,
 UNIQUE(version_id,library_key,scenario_id)
);
```

At most one metadata row per physical scenario; multiple household scenarios can share a key. Separate FKs do not enforce matching scenario/version pairs. PK and UNIQUE create indexes. RLS/published-read policy and library/CMS write guards apply. No JSON file is required for PostgreSQL to retain existing metadata rows.

**Before it existed:** `20261107010000_scenario_decisions_and_scheduling.sql:manage_scheduled_scenario_progression()` selected a persona's scheduled scenario for the current day and rejected ambiguous same-day candidates. Employment already had its protected hardcoded sequence. Independent bill scheduling also predated metadata.

**Introduction enabled:** non-scheduled ordinary pool selection, enabled/employment filtering, logical-card recap lookup, and library-edition immutability classification. It did not introduce configurable employment execution. The old edition-wide routing switch/exhaustion exception was later replaced by `20261125211451_individual_publication_routing.sql`.

### Current readers/writers and what must survive

| Consumer | Fields / behavior | Removal impact |
| --- | --- | --- |
| `public.individual_scenario_candidates(uuid,uuid,integer,boolean)` | JOIN by scenario/version; engine, enabled, requires_employment; D005 exclusion from pool | Gameplay-critical: missing table errors; removing rows makes non-scheduled pool scenarios ineligible |
| `manage_scheduled_scenario_progression()` | Calls shared helper, ranks scheduled before pool, prevents repeats, respects actual bills | Its behavior depends indirectly on metadata even without the old edition-wide switch |
| `get_event_recap_facts(uuid,text)` | D001–D004 keys resolve household recap scenario; stage/day authorization | Employment still works without fact copy, but existing recap lookup fails if table is dropped |
| `get_scenario_recap_facts`, group fact RPC | Read scenario fact rows; not a generic metadata engine dispatcher | Do not infer metadata controls every fact/eligibility path |
| `capped_bill_schedule(uuid,uuid)` | Linked D006 gets rent priority | Dropping table breaks initialization; removing D006 identity can change which six bills are selected |
| `guard_published_library_content()` and its five triggers | Existence of any metadata identifies protected library editions | Removing rows can remove this protection; dropping table breaks guards. Must preserve immutability behavior |
| CMS `cms_create_draft`, copy/lineage loops | Copies table with remapped scenario/version IDs | Table is explicitly included; dropping it breaks copying |
| CMS `cms_save_scenario` / bundle/content RPCs | New metadata row, max library key with floor D060, ordinary engine/default flags | Mandatory write dependency, not complete metadata editing capability |
| CMS delete scenario/draft | Includes metadata in reference inspection/deletion | Explicit table/regclass dependencies |
| `publication_route`, `publication_events`, preflight | Ordinary eligibility; employment recap keys; D005 tax diagnostics; supported content analysis | Must reconcile with any removal; not safe to ignore because final checks are warnings in some cases |
| Original publisher, generated library SQL | Creates metadata for every generated persona/card; intent/engine classification | Catalog-construction dependency |
| Gated publisher/binding seed | Copies metadata, uses keys to identify source-bound rows; D019 checks | Proposal still depends on library identity, despite preserving authored structure |
| Frontend `EmploymentPanel.tsx:269–274` and `scenarioFacts.ts:35` | Sends/validates D001–D004 event keys | Frontend does not directly select metadata, but retains indirect key dependency |
| Edge worker | Reads catalog keys/intent/templates; calls publisher | No direct REST read/write of metadata was identified |

The appendix inventories every repository path containing the table name, including old migrations, fixtures and generated candidate SQL. Those are not all independent current runtime functions: historical definitions are superseded, and fixtures are tests rather than deployed behavior.

### Identity and hardcoded behavior

`library_key` does all three: identifies content, selects special behavior, and connects financial source definitions.

| Identifier(s) | Verified special role |
| --- | --- |
| D001–D004 | Employment recap event identities; compiler marks employment engine. Frontend maps committed employment stages to these keys. They do not define interviews/hiring |
| D005 | Tax scenario; catalog compiler marks mandatory; legacy publisher schedules Day 18 and constructs household refund/paid-preparation choices; ordinary helper excludes it from non-scheduled pool; preflight tax diagnostics |
| D006 | Rent bill identity and first-priority occurrence in capped bill schedule; household RentCast profile mapping |
| D007 | EIA-derived electricity bill |
| D008–D015, D018, D020 | Code-authored independent bills, days, baseline amounts and fees |
| D025 | Additional employment-required selection rule; revised choice costs |
| D019 | Hosted-only retired duplicate-rent identity; compatibility proposal seed/projection/preflight guards. Main generator does not universally exclude it |
| D016,D017,D023,D031,D037,D038,D041,D052,D057,D060 | Compiler's retired set. Older migrations/generated artifacts can contain earlier lists or definitions; D052 is birthday retirement |
| Other D keys | CPI series/category overrides, revised amounts, numerical/qualitative fact bindings, household applicability, authored content and tests. Exact per-card and occurrence inventory below |

`engine` is not identical to schedule_type: a bill/ordinary classification and scheduled/non-scheduled timing are different dimensions. `requires_employment` cannot be inferred from current persona assignment or timing. `enabled` has no general scenario enabled column equivalent. However, broad prose `eligibility`/`timing` and compiler engine classifications overlap imperfectly with these fields. They are not interchangeable or sufficient representations of all authored conditions.

Group selection independently assembles its question list from scenario rows/choices; it does not consistently apply the individual metadata filters. Group employment/bills remain private controllers. Thus removing metadata would not turn group behavior into the individual selector or remove its 30-question requirement.

## 4. Catalog content versus CMS records

| Authored/catalog value | Relational counterpart | CMS coverage / omission |
| --- | --- | --- |
| Title, description, category | scenarios | Editable |
| Per-household scenario intent | scenarios.persona_intent | Editable assignment; ALL/CAR/EMPLOYED original expression not retained as that expression |
| Choice narrative, response, effect, upfront and CAC flag | choices | Editable; logical source choice key not an ordinary column |
| Fact text/source/period/copy kind/verified | scenario_fact_copy | Editable subset; semantic key/evidence are not freely editable in current fact workflow |
| Engine/enabled/employment gating/logical key | scenario_library_metadata | Created/copied internally; no full editor |
| Independent bill amount/day/fee | persona_expenses | Editable; source/bill recap associations lack full editor |
| Bill context relationship | scenario_bill_links | Copied/generated; not a complete CMS maintenance surface |
| CPI baselines, series, rent profiles, tax source profile, source choice key | Catalog JSON/code; proposed bindings | No CMS association-management workflow |
| Clothing | scenario_edition_prices.clothing_cost | Copied, not editable through current CMS |
| Mandatory/prose eligibility/timing/baseline review | No full database equivalent | Does not become configurable gameplay merely by retaining text |

Main automatic publication copies jobs/personas but regenerates scenarios/choices/facts/expenses. It does not carry arbitrary CMS additions, authored bill lists, next_scenario_id links, choice order, statistic/support relationships or custom fact evidence forward. It sets regenerated choice destinations NULL. The gated proposal copies twelve tables, but remains a proposal with known defects.

CMS-created scenarios **can** participate in ordinary scheduled/pool gameplay, but they are not equivalent to every catalog card: they default ordinary, need assignment and valid choices, cannot configure all metadata/source slots, and do not automatically acquire employment/bill engine behavior. Catalog-generated scenarios are often recognizable by logical keys and deterministic ID ancestry; CMS scenarios get random IDs and D061-or-higher keys. These are implementation conventions, not a universal provenance flag. Copies remap IDs, so origin cannot safely be inferred from UUID shape alone.

Concrete distinctions:

- Deleting the source JSON does not delete a published D006 expense. Dropping metadata would nevertheless break its cap-priority query.
- A CMS-created scheduled scenario can work with the existing helper; an unassigned D061 does not become global.
- A CMS expense does not acquire a CPI baseline merely because its name resembles an existing bill.
- Employment D002 narrative/facts can be replaced as content without changing the protected clothing/interview sequence. Removing D002 lookup without preserving its recap contract loses that contextual fact path, not the underlying employment action.

## 5. Removal dependency map and impact classification

```mermaid
flowchart LR
 J[Authored library JSON] --> B[Catalog builder]
 B --> C[Compiled catalog JSON]
 C --> W[Scheduled / manual worker]
 W --> P[Catalog-regenerating publisher]
 J --> T[Tests / inventory]
 C --> R[Repair generator]
 B --> S[Direct publication SQL]
 P --> M[Metadata rows]
 S --> M
 CMS[CMS create / copy / delete] --> M
 M --> I[Individual eligibility]
 M --> F[Employment recap lookup]
 M --> Q[Rent prioritization]
 M --> G[Content guards and preflight]
```

| Dependency | Classification | What must be understood/preserved |
| --- | --- | --- |
| Assigned ordinary eligibility, disabled/employment gating, no repeats | **Must preserve** | Existing gameplay restrictions, regardless of authoring origin |
| Hardcoded protected employment sequence | **Must preserve** | Independent of library JSON; no replacement engine implied |
| Independent bills, amounts/schedules/obligations and six-occurrence selection | **Must preserve** | Do not confuse scenario deletion/disable with cancellation of a bill |
| D006 prioritization and D001–D004 authorized recap lookup | **Must preserve** | Existing behavior currently encoded in logical keys |
| Published-content guards and historical references | **Must preserve** | Metadata currently participates in immutability |
| Scenario/choice/fact authored graph in JSON | **Can migrate** | Largely relational equivalents exist, but provenance/source keys and prose constraints are not complete equivalents |
| Supported source mappings/baselines/profiles | **Can migrate** | Needed for formulas; not recoverable from arbitrary final amounts |
| Metadata classification/gating/source identities | **Can migrate** | Functionality still necessary; no removal of restrictions is justified by retiring catalog authority |
| CMS hardcoded table-copy/delete inventory | **Can migrate** | Explicit dependency; table removal without reconciliation breaks RPCs |
| JSON-driven regeneration as authoritative content replacement | **Can eliminate** | Redundant with the intended CMS authority, but only after its required behavior/data dependencies cease to rely on it; not safe to delete today |
| Historical generated content fixtures and compiler-specific tests | **Can eliminate** where obsolete | Preserve useful behavior coverage and historical SQL evidence; not every old definition is active runtime code |
| Old edition-wide metadata routing switch | **Can eliminate / already superseded** | Current correction removed it; historical migration/fixture occurrences remain intentionally |
| Inventory/provenance documentation | **Requires investigation** | Not gameplay-critical, but team/source-review requirements may depend on it |
| Arbitrary prose eligibility and unresolved draft expressions | **Requires investigation** | Cannot assume they are implemented rules or reconstruct them from amounts |
| Deployed catalog/bundle version and actual historical content | **Requires investigation** | Repository inspection cannot establish current database/Edge deployment state |

### Outstanding questions, not new requirements

- Which prose eligibility/timing/outcome statements are approved executable requirements versus authoring notes?
- Which source associations have been explicitly approved independently of the developer catalog's card/profile identities?
- Which historical metadata/recap identifiers must remain resolvable for active sessions and archived outcomes?
- Which direct content scripts remain operationally supported rather than historical artifacts?
- Which generated catalog is actually bundled in the deployed worker? No hosted evidence was requested or collected.
- Does the team require preservation of draft provenance/review fields that have no database equivalent? Their absence is documented here, not converted into a new CMS requirement.

## Evidence indexes

The following indexes were produced by reading repository text/JSON only. No build script, SQL, fixture or publisher was executed. Paths and line numbers distinguish the exact consumers; generated literal payloads are indexed rather than repeated wholesale.

### Literal JSON dependencies

| Path | Lines | Referenced artifact |
| --- | --- | --- |
| `docs/cms-migration-merge-audit.md` | 363 | `game-data-catalog.json` |
| `docs/scenario-data-sourcing.md` | 15 | `scenario-library-draft.json` |
| `docs/scenario-price-and-fact-inventory.md` | 6737 | `scenario-library-draft.json` |
| `integrations/game_data/census-facts.test.mjs` | 18 | `scenario-library-draft.json` |
| `integrations/game_data/game-data.test.mjs` | 19 | `scenario-library-draft.json` |
| `supabase/functions/refresh-game-data/index.ts` | 1 | `game-data-catalog.json` |
| `tools/build-authored-copy-edition.mjs` | 5 | `game-data-catalog.json` |
| `tools/build-library-edition.mjs` | 7 | `scenario-library-draft.json` |
| `tools/build-library-edition.mjs` | 131 | `game-data-catalog.json` |
| `tools/build-scenario-inventory.mjs` | 9, 226 | `scenario-library-draft.json` |
| `tools/build-scenario-inventory.mjs` | 36 | `game-data-catalog.json` |
| `tools/scenario-library.mjs` | 166 | `scenario-library-draft.json` |

### Metadata table references: complete tracked-path index

The function-level responsibilities above apply to current definitions. Older migrations, generated SQL and test fixtures are listed separately by path, not treated as additional runtime engines.

| Path | Lines containing table name |
| --- | --- |
| `docs/sql/automatic_publisher_cms_compatibility.sql` | 270, 272, 282, 288, 320, 346 |
| `docs/sql/cms_hosted_reference_20261125.json` | 2377, 2386, 2395, 2404, 2413, 2422, 3187, 3189, 3264, 3266, 3271, 3273, 3278, 3280, 3285, 3287, 3292, 3294, 4123, 4124, 4126, 4129, 4130, 4132, 4464, 4467, 4713, 4717, 6757 |
| `docs/sql/fix_individual_cms_publication_routing.sql` | 19, 136, 148, 199, 202, 206, 207, 228 |
| `docs/sql/hosted_publisher_reference_20261125.json` | 8 |
| `docs/sql/install_cms_on_existing_database.sql` | 310, 311, 312, 313, 314, 315, 420, 431, 432, 433, 434, 435, 558, 559, 615, 644, 1061, 1334, 1404, 1482, 1484, 1543, 1571, 1589, 1616, 2079, 2084, 2093, 2144, 2147, 2151, 2152, 2173, 2266, 2388, 2661, 2663, 2673, 2679, 2710, 2736, 2957 |
| `supabase/content/scenario-library-development.sql` | 36, 68, 83 |
| `supabase/content/scenario-library-facts-fixes.sql` | 53, 91 |
| `supabase/migrations/20261109181822_library_routing.sql` | 5, 14, 15, 16, 17, 18, 19, 38, 41 |
| `supabase/migrations/20261109181824_event_recap_facts.sql` | 21 |
| `supabase/migrations/20261109183456_guard_library_content.sql` | 12, 24 |
| `supabase/migrations/20261117003427_scenario_source_refresh.sql` | 103, 141 |
| `supabase/migrations/20261117004053_fix_source_edition_validation.sql` | 48, 86 |
| `supabase/migrations/20261117020650_cms_scenario_workspace.sql` | 67, 88, 154, 156 |
| `supabase/migrations/20261117155926_cms_draft_deletion.sql` | 16, 44 |
| `supabase/migrations/20261117163821_cms_scenario_deletion.sql` | 5, 32 |
| `supabase/migrations/20261118000000_six_bill_run_cap.sql` | 12 |
| `supabase/migrations/20261118130044_cms_publication_contract.sql` | 6 |
| `supabase/migrations/20261118130349_cms_publication_preflight.sql` | 89, 96, 111, 133, 145, 204, 211, 212, 221, 259, 320 |
| `supabase/migrations/20261118131554_cms_atomic_publication.sql` | 74 |
| `supabase/migrations/20261118185602_cms_minimum_publication.sql` | 64, 76, 133, 136, 140, 141, 162, 248 |
| `supabase/migrations/20261125211451_individual_publication_routing.sql` | 19, 136, 148, 199, 202, 206, 207, 228 |
| `supabase/tests/census-fact-recaps.sql` | 12, 19 |
| `supabase/tests/cms-deletion.sql` | 17, 34 |
| `supabase/tests/cms-publication-minimum.sql` | 20 |
| `supabase/tests/cms-publication-preflight.sql` | 19, 23, 27, 31 |
| `supabase/tests/cms-scenario-deletion.sql` | 37 |
| `supabase/tests/cms-workspace.sql` | 16, 29, 47 |
| `supabase/tests/fixtures/cms-publication-source.sql` | 17 |
| `supabase/tests/fixtures/staff-authorization-baseline.json` | 38, 42 |
| `supabase/tests/individual-cms-routing.sql` | 30, 33, 113, 116, 119, 121 |
| `supabase/tests/individual-staff-authorization.test.mjs` | 84 |
| `supabase/tests/scenario-library-smoke.sql` | 71 |
| `supabase/tests/scenario-source-refresh.sql` | 72, 97 |
| `supabase/tests/six-bill-cap.sql` | 13 |
| `tools/build-library-edition.mjs` | 81, 119 |
| `tools/build_cms_installation.py` | 198, 452, 502 |
| `tools/cms_publication_test_support.py` | 25, 47 |

### All hardcoded D001–D060 code occurrences

Exact references in executable source, SQL and tests follow. Raw JSON card records are summarized in the next table; prose documentation mentions are not treated as executable behavior. Repeated generated payloads and captured function fixtures are identified by path/line. Ranges such as `D00[1-4]` and compiler numeric loops are separately explained above. A historical occurrence is not proof its function remains the final definition.

| Path | Identifier → source lines |
| --- | --- |
| `docs/sql/automatic_publisher_cms_compatibility.sql` | D005: 276,277; D006: 133; D019: 26,105,270,273,283,289,346 |
| `docs/sql/fix_individual_cms_publication_routing.sql` | D005: 24,200,202,203,206,207 |
| `docs/sql/install_cms_on_existing_database.sql` | D001: 1332,1335,1336; D002: 1332,1335,1336; D003: 1332,1335; D004: 1335; D005: 1066,2145,2147,2148,2151,2152,2667,2668; D006: 2529; D019: 865,876,2084,2085,2415,2501,2661,2664,2674,2680,2736 |
| `frontend/src/pages/individual/EmploymentPanel.tsx` | D001: 274; D002: 273; D003: 269; D004: 272 |
| `integrations/game_data/catalog.mjs` | D002: 19; D004: 20; D005: 21,123,130,145; D006: 83; D007: 84; D008: 22,85; D009: 23,86; D010: 24,87; D011: 25,88; D012: 26,89; D013: 27,90; D014: 28,91; D015: 29,92; D018: 30,93; D020: 31,94; D021: 32,134; D022: 33; D024: 34; D025: 35,72,73; D026: 36; D027: 37; D028: 38; D029: 39; D030: 40; D031: 41; D032: 42; D033: 43; D034: 44,74; D035: 45; D036: 46; D037: 47,75; D038: 48,77,78; D039: 49; D040: 50; D041: 51; D042: 52; D043: 53; D044: 54,76,134; D045: 55; D046: 56; D047: 57; D048: 58; D049: 59; D050: 60; D051: 61; D052: 62; D053: 63; D054: 64; D055: 65; D056: 66; D057: 79,80; D058: 67; D059: 68; D060: 69 |
| `integrations/game_data/census-facts.test.mjs` | D001: 81; D003: 82; D004: 83; D006: 84; D020: 85,90; D028: 86,92,177; D032: 87,181; D044: 88; D055: 89 |
| `integrations/game_data/game-data.test.mjs` | D003: 322,449,465; D005: 150; D007: 318,487,512,536,581,584; D009: 116,420; D014: 118,290,332; D016: 102; D017: 103; D018: 117; D021: 290,352,353; D023: 104; D024: 347,348; D027: 124,125; D030: 121; D031: 105; D033: 125,132,134,145,304,310,488,490,516,520,524; D037: 106; D038: 107; D039: 78,91,92,138,146; D040: 125,142,147; D041: 108; D043: 125; D044: 290,337,338; D046: 125; D051: 125; D052: 109; D057: 110; D060: 111 |
| `supabase/content/birthday-removal-and-coworker-lunch.sql` | D046: 5,10; D052: 9,19,20,22 |
| `supabase/content/restore-authored-facts.sql` | D001: 7; D002: 7; D003: 7; D004: 7; D005: 7; D006: 7; D007: 7; D008: 7; D009: 7; D010: 7; D011: 7; D012: 7; D013: 7; D014: 7; D015: 7; D018: 7; D019: 7; D020: 7; D021: 7; D022: 7; D024: 7; D025: 7; D026: 7; D027: 7; D028: 7; D029: 7; D030: 7; D032: 7; D033: 7; D034: 7; D035: 7; D036: 7; D039: 7; D040: 7; D042: 7; D043: 7; D044: 7; D045: 7; D046: 7; D047: 7; D048: 7; D049: 7; D050: 7; D051: 7; D053: 7; D054: 7; D055: 7; D056: 7; D058: 7; D059: 7 |
| `supabase/content/scenario-library-development.sql` | D001: 8; D002: 8; D003: 8; D004: 8; D005: 8,34,35,84; D006: 8,49,52,54; D007: 8,49,53,54; D008: 8,49,53,54; D009: 8,50,53,54; D010: 8,50,53,54; D011: 8; D012: 8; D013: 8,50,53,54; D014: 8,50,53,54; D015: 8; D016: 8; D017: 8; D018: 8,50,53,54; D019: 8; D020: 8; D021: 8; D022: 8; D023: 8; D024: 8; D025: 8,37; D026: 8; D027: 8; D028: 8; D029: 8; D030: 8; D031: 8; D032: 8; D033: 8; D034: 8; D035: 8; D036: 8; D037: 8; D038: 8; D039: 8; D040: 8; D041: 8; D042: 8; D043: 8; D044: 8; D045: 8; D046: 8; D047: 8; D048: 8; D049: 8; D050: 8; D051: 8; D052: 8; D053: 8; D054: 8; D055: 8; D056: 8; D057: 8; D058: 8; D059: 8; D060: 8 |
| `supabase/content/scenario-library-facts-fixes.sql` | D001: 8,9; D002: 8,9; D003: 8,9; D004: 8,9; D005: 8,9,51,52,59,63,92; D006: 8,9,76; D007: 8,9; D008: 8,9; D009: 8,9; D010: 8,9; D011: 8,9; D012: 8,9; D013: 8,9; D014: 8,9; D015: 8,9; D016: 16; D017: 16; D018: 8,9; D019: 8,9; D020: 8,9; D021: 8,9; D022: 8,9; D023: 16; D024: 8,9; D025: 8,9,54; D026: 8,9; D027: 8,9; D028: 8,9; D029: 8,9; D030: 8,9; D031: 16; D032: 8,9; D033: 8,9; D034: 8,9; D035: 8,9; D036: 8,9; D037: 16; D038: 16; D039: 8,9; D040: 8,9; D041: 16; D042: 8,9; D043: 8,9; D044: 8,9; D045: 8,9; D046: 8,9; D047: 8,9; D048: 8,9; D049: 8,9; D050: 8,9; D051: 8,9; D052: 16; D053: 8,9; D054: 8,9; D055: 8,9; D056: 8,9; D057: 16; D058: 8,9; D059: 8,9; D060: 16 |
| `supabase/functions/_shared/census-facts.mjs` | D001: 11; D003: 12; D004: 13; D006: 14; D020: 15; D028: 20; D032: 21; D044: 22; D055: 23 |
| `supabase/functions/_shared/game-data.mjs` | D005: 538; D007: 572 |
| `supabase/migrations/20261109181822_library_routing.sql` | D005: 47 |
| `supabase/migrations/20261109181824_event_recap_facts.sql` | D001: 24; D002: 25; D003: 26; D004: 27 |
| `supabase/migrations/20261117003427_scenario_source_refresh.sql` | D005: 101,102,109,113,142; D006: 126; D016: 71,80; D017: 71,80; D023: 71,80; D025: 104; D031: 71,80; D037: 71,80; D038: 71,80; D041: 71,80; D057: 71,80; D060: 71,80 |
| `supabase/migrations/20261117004053_fix_source_edition_validation.sql` | D005: 46,47,54,58,87; D006: 71; D016: 16,25; D017: 16,25; D023: 16,25; D025: 49; D031: 16,25; D037: 16,25; D038: 16,25; D041: 16,25; D057: 16,25; D060: 16,25 |
| `supabase/migrations/20261118000000_six_bill_run_cap.sql` | D006: 8 |
| `supabase/migrations/20261118030000_bill_descriptions_and_birthday_retirement.sql` | D041: 24,25; D052: 24,25; D057: 24,25; D060: 25 |
| `supabase/migrations/20261118130349_cms_publication_preflight.sql` | D001: 109,112,113,320,321; D002: 109,112,113; D003: 109,112; D004: 112; D005: 40,94,205,208,211,212,221 |
| `supabase/migrations/20261118185602_cms_minimum_publication.sql` | D005: 134,136,137,140,141 |
| `supabase/migrations/20261125211451_individual_publication_routing.sql` | D005: 24,200,202,203,206,207 |
| `supabase/tests/census-fact-recaps.sql` | D001: 13,20,41; D003: 13,20,41; D004: 13,20,40; D006: 13,20; D020: 13,20; D028: 13,20; D032: 13,20; D044: 13,20; D055: 13,20 |
| `supabase/tests/cms-publication-preflight.sql` | D005: 31 |
| `supabase/tests/fixtures/cms-publication-source.sql` | D005: 17 |
| `supabase/tests/individual-cms-routing.sql` | D005: 39 |
| `supabase/tests/individual-staff-authorization-local.sql` | D001: 91 |
| `supabase/tests/individual-staff-authorization.test.mjs` | D001: 273 |
| `supabase/tests/scenario-library-smoke.sql` | D005: 71 |
| `supabase/tests/scenario-source-refresh.sql` | D005: 72 |
| `supabase/tests/six-bill-cap.sql` | D006: 13 |
| `tools/build-library-edition.mjs` | D005: 79,80,87,91,120; D006: 104; D016: 44; D017: 44; D023: 44; D025: 82; D031: 44; D037: 44; D038: 44; D041: 44; D052: 44; D057: 44; D060: 44 |
| `tools/build-scenario-inventory.mjs` | D001: 102; D002: 97; D003: 102; D004: 97; D005: 107; D006: 81,332; D014: 293 |
| `tools/build_cms_installation.py` | D019: 198,199,324,335 |
| `tools/scenario-library.mjs` | D005: 121; D016: 8; D017: 9; D023: 10; D031: 11; D037: 12; D038: 13; D041: 14; D052: 15; D057: 16; D060: 17 |
| `tools/scenario-library.test.mjs` | D001: 70; D005: 25,35,38; D006: 44; D009: 66; D010: 74; D016: 51; D017: 52; D023: 53; D031: 54; D037: 55; D038: 56; D041: 57; D052: 58; D057: 59; D059: 80,81; D060: 60 |
| `tools/test_cms_installation_artifact.py` | D019: 156 |
| `tools/test_publisher_compatibility.py` | D019: 132 |
| `tools/test_staff_individual_local_api.py` | D001: 297 |

### Card-by-card identities, classification and financial dependencies

This table is derived from the checked-in JSON files, not a freshly rebuilt catalog. CPI/bill source definitions are in `integrations/game_data/catalog.mjs:priceSeries`, `bills`, `revisedCents` and `buildCatalog`. A missing row for a retired key does not erase its historical references above.

| Key / title | Authored engine and intent | Compiled financial/source keys | Fact semantic identities |
| --- | --- | --- | --- |
| D001 Looking for work | employment / ALL | No card-specific catalog binding | acs:B23025:unemployment, 7cb64039-5726-43da-8f15-fbf8b63e8f83 |
| D002 An interview today | employment / ALL | No card-specific catalog binding | cpi:SAA, 859b8cec-1e1c-4887-9f55-fd55f1bb349c |
| D003 Back to the job search | employment / ALL | No card-specific catalog binding | acs:B23025:not_in_labor_force, db12c137-fad7-4277-b4ca-6a203b344e38 |
| D004 Another interview | employment / ALL | No card-specific catalog binding | acs:B08303:long_commute, 2675ebbd-e014-4506-a0fd-1130a9ffe692 |
| D005 Time to file taxes | ordinary / ALL | No card-specific catalog binding | irs:average_eitc, cac:vita:2025:returns_and_refunds |
| D006 Rent is due | bill / ALL | D006:bill, D006:fee | acs:B25070:rent_burden, 5fa2bac7-6016-4db8-b705-fc593f6b75ec |
| D007 Keeping the lights on | bill / ALL | D007:bill, D007:fee | eia:GA:residential_monthly_bill, 5fa2bac7-6016-4db8-b705-fc593f6b75ec |
| D008 The water bill | bill / ALL | D008:bill, D008:fee | cpi:SEHG01, b697ae84-1fd2-4bae-83da-7a10c983ac24 |
| D009 Staying connected | bill / ALL | D009:bill, D009:fee | cpi:SEED03, 5fa2bac7-6016-4db8-b705-fc593f6b75ec |
| D010 The internet bill | bill / ALL | D010:bill, D010:fee | digital:adult_daily_internet_use, b697ae84-1fd2-4bae-83da-7a10c983ac24 |
| D011 Car insurance is due | bill / CAR | D011:bill, D011:fee | insurance:non_driving_rating_factors, d32689c8-067a-4f59-aa48-2424384b7116 |
| D012 A clinic bill arrives | bill / ALL | D012:bill, D012:fee | health:income_related_forgone_care |
| D013 The childcare bill | bill / JORDAN | D013:bill, D013:fee | care:childcare_cost_relative_to_housing, e8473e58-6338-4855-93be-7608f27696ab |
| D014 Maya's school meal balance | bill / JORDAN | D014:bill, D014:fee | school:nslp:nutrition_and_learning, 9496c5fe-de45-4ce7-96a9-4d6ba7f2ac01 |
| D015 The repair bill | bill / CAR | D015:bill, D015:fee | cpi:SETD03 |
| D018 The gas bill | bill / ALL | D018:bill, D018:fee | energy:unhealthy_home_temperature, 5fa2bac7-6016-4db8-b705-fc593f6b75ec |
| D019 Rent or a cash cushion? | bill / ALL | No card-specific catalog binding | housing:atlanta:unequal_rent_growth, b697ae84-1fd2-4bae-83da-7a10c983ac24 |
| D020 A medical bill remains | bill / ALL | D020:bill, D020:fee | acs:B27001:uninsured, b697ae84-1fd2-4bae-83da-7a10c983ac24 |
| D021 The car will not start | ordinary / CAR | D021-REPAIR, D021-TRANSIT | transit:access_to_employment |
| D022 An unexpected dental expense | ordinary / ALL | D022-TREAT, D022-ASSESS | health:dental_most_skipped_care |
| D024 A family emergency | ordinary / ALL | D024-TRAVEL | care:unpaid_adult_relative_support |
| D025 Childcare falls through | ordinary / JORDAN | D025-AGENCY, D025-SHORT | care:disruption_work_absence |
| D026 Time for new tires | ordinary / CAR | D026-NEW, D026-LOWER | cpi:SETC01 |
| D027 Broken work shoes | ordinary / ALL | D027-STANDARD, D027-REPAIR | clothing:quality_and_replacement_cost, 859b8cec-1e1c-4887-9f55-fd55f1bb349c |
| D028 A plumbing problem | ordinary / ALL | D028-FIX, D028-TEMP | acs:B25048:lacking_plumbing |
| D029 An unexpected appointment for Maya | ordinary / JORDAN | D029-FULL, D029-INITIAL | cpi:SEMC04 |
| D030 A broken laptop | ordinary / ALL | D030-REPLACE, D030-REPAIR | digital:full_computer_access |
| D032 A larger share to cover | ordinary / SOFIA | D032-FULL, D032-SMALL | acs:B25010:renter_household_size |
| D033 A damaged small kitchen appliance | ordinary / ALL | D033-REPLACE, D033-CHEAPER | appliances:replacement_and_energy, 859b8cec-1e1c-4887-9f55-fd55f1bb349c |
| D034 A broken dresser | ordinary / ALL | D034-FULL, D034-BASIC | cpi:SEHJ01, 859b8cec-1e1c-4887-9f55-fd55f1bb349c |
| D035 Groceries lost | ordinary / ALL | D035-FULL, D035-SMALL | cpi:SAF11, efaf231b-3db3-4c4d-b276-758006af8aab |
| D036 A full grocery basket? | ordinary / ALL | D036-FULL, D036-SMALL | food:reduced_diet_variety, 94210a01-4766-46ad-beba-d7400c9fd31e |
| D039 School Activities | ordinary / JORDAN | D039-PAY | school:activity_participation_barriers |
| D040 Worn-out coat | ordinary / ALL | D040-BUY, D040-REPAIR | clothing:winter_cold_protection, 859b8cec-1e1c-4887-9f55-fd55f1bb349c |
| D042 School supplies for Maya | ordinary / JORDAN | D042-FULL, D042-BASIC | cpi:SEEA, c6a72bf1-47ac-4d53-9adc-8ad68dd120c4 |
| D043 A family birthday | ordinary / ALL | D043-GIFT, D043-SMALL | cpi:SS33032 |
| D044 Getting to an appointment | ordinary / ALL | D044-DIRECT, D044-TRANSIT | acs:B08201:no_vehicle_households |
| D045 A coat for Maya | ordinary / JORDAN | D045-NEW, D045-USED | clothing:child_clothing_insecurity, e8473e58-6338-4855-93be-7608f27696ab |
| D046 Packing lunch or buying it? | ordinary / EMPLOYED | D046-PACK, D046-BUY | social:shared_meals_connection, 0a3f963a-b2c5-47d6-8b9d-e0d396da6a66 |
| D047 A broken bag | ordinary / ALL | D047-REPLACE, D047-REPAIR | cpi:SEGE |
| D048 Meals for Maya | ordinary / JORDAN | D048-MEALS, D048-COOK | food:child_hunger_school_breaks, 9496c5fe-de45-4ce7-96a9-4d6ba7f2ac01 |
| D049 A fee to access your money | ordinary / ALL | D049-FEE | banking:reported_access_barriers, d32689c8-067a-4f59-aa48-2424384b7116 |
| D050 Running low on essentials | ordinary / ALL | D050-LARGE, D050-SMALL | cpi:SEGB |
| D051 A chance to learn | ordinary / ALL | D051-ATTEND | education:training_time_and_cost_barriers, 7cb64039-5726-43da-8f15-fbf8b63e8f83 |
| D053 A holiday meal | ordinary / ALL | D053-FULL, D053-SMALL | cpi:SEFF02, 1eec83c9-41ca-4aef-be22-1e36289d9d95 |
| D054 Clothes need replacing | ordinary / ALL | D054-NEW, D054-USED | cpi:SA311, 859b8cec-1e1c-4887-9f55-fd55f1bb349c |
| D055 Someone asks for help | ordinary / ALL | D055-FULL, D055-SMALL | acs:B17010:family_poverty, d32689c8-067a-4f59-aa48-2424384b7116 |
| D056 A holiday gift for Maya | ordinary / JORDAN | D056-PLANNED, D056-MODEST | cpi:SERE01, 18b975be-96cb-49ec-901b-ccd04c6c6a5c |
| D058 Laundry supplies are running low | ordinary / SOFIA | D058-LARGE, D058-SMALL | cpi:SEHN01 |
| D059 Time with a friend | ordinary / ALL | D059-OUT | social:less_daily_socializing, d32689c8-067a-4f59-aa48-2424384b7116 |

## Removal conclusion

Retiring JSON/catalog **authority** is different from deleting metadata or dropping source formulas. The existing CMS/database already represent most authored content, but current updater imports, catalog reconstruction, source identifiers, recaps, rent priority, guards and CMS RPCs still depend on library infrastructure. Existing financial/progression protections must be preserved; developer-maintained narrative regeneration is the authority dependency that conflicts with the stated direction. This investigation identifies those boundaries without proposing a replacement schema or implementation plan.
