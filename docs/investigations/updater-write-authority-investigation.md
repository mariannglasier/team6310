# Automatic updater write authority and CMS preservation

> **Archived point-in-time investigation — November 25, 2026.** Its field-level trace records the automatic publisher before the November 26 shared-copy/numerical-maintenance implementation. The old publisher's catalog-reconstruction writes and failure modes below are historical, not the current repository write path. For current behavior, see [the API write-authority reference](../api.md#numerical-projection-and-copy-boundary), [CMS publication design](../cms-publication-design.md), and [numerical refresh operations](../supabase-game-data-setup.md). This record is not evidence of hosted deployment.

Investigation only, November 25, 2026. Read alongside [main content/source investigation](main-content-and-source-systems-investigation.md) and [library removal investigation](../architecture/scenario-library-removal-investigation.md), both read before this trace and preserved unchanged. Evidence is repository source, not deployed behavior. No database connections, SQL, generators, publishers or behavioral fixtures were executed. The only repository addition is this document.

## 1. Complete execution path

### Configuration, authorization and dispatch

`supabase/functions/refresh-game-data/index.ts:1–7` statically imports the checked-in `game-data-catalog.json`, `refreshCatalog` and the Census adapter/functions. This is the authority input, not a REST read of CMS scenario text. The file is produced explicitly by `tools/build-library-edition.mjs:125–135` from `buildCatalog` or a supplied GAME_DATA_SNAPSHOT; the worker does not rebuild it at startup.

At `index.ts:12–49`, authorization compares x-refresh-token against an environment secret and/or calls `verify_game_data_refresh_token(text)` through a service-role request. This verifier reads secrets; it does not publish. Server URL/key and provider credentials are read from environment, never from staff scenario content. Values of credentials are intentionally omitted here.

`Deno.serve`, lines 52–88, accepts POST, performs authorization, constructs `admin(resource,method,body)` using the service-role REST API, derives UTC YYYY-MM period, and defaults dryRun to true. Branches:

1. **census-status**, lines 82–85: returns whether a key is configured; no refresh writes.
2. **census-facts**, lines 89–155: fetch Census → read latest published version and its price snapshot → clone previous catalog → replace nine fact template/semantic/evidence definitions from the imported catalog → apply Census → require nine complete facts → return on dry run, otherwise call publisher. It does not claim the monthly operational row or patch that row on completion.
3. **normal refresh**, lines 157–249: read this month's refresh record; short-circuit an already published matching policy; claim through `claim_game_data_refresh_for_policy`; load latest version, prior source snapshot, job coordinates/wages and ZIP caches. Reuse a ready same-policy result, or execute `refreshCatalog`. Persist result/status even for normal dry run. Live calls publisher, then patches published status/version.
4. **error**, lines 250–259: if claimed, best-effort PATCH status blocked. This is separate from the publisher transaction.

Monthly cron is defined in `supabase/migrations/20261117011151_schedule_game_data_refresh.sql:26` onward, invoking the worker with dryRun:false. Manual requests use the same HTTP endpoint. Neither scheduling declarations nor the source bundle prove what is currently deployed.

```mermaid
flowchart TD
 C[Static catalog import] --> W[Authorized Edge worker]
 W --> B{Operation}
 B -->|status| S[Return configuration status]
 B -->|Census| F[Fetch / merge nine facts]
 B -->|normal| R[Read or claim monthly run]
 R --> P[Read prior snapshot / jobs / ZIP cache]
 P --> A[refreshCatalog and adapters]
 A --> O[Persist operational result and cache]
 F --> D{Dry run?}
 O --> D
 D -->|yes| X[Return readiness; normal-path writes already possible]
 D -->|no| U[publish_scenario_source_edition]
 U --> V[New published content graph]
 U --> Q[Separate HTTP PATCH: published status/version]
```

### Provider responses to payload

`supabase/functions/_shared/game-data.mjs:298–304` starts `refreshCatalog` with `structuredClone(input)`. Therefore catalog narrative survives by default without ever being read from CMS rows.

The functions `monthlyCpi`, `cpiPrice`, `cpiFact`, `electricityBill`, `rentcastMarket`, `weightedRents`, `refreshWages` validate/transform observations. Actual requests and parameters are at `game-data.mjs:190–215,337–431`:

- BLS CPI: predefined CUUR0000 series, baseline/latest price ratios and year-over-year fact values.
- OEWS: area/SOC-derived hourly/annual series, hourly fallback annual/2080, validated annual wage.
- EIA: GA residential revenue/customers → dollars per customer; not Explorer cents/kWh.
- RentCast: six fixed ZIP markets → listing-weighted bedroom rent → named household share.
- Census: `census-facts.mjs:fetchCensusFacts` → nine fixed ACS cells/formulas; `applyCensusFacts` at lines 163–229 renders templates and source/observation metadata.

`game-data.mjs:449–525` resolves each JSON binding into positive indexed amounts and freshness/carry-forward information. Lines 526–549 assign clothing, tax fee, household refunds, bill amounts/fees and negative choice costs. Lines 550–590 render general CPI/EIA facts. Lines 593–610 apply Census, attach checkedAt and return `{catalog,errors,warnings,sources,observations,checkedAt,ready}`.

External observations do not independently select destination SQL rows. Adapters resolve **catalog keys**; SQL resolves household names, category names, logical card/choice keys and generated IDs. CPI fallback/previousPrice uses previous provider catalogs, not arbitrary current CMS field values. Census carry-forward requires matching semantic identity. OEWS does read current job rows. Unavailable required usable inputs block readiness; prior usable values can permit publication with warnings.

The normal payload is `{p_catalog: result.catalog}` (`index.ts:240–244`); Census sends `{p_catalog: candidate}` (145–149). Neither current caller attaches the compatibility proposal's `_source_request.operation` metadata.

## 2. Exhaustive reachable database write inventory

The inventory separates the **current normal/Census caller chain**, still-callable legacy helpers, and the gated proposal. Installation-time DDL, arbitrary privileged SQL, unrelated gameplay actions and Explorer's separate worker are not falsely attributed to this worker.

### 2.1 Worker and claim/cache RPCs

| Caller / source | Table and all written columns | Operation and value origin | Purpose / CMS effect |
| --- | --- | --- | --- |
| `index.ts:166–169` → `claim_game_data_refresh_for_policy(text,text)`; `20261117061147_monthly_carry_forward.sql:3–14` | game_data_refresh_runs: period,status,claimed_at | INSERT period/running, default time; on conflict UPDATE running/now subject to timeout/policy guard | Operational claim, no content replacement |
| `index.ts:212–216` → `claim_rentcast_zip_request(text,text)`; `20261117052333_rentcast_zip_cache.sql:14–25` | rentcast_monthly_zip_cache: period,zip_code,attempted_at; cache initially default NULL | INSERT ON CONFLICT DO NOTHING; period/ZIP from worker/config, time default | Paid-provider request control; not content |
| `index.ts:217–222` admin PATCH | rentcast_monthly_zip_cache.cache | UPDATE normalized provider market JSON for period/ZIP | Refresh cache; no authored narrative |
| `index.ts:224–227` admin PATCH | game_data_refresh_runs.status,result | UPDATE ready/blocked and full result (catalog, observation/diagnostic data) | Persists retrieval/calculation outcome; occurs before dry-run exit |
| `index.ts:245–248` admin PATCH | game_data_refresh_runs.status,published_version | UPDATE published and RPC result UUID | Tracks publication; separate transaction from content writes |
| `index.ts:250–252` admin PATCH | game_data_refresh_runs.status | UPDATE blocked on caught failure after claim | Does not undo a publisher commit if the later PATCH failed |

There is no direct worker REST INSERT/UPDATE/DELETE of scenarios, choices or expenses. Its service-role client has broad credentials, but the table lists above describe actual calls, not all theoretically possible privileges.

Legacy callable helpers: `claim_game_data_refresh(text)` inserts/updates period/status/claimed_at (`20261117003427_scenario_source_refresh.sql:43–54`); `claim_rentcast_monthly_request(text)` updates game_data_refresh_runs.rentcast_attempted_at (`20261117045816_rentcast_monthly_limit.sql:3–13`). **The present worker calls the policy claim and per-ZIP claim instead.** game_data_refresh_runs.rentcast_cache is a legacy schema field, not written by this current worker. These helpers remain service-role operations; their existence is not evidence that cron invokes them.

### 2.2 Effective main publisher writes: field-level provenance

Core body: `supabase/migrations/20261117004053_fix_source_edition_validation.sql:3–94`, with subsequent patches listed in section 3. All content writes below target a **new** version. No historical content UPDATE/DELETE occurs in this RPC.

Legend: **P** provider; **D** developer catalog; **R** existing relational row; **C** calculated/engine bookkeeping. “Overwrite” means replacing the value/structure in the new default, not editing the old edition in place.

| Table | All inserted/updated fields | Provenance and exact treatment | CMS preservation / refresh necessity |
| --- | --- | --- | --- |
| content_versions | version_id,version_number,status,created_by,created_at,published_at,change_summary | C: MD5(payload), max+1/allocation guard, draft→published, NULL author, now timestamps, fixed D summary | Necessary publication bookkeeping; no record of CMS narrative authority. CMS flag defaults false when column exists |
| scenario_edition_prices | version_id,clothing_cost,source_snapshot | C new version; P/D/C resolved clothing; entire catalog JSON | Financial/provenance data needed; snapshot unnecessarily includes authoring graph because current worker expects it |
| jobs | job_id,version_id,soc_code,title,description,area_code,area_name,geography_level,wage_year,median_hourly_wage,hours_per_week,entry_education,related_experience,on_job_training,simulation_requirements,wage_source_url,requirements_source_url,reviewed_at,last_synced_at,is_approved,is_active,needs_english_skills,needs_computer_skills | R copied, ID deterministically remapped. Subsequent wage patch UPDATEs median_hourly_wage,wage_year,wage_source_url,last_synced_at from catalog.wages by SOC and non-regressing year | Narrative/requirements preserved for jobs; authored wage can change without override binding. created_at defaults; generated weekly_gross_income recalculates |
| personas | persona_id,name,description,general_starting_balance,weekly_income,version_id,starting_job_id,has_english_skills,has_computer_skills | R copied/remapped; general_starting_balance replaced by settings.startingBalances[name] where present | Profile prose/skills preserved, authored starting cash can be replaced; source-backed cash policy is not inferred from CMS edits |
| scenarios | scenario_id,version_id,title,description,category_id,persona_intent,schedule_type,default_day | D card title/description/category; category name resolves existing registry; C household assignment/MD5 ID; D005 scheduled Day18, others non_scheduled | Reconstructs library, not necessary for collecting provider data; arbitrary CMS scenarios absent |
| scenario_library_metadata | scenario_id,version_id,library_key,engine,requires_employment; enabled defaults true | D card key/engine/intent; C EMPLOYED or D025 gating | Resets authored enablement/classification/gating to generated definitions in new version |
| choices | choice_id,scenario_id,version_id,choice_text,balance_change,response_text,next_scenario_id,requires_cac,upfront_cost | D text/response/CAC flag; P/D/C amount; special household refund−fee and generated tax response; next_scenario_id=NULL | Reconstructs narrative and relationships; no CMS override comparison |
| scenario_fact_copy | scenario_id,version_id,fact_role,semantic_key,display_text,source_url,copy_kind,verified,evidence | D roles/keys/CAC prose; P/C general numerical rendering and source URLs; verified=true; evidence is constructed library_key/development_edition/source_hash object | Replaces CMS facts/citations/verification/evidence in new edition. reporting_period omitted/default, not faithfully copied from CMS |
| persona_expenses | expense_id,persona_id,version_id,name,amount,first_due_day,repeat_interval_days,late_fee_amount | D card title/day/fee definition; P/C indexed amount or household rent; repeat=NULL; MD5 scenario+'bill' ID | Regenerates bill list/schedule; omits CMS custom expenses/recurrence/fee edits except coincidences with catalog |
| scenario_bill_links | expense_id,scenario_id,version_id | C links regenerated expense and scenario | Needed for generated bills' context, but not general preservation of CMS relationships |

Jobs/personas copying statements are at core-body lines 27–38; scenario/metadata/choice/fact INSERTs at 43–69; expense/link INSERTs at 72–80; status publication at 90. Column defaults are additional INSERT effects, not separate explicit UPDATE statements.

No writes by the current publisher were found to `statistics`, `scenario_statistics`, `cac_support_effects`, `cac_services`, `cac_service_facts`, CMS choice ordering/lineage/receipts, playthroughs, responses, runtime expenses, group sessions/votes, Auth, or Explorer tables. **Not copying a content table is not equivalent to preserving its relationships in the new edition.** No DELETE, TRUNCATE, old-row replacement or gameplay cascade is in the current publisher body. Its triggers guard/allocate; they do not submit gameplay actions or retarget old runs.

### 2.3 Proposed publisher in gated installer: different write authority

This is not the publisher installed by main's migrations. `docs/sql/install_cms_on_existing_database.sql:2703–2891` defines the alternative, also preserved in `automatic_publisher_cms_compatibility.sql`.

| Target | Proposed writes | Provenance / preservation intention |
| --- | --- | --- |
| source_refresh_private.bindings | register_wages INSERTs source-version bindings; publication INSERTs remapped per-version binding rows | Existing job coordinates, locator and captured expected/guard; not arbitrary table writes |
| source_refresh_private.observations | wage-registration INSERT; UPDATE clock,value,overridden during processing | Provider projections/clocks and authored-difference detection, including removed/inactive bindings |
| source_refresh_private.lineage | INSERT mappings for seven copied identity families | C new UUIDs preserving relationships through explicit mapping |
| source_refresh_private.receipts | INSERT no-op or changed request/source/result/catalog/report/time | C payload digest and diagnostics; no-op can write receipt without new edition |
| content_versions | INSERT new draft, then UPDATE status,published_at | C summary from approved input/default; max+1 guard; monotonic timestamp |
| Twelve content tables | INSERT copied non-generated columns: jobs,personas,scenarios,choices,persona_expenses,statistics,cac_support_effects,scenario_statistics,scenario_library_metadata,scenario_fact_copy,scenario_bill_links,scenario_edition_prices | R entire source graph, remapped edition and owned FKs; not reconstruction from catalog prose |
| Selected new content rows | UPDATE only projected field bundles shown below | P/C values, skipped on override detection |
| scenario_edition_prices.source_snapshot | UPDATE new version to effective provider catalog | Full refresh or scoped fact-only merge; intended carry-forward baseline |

The projected UPDATE allowlist is enforced by `project` and fixed binding kinds, not by a generic author-supplied UPDATE map (`install...:2496–2560,2862–2869`):

- choice → balance_change, upfront_cost;
- tax_choice → balance_change, upfront_cost, **response_text**;
- expense_amount → amount;
- expense_fee → late_fee_amount;
- fact → display_text, copy_kind, source_url (general role only);
- wage → median_hourly_wage, wage_year, wage_source_url;
- starting_balance → general_starting_balance;
- clothing → clothing_cost.

Thus even the proposal retains some narrative write authority: generated tax response text and source-bound general fact text/citations. It does not update fact evidence/reporting_period or wage last_synced_at through those projected bundles. Generated weekly gross is omitted on copy and recomputed by PostgreSQL.

No proposed runtime publisher DELETE was found. `ensure_snapshot` can INSERT/UPDATE new draft price snapshots during CMS copying; initial binding seeding writes only the new private tables during proposed installation. Those are distinct from an external refresh invocation. The unchanged release gate makes installation fail before reaching these definitions; no installed state is asserted.

## 3. Precise overwrite/displacement mechanisms

### Effective publisher definition, not just its first migration

| Source | Effect on final main routine |
| --- | --- |
| `20261117003427_scenario_source_refresh.sql` | Initial price/refresh structures and publisher |
| `20261117004053_fix_source_edition_validation.sql` | Replaces complete publisher body; base for the actual statements above |
| `20261117053718_fixed_tax_credit_copy.sql:3–11` | Changes generated tax response wording |
| `20261117061147_monthly_carry_forward.sql:18–39` | Injects source-wage UPDATE into newly copied jobs |
| `20261118020000_starting_balance_overrides.sql:4–20` | Injects name-based startingBalances validation/replacement |
| `20261118030000_bill_descriptions_and_birthday_retirement.sql:21–26` | Adjusts fixed card validation to 50 and retires D052 |

Captured hosted publisher JSON contains a further D019 exclusion. That capture is historical evidence only; current deployed definitions/bundles were not inspected.

### Static witnesses

| Condition | Exact resulting mechanism |
| --- | --- |
| Staff edits a scenario title/description, then a new valid live refresh publishes | scenarios INSERT takes c.title/c.description from catalog, not source scenario. Old edition survives; future setup selects regenerated content |
| Staff edits a choice's text/CAC requirement/effect | choices INSERT uses catalog text/flag/amount. No destination-row comparison or authored override marker exists in main |
| Staff deletes a catalog-backed scenario/choice | Rebuild iterates catalog and inserts it again for applicable households, provided complete publisher validation succeeds |
| Staff adds a D061 scenario or custom expense/fact | Not part of catalog iteration and not copied; absent from new default. Historical references remain valid |
| Staff changes next_scenario_id | Regenerated choice explicitly inserts NULL; relationship lost from new edition |
| Staff changes enabled/engine/employment eligibility or schedule | Metadata/scenario INSERT resets from catalog defaults and special rules; generated household applicability is based on name/intent |
| Staff edits source citation/semantic key/evidence/verified | New fact derives catalog/rendering; verified=true and evidence constructed afresh; CMS settings are not read |
| Staff edits wage | Jobs copied, then matching incoming SOC/year UPDATE may replace wage/source/sync values; no binding override mechanism in main |
| Staff edits Alex starting cash | Presence of valid settings.startingBalances.Alex replaces copied balance, regardless of CMS value |
| Only CPI/Census input changed | Full publication still reconstructs the content graph; numerical-only change does not restrict downstream writes to numerical columns |

These are demonstrated **by direct assignment/control-flow inspection**, not a new database reproduction. Each requires a successful new publication. Four-persona/two-job/fixed-tax/catalog checks or constraints can instead reject publication, leaving the existing default unchanged. CMS edits to copied job/persona prose generally survive; not every field is overwritten.

ID remapping is explicit: new version MD5(full payload); jobs/personas MD5(new version + old ID); scenarios MD5(new version + new persona + card key); choices MD5(new scenario + choice key); expense MD5(new scenario + 'bill'). These are not stable CMS logical identities. Category lookup by name and named household filters are additional reconstruction dependencies.

Existing run/session version IDs and runtime financial snapshots are never retargeted by these statements. This is **default-edition displacement**, not destruction of historical rows. Publication uses now() in main, versus CMS clock_timestamp(); shared locking does not guarantee number/time selector agreement for transactions started in another order.

## 4. Catalog-consumer classification

The full checked-in top-level field set is accounted for below. Some fields are copied into the result/snapshot without an independent calculation; that is transport consumption, not evidence that external retrieval needs them.

Codes: **E** external retrieval configuration; **F** financial calculation; **I** logical identity; **N** narrative/authored content; **P** construction/publication; **H** history/validation.

| Field/family | Class | Actual use / relational alternative evidence |
| --- | --- | --- |
| schemaVersion | H | Transport format marker carried through; not evidence of a general ingestion schema |
| revision | H,P | Fixed publisher revision validation |
| refreshPolicy | H | Worker claim/ready-result reuse/monthly completion policy |
| sourceHash | H | Provider snapshot and generated fact evidence provenance |
| baselinePeriod | F,E | CPI baseline request/calculation |
| bindings.*.amount/series/source/baselinePeriod | F,E,I | Fixed provider/formula slots; final CMS money alone does not reconstruct these definitions |
| rentZipCodes | E | Request/cache ZIP list |
| rentHouseholds.*.bedrooms/share | F,I | Named household allocation; not equivalent to persona.description |
| provisionalRents | F,H | Initial/prior-compatible rent fallback; not an arbitrary live market observation |
| startingBalances | F,I,P | Name-based profile replacement; relational starting balance exists but is not authoritative to this rule |
| clothing,taxFee,taxRefund,refunds | F,I | Initial/effective price/credit values; CPI-adjusted simulation inputs, not IRS lookup |
| taxPolicy | H,N | Descriptive policy text transported with catalog; not evaluated as financial code |
| cards[].key | I,P | Source/recap/card lookup and ID generation |
| cards[].title/description/category | N,P | Regenerated scenario values; relational scenarios/categories already contain equivalents |
| cards[].engine/intent | I,P | Construction/classification/household filtering; metadata/persona assignment cover flattened results, not every original intent expression |
| choices[].key | I | Financial slot/ID generation; no ordinary SQL source-choice-key column |
| choices[].text/response/requires_cac | N,P | Regenerated choices; existing relational equivalents available |
| choices[].amount/upfront_cost/refunds | F,P | Indexed amounts, paid fee and household calculation intermediates |
| facts[].role/text/template/semantic_key/copy_kind/source_url/evidence | N,I,P,H | Numerical rendering plus author-supplied contextual/CAC copy. SQL has final fact fields; original templates/provenance are not all recoverable from rendered text |
| bill.day/amount/fee/source | F,E,P | Expense construction/schedule and economic method; current SQL holds effective values/schedule but not all baseline source configuration |

Generated refresh fields (`wages`, `freshness`, `checkedAt`, `censusFacts`, `rents`) are results/continuation data rather than original scenario narratives. The wage payload is built from current job coordinates plus observations, not a catalog of job titles. Additional raw observations/sources in the result are stored in the operational result JSON; they are not direct SQL gameplay instructions.

Relational scenario/choice/fact/persona/expense rows can supply much existing authored content. Current publisher/worker code does not generally read that graph, so it cannot simply switch input locations without reconciling keys, templates, source profiles and callers. This observation does not propose a replacement schema.

## 5. Where data refresh and content publication are coupled

| Responsibility | Current boundary |
| --- | --- |
| Retrieve provider data | Pure/injected adapter functions plus worker's operational cache callbacks; no content INSERT inherently needed |
| Store retrieval outcome | Normal worker PATCHes result before publication; ZIP caches persist earlier |
| Calculate simulation inputs | refreshCatalog updates financial catalog slots independently of SQL |
| Persist canonical provider snapshot | source_snapshot is inserted **inside new edition construction**; no separate normal worker snapshot-only update API |
| Apply input values to gameplay | Current publisher combines value application with jobs/personas copy and scenario-library rebuilding |
| Publish authored graph | Same SQL call inserts narrative/metadata/relations and flips published status |

**Can external data be refreshed without library publication?** Yes for retrieval/calculation and normal operational-result/cache persistence: dryRun:true reaches those operations and returns before the publisher. Census dry run retrieves/renders and returns without its monthly persistence path. `census-status` only checks configuration. **No** for updating the canonical edition's price snapshot or simulation-facing values through this current worker: those actions occur in the publisher, which reconstructs the graph. Dry run is not a general source-observation maintenance API and normal dry run is not database-read-only.

Important transaction/retry distinctions:

- Claim rows, cache writes, result PATCH, publisher transaction and completion PATCH are separate REST transactions.
- Publisher exceptions roll back its new content. They do not roll back earlier claims/cache/result writes.
- Completion PATCH failure can leave a published version while operational status becomes blocked; retries must account for deterministic payload identity.
- Existing published payload UUID returns the prior version; same-policy monthly completion may skip provider retrieval entirely. A ready result can be reused without another fetch.
- Neither reuse mechanism proves the worker's source edition is still current when it finally publishes; SQL selects its own latest source under the shared lock, while payload resolution happened earlier.

### Adjacent paths, not writes performed by this worker

`tools/build-library-edition.mjs` produces direct SQL that also rebuilds/publishes content; it bypasses the automatic RPC. `build-authored-copy-edition.mjs` generates a repair caller using the same RPC followed by summary UPDATE; that extra write is **not** in the normal worker path. The gated freeze trigger rejects it. `integrations/bls_oews/` is a separate diagnostic draft-job importer. Explorer publishes observations in explorer_* tables using its own worker/RPCs; those writes must not be conflated with simulation refresh. Cron/Vault installation declarations change infrastructure only when separately executed, not on every refresh.

## 6. Preservation obligations and removal impact

| Dependency/responsibility | Classification | Reason and evidence |
| --- | --- | --- |
| Fixed provider adapters, geography/period/unit validation | **Requires preservation** | game-data.mjs and census-facts.mjs supply validated observations, independently of narrative construction |
| CPI baselines, household rent shares, tax simulation baselines, bill formulas and wage transforms | **Requires preservation** | catalog.mjs and projection functions define current financial semantics; effective amounts do not encode their provenance |
| Claims, ZIP request limits/cache, failures and freshness | **Requires preservation** | Current worker/claim/cache path protects operations and reports carry-forward |
| Historical provider snapshots and source attribution | **Requires preservation** | Used by previousPrice, Census carry-forward and price-status readers; retirement of narrative authority must not erase evidence |
| Employment progression and authoritative run balances | **Requires preservation** | Protected gameplay functions; not implemented by provider adapters, and not legitimate refresh write targets |
| Eligibility, scheduling, recaps and rent priority | **Requires preservation** | individual_scenario_candidates, event recap lookup and capped_bill_schedule depend on metadata/links; unrelated to whether catalog prose is authoritative |
| Arbitrary catalog title/description/choice/CAC-fact reconstruction as routine-refresh authority | **Safe to eliminate as an authority responsibility**, not as an immediate deletion | External HTTP retrieval does not require these strings; current function and worker contracts still consume them |
| Whole-library recreation for each numerical update | **Requires replacement behavior** | Current entry point combines snapshot/value persistence with reconstruction; simply deleting INSERTs would leave an incomplete call contract |
| Source-slot keys and destination association resolution | **Requires replacement behavior** | Currently encoded in card/choice/household conventions; proposed relational bindings are not yet established as correct or installed |
| Generated tax response / numeric fact rendering | **Requires further investigation** | Mixes source values and narrative; requires explicit ownership without silently replacing staff prose |
| Raw evidence and rendered reporting-period preservation | **Requires further investigation** | Main facts reconstruct evidence and omit reporting_period; proposed bundles also do not update every provenance field |
| Historical-source D019 expenses and key evolution | **Requires further investigation** | Catalog transport/metadata/independent expenses are separate; existing retirement checks do not prove full coverage |
| CMS publication/immutability/access controls | **Requires preservation** | Refresh authority must not bypass staff authoring guards or expose private gameplay; proposal preflight has a known raw-row exposure |

The proposal's authored-override checks are useful mechanisms but not proof of preservation: globally keyed observations.overridden can affect sibling branches; tax guards omit persona relationship changes; carried-forward wage URLs can establish unverified changed coordinates. These are static code-path findings described in the existing investigations, not corrected here. Main has no such override checks at all.

## 7. Verification scope and unresolved evidence

This document follows statements and value provenance, not function comments alone. No behavior was newly demonstrated against PostgreSQL. No statement about current hosted schema, Edge bundle, active cron or real provider response is made. The prior documents remain historical repository investigations, not deployment attestations.

The current installer still contains the malformed installation_snapshot dynamic query (`install_cms_on_existing_database.sql:906`) and unconditional release gate. Neither was changed. This audit did not run artifact/model tests because they cannot establish the requested write authority more strongly than direct inspection, and no implementation changed.

Outstanding evidence: deployed function/bundle identity; actual source-binding coverage if ever installed; approved division of ownership for numerical prose/tax response; supported repair callers; raw-versus-rendered evidence retention policy. These cannot be inferred merely from existing class/column names.

## Conclusion

The existing updater does more than retrieve external data: its publisher has authority to reconstruct the authored content graph for the next default edition. Historical rows and pins survive, but CMS-authored narrative, custom additions, relationships and financial edits are not generally preserved in that next graph. Retrieval and calculation can run without publication, while canonical snapshot/value persistence is currently coupled to reconstruction. Retiring catalog authority must preserve the independent data/financial/gameplay obligations identified above; this document does not prescribe their replacement implementation.
