# Main content and source systems investigation

> **Archived point-in-time investigation — November 25, 2026.** Its automatic-publisher trace describes the pre-November 26 implementation and is superseded for current repository behavior by the shared-copy/numerical-maintenance implementation. Use [the API write-authority reference](../api.md#numerical-projection-and-copy-boundary), [CMS publication design](../cms-publication-design.md), and [numerical refresh operations](../supabase-game-data-setup.md) for current boundaries. The captured schema/catalog evidence remains historical and does not establish hosted state.

Repository investigation, November 25, 2026. Scope: integrated `acms+main-integration`, committed main/CMS code and gated installation proposal. No database connections, SQL execution or implementation changes. Database facts below are definitions in repository SQL and the captured `cms_hosted_reference_20261125.json`, not observations of a current database. The empty initial migration prevents treating repository DDL as a complete fresh-install schema.

## 1. What the scenario library actually is

There are three distinct representations:

1. Authored cards: `docs/data/scenario-library-draft.json`, compiled by `integrations/game_data/catalog.mjs:buildCatalog`.
2. Provider transport catalog: `supabase/functions/_shared/game-data-catalog.json`, with cards, formula bindings, profiles and prices.
3. Gameplay rows: `public.scenarios`, `choices`, `scenario_library_metadata`, facts and expenses.

The following is the **exact metadata DDL** from `supabase/migrations/20261109181822_library_routing.sql:5–13` (the corresponding source excerpt is also reproduced below).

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

`scenario_id`'s primary key allows **at most one metadata row per scenario**. It does not require every scenario to have metadata. The two unique constraints create indexes. The three-column UNIQUE does not make `library_key` unique within an edition: each household can have its own D005, for example. The separate FKs do not themselves enforce that the scenario's edition equals metadata.version_id; CMS relationship validation supplies an additional check. The column is `version_id`, not `edition`.

The migration enables RLS, grants service-role maintenance access, and grants authenticated SELECT through `library_metadata_published`, which checks the associated version's published status. Subsequent library and CMS content guards protect writes. These declarations are not evidence of current deployed permissions.

| Field | Actual meaning and consumers |
| --- | --- |
| `library_key` | Logical authored card identifier, D001–D060 for the original library. CMS-created scenarios start above D060. It is used for recap-event lookup, tax D005 handling, source mapping and rent priority D006. It is not the scenario's physical identity. |
| `engine` | Classification among ordinary/employment/bill. Individual ordinary eligibility requires `ordinary`. Employment and bills remain separate hardcoded engines; changing this string does not implement a new event or move the employment sequence. |
| `enabled` | Filters ordinary individual selection when metadata exists. It is not a global hide flag: employment recap lookup, group selection and expense initialization do not universally honor it. Disabling a bill scenario does not cancel its independent expense. |
| `requires_employment` | For ordinary selection, requires `current_job_id IS NOT NULL`. It does not hire a player or modify the interview sequence. |

### Actual readers and creation paths

- `public.individual_scenario_candidates` and `manage_scheduled_scenario_progression`: `supabase/migrations/20261125211451_individual_publication_routing.sql:14` onward. Selection requires matching persona and edition. Metadata, if present, must be enabled, ordinary and employment-eligible. Scheduled scenarios match the day; pool scenarios require metadata and exclude D005.
- `get_event_recap_facts`: `supabase/migrations/20261109181824_event_recap_facts.sql`, matches library key and run persona. This is recap lookup, not employment execution.
- `capped_bill_schedule`: `supabase/migrations/20261118000000_six_bill_run_cap.sql`, uses linked D006 metadata to prioritize rent before sampling remaining occurrences.
- `cms_private.publication_route`, `publication_events`, and `cms_publication_preflight`: route/reachability and recap inspection. The gated installer adapts bill analysis to the capped schedule; the standalone committed correction retains uncapped authored-expense analysis.
- Immutable-library guards: `supabase/migrations/20261109183456_guard_library_content.sql`.
- Group controller/state functions use independent question selection and employment/bill logic. Do not assume individual metadata eligibility applies to them.
- Frontend gameplay reads the server-selected scenario through `services/scenarioContent.ts`; it does not run the metadata selector. CMS save/copy RPCs create or preserve metadata internally; the editor does not provide full control of those fields.

`cms_save_scenario` inserts metadata for a new scenario with a generated D061-or-higher key and `engine='ordinary'`, relying on enabled/employment defaults. Copies remap scenario IDs and copy metadata. The automatic publisher inserts one metadata row for each generated household/card pair, with the card's engine and employment gating (`intent='EMPLOYED'` or D025); enabled defaults true. It does not update historical metadata in place.

**Missing metadata:** current integrated eligibility permits assigned metadata-free **scheduled** scenarios. Metadata-free non-scheduled scenarios are not pooled because `m.library_key <> 'D005'` is NULL. Unassigned scenarios remain excluded. Before the November 25 correction, any metadata in an edition activated an edition-wide inner-join path and could make all legacy scenarios disappear. That old switch is no longer the final individual definition.

**Hardcoded employment remains:** `submit_employment_action` in `20261103000000_employment_gameplay.sql` and later patches controls initialize, prepare, apply, interviews, reapplication, wages and terminal stages. `frontend/src/state/employmentWalkthrough.ts` and the protected RPC's document contract model that sequence. D001–D004 can provide contextual recap facts; their metadata does not replace the state machine.

**Concrete example:** an authored ordinary D008 card compiles to catalog text/choices plus a bill definition where configured. The publisher inserts household-specific scenario IDs, metadata and choice IDs. Only the ordinary-classified, assigned, enabled scenarios can be candidates for an eligible ordinary day. If its engine is `bill`, the expense and `scenario_bill_links` drive the bill flow instead; merely changing metadata does not construct or remove that expense. A CMS-created assigned scheduled D061 similarly becomes a candidate on its configured day, without changing employment progression.

## 2. What external data is retrieved

The simulation collector is a **fixed adapter set with predefined formulas and catalog mappings**, not an arbitrary-dataset ingestion engine. Environment keys provide authentication, not editorial dataset configuration.

### Simulation-edition integrations

| Provider | Actual request and resolution | Transformation and destination | Missing-data behavior |
| --- | --- | --- | --- |
| BLS CPI | POST `https://api.bls.gov/publicAPI/v2/timeseries/data/`; `seriesid` in batches of 20, `startyear=min(baseline year,current year−2)`, `endyear=current year`, optional `registrationkey`. US city-average `CUUR0000...` series. Exact card/category suffixes are in the appendix. | M01–M12 observations; baseline `2026-10`; baseline amount × latest CPI / baseline CPI, rounded to cents. General all-items CPI fallback. Produces catalog choices, bills, fees, clothing, tax fee and simulation credit; publisher writes financial columns. Numerical fact text uses its own semantic-key series and year-over-year pair. | Category-series fallback to all-items, then validated prior values where available; unresolved required prices block readiness. |
| BLS OEWS | Same POST endpoint; series `OEUM` + area padded to 7 + `000000` + SOC without hyphen + `08` (median hourly) or `13` (median annual). Current year−4 through current year. Coordinates come from job rows, not arbitrary browser inputs. | Latest usable annual hourly wage, or annual/2080; range validation; writes `median_hourly_wage`, `wage_year`, `wage_source_url`, `last_synced_at` in existing publisher/importer paths. SQL generates weekly gross from hours. | Carries forward the job's published wage/source/year and reports freshness; no usable wage can block readiness. |
| Census ACS | GET `https://api.census.gov/data/{year}/acs/acs5`; `get=NAME,...E,...M`, batches of 40 variables, `for=place:68516`, `in=state:13`, optional key. Sandy Springs, Georgia. Tries current year−1 down through current year−3. | Nine fixed card mappings, listed below. Counts become percentages, with specified denominator exclusions; B25010 is an average. Records observation/evidence and rendered general fact text. It does **not** fetch tax credits or set scenario costs. | Older annual releases are attempted; verified previous fact observations may be carried forward. Manual Census operation requires nine complete facts. |
| EIA | GET `https://api.eia.gov/v2/electricity/retail-sales/data/`; monthly, `data[0]=revenue`, `data[1]=customers`, GA/RES facets, descending period, length 1, API key. | `electricityBill`: revenue × 1,000,000 / customers. This is dollars per customer, not cents/kWh. Feeds D007 bill amount and related rendering. | Prior validated electricity amount/facts can be retained; no usable required result blocks readiness. |
| RentCast | GET `https://api.rentcast.io/v1/markets?zipCode={zip}` with `X-Api-Key`. ZIPs 30327, 30328, 30338, 30342, 30346, 30350. | Rental averages/listing counts for one/two bedrooms; listing-count weighted averages across ZIPs; household bedroom/share profiles. Writes catalog rents, then D006 expense amounts. Stores ZIP/month request cache. | Enforces attempt/cache controls; prior usable rents or initial provisional rents can supply carry-forward. Profiles are fixed in the catalog builder. |

Tax refunds are **CPI-adjusted simulation baselines**, not IRS API retrieval: Alex 989, Jordan 1989, Patricia 989, Sofia 989. Initial clothing baseline is 60 and paid tax preparation 250. Alex's starting-balance override is 1500. These are implementation inputs, not newly endorsed economic rules.

Exact ACS variable mapping (`census-facts.mjs:censusBindings`):

| Card | Numerator | Denominator / operation |
| --- | --- | --- |
| D001 | B23025_005E | B23025_003E |
| D003 | B23025_007E | B23025_001E |
| D004 | B08303_012E + _013E | B08303_001E |
| D006 | B25070_007E + _008E + _009E + _010E | B25070_001E − _011E |
| D020 | B27001 cells 005,008,011,014,017,020,023,026,029,033,036,039,042,045,048,051,054,057 | B27001_001E |
| D028 | B25048_003E | B25048_001E |
| D032 | B25010_003E | Average directly, not percentage |
| D044 | B08201_002E | B08201_001E |
| D055 | B17010_002E | B17010_001E |

The adapter also requests the corresponding M cells. Raw response geography and cells are validated before calculations. Reporting periods are source periods, not gameplay days.

### Scheduling, operational storage and Explorer distinction

`supabase/functions/refresh-game-data/index.ts` is the actual maintenance HTTP caller: authorization → claim/cache operations → provider resolution → readiness check → `rpc/publish_scenario_source_edition`. Monthly cron is defined in `20261117011151_schedule_game_data_refresh.sql`; manual POSTs use the same worker, including Census-specific operations. `game_data_refresh_runs` stores operational results/catalogs; `rentcast_monthly_zip_cache` stores cache/attempt state. Published `scenario_edition_prices.source_snapshot` stores the provider catalog used for carry-forward. There is no general simulation raw-observation relational repository in main.

The Python `integrations/bls_oews/` importer and `.github/workflows/bls_oews_sync.yml` are a separate manual diagnostic path for draft jobs; CMS drafts are excluded. They do not implement CMS association management.

Explorer has its own `refresh-explorer-statistics` worker and monthly scheduling, readers and observation publication. Its adapters read `explorer_statistics.source_reference` and write `explorer_statistic_observations`, not simulation financial content:

- Census: allowlisted ACS datasets plus SAIPE, declared variables/geographies, optional sums/denominators/margins.
- EIA: same retail-sales endpoint but **price**, selected state/sector; cents/kWh visualization data rather than the simulation bill formula.
- FRED: `https://api.stlouisfed.org/fred/series/observations`, `series_id`, API key, JSON, descending order, limit 60; supported level/year-over-year transforms and monthly/quarterly frequencies.
- Socrata: `https://{domain}/resource/{dataset_id}.json`, declared period/value fields with fixed descending-order/limit query construction.

Explorer is more metadata-driven than simulation refresh, but only its implemented provider adapters and transformations are supported. Exact currently seeded source-reference objects, series IDs, datasets and geographies are reproduced from the Explorer migrations in the appendix; they are not arbitrary CMS-selectable providers. Failures retain previous published observations rather than replacing them with fabricated values.

## 3. Source bindings: structures and exact field relationships

### Existing versus proposed

**Main already has** catalog JSON `bindings`, keyed by choice/card/price identifiers, with baseline amount, CPI series, source kind and baseline period. They guide `refreshCatalog`. These are not `source_refresh_private.bindings` rows.

**The installer proposes** the four relational tables reproduced verbatim in the schema appendix. None is established as installed by this investigation.

| Structure | Columns and semantics |
| --- | --- |
| `bindings` | `version_id`: content snapshot; `binding_id`: stable source slot identity; `table_name`/`row_id`: destination record; `locator`: provider/catalog slot selector; `expected`: previously accepted destination field bundle; `guard`: semantic context used to detect authored changes. PK `(version_id,binding_id)`. |
| `observations` | `binding_id`: global PK; `clock`: JSON per-source clocks; `value`: projected provider field bundle; `overridden`: sticky flag. No declared FK to bindings. This is not the complete raw provider response. |
| `lineage` | `version_id`, `table_name`, `source_id`, `draft_id`: automatic-copy ID mapping. PK source mapping and unique destination mapping. Joins ancestry with CMS lineage. |
| `receipts` | `request_hash`: payload digest PK; `source_version`, `result_version`; `changed`; `operation`; original `catalog`; diagnostic `report`; `committed_at`. Partial unique index allows one changed parent receipt per result version. |

Bindings have a version FK but **no polymorphic FK** enforcing `row_id` against the named destination table. Observations are globally keyed, whereas bindings have per-version rows. Those distinctions matter for integrity and branch behavior.

```mermaid
flowchart LR
 P[External provider response] --> A[Fixed adapter and formulas]
 A --> C[Resolved catalog JSON]
 C --> O[project: value bundle and clock]
 C --> S[Price source_snapshot / receipt catalog]
 O --> B[Binding locator + expected + guard]
 B --> D[Typed destination row fields]
 L[CMS / automatic ancestry mappings] --> B
 D --> G[Generated income or runtime snapshots]
```

### Proposed functions and their actual call chain

`capture(row,locator)` extracts the current field bundle and meaning guard. `project(catalog,locator)` extracts/transforms the incoming bundle. `ancestors` traverses CMS workspaces/lineage and changed automatic receipts/lineage. `resolve_bindings` locates nearest applicable bindings for current rows. `register_wages` can register a job's declared BLS coordinates. `ensure_snapshot` supplies/copies the provider snapshot and clothing binding for a new CMS draft. `choice_positions` finds editor ordering through ancestry.

The initial `source_seed_bindings` DO block runs during the proposed installation. It checks existing row values against projected catalog values and fails rather than guessing when they disagree. Publisher calls `register_wages`, `resolve_bindings`, `capture`, `project`, then copies/remaps destination content and carries bindings forward. `cms_create_draft` calls `choice_positions` and `ensure_snapshot`. Thus these functions are connected to real proposed call paths, not unused conceptual helpers.

### Monetary field inventory and mapping

The suggested names `choices.balance_effect`, `jobs.hourly_wage`, `jobs.weekly_hours`, and `persona_expenses.late_fee` are **not the actual schema names**.

| Exact location | Main origin/calculation | Proposed binding and transformation | Override/copy behavior |
| --- | --- | --- | --- |
| `choices.balance_change` | Authored direct signed effect; catalog refresh converts indexed positive cost into negative effect; tax choices use refund minus fee | `choice`: card + choice key → `amount`; `tax_choice`: household refund and paid fee | CMS editable; proposed captured bundle/guard mismatch preserves override; copy retains value |
| `choices.upfront_cost` | Affordability threshold, separate from signed effect; tax paid option uses tax fee | Same choice/tax bundle; direct numeric projection | CMS editable; bundle-level override |
| `jobs.median_hourly_wage` | OEWS hourly median or annual/2080; CMS/manual draft value also possible | `wage`: SOC + area + declared URL; projected hourly | Editable, source-coordinate/value guard; copied |
| `jobs.hours_per_week` | Authored working hours | **No proposed source binding** | CMS editable and copied |
| `jobs.weekly_gross_income` | `round(median_hourly_wage * hours_per_week,2)` STORED GENERATED ALWAYS | **No direct binding** | Not editable; copy omits generated column and PostgreSQL recomputes |
| `persona_expenses.amount` | D006 RentCast rent/profile; D007 EIA bill; other mapped bills CPI baseline | `expense_amount`: card/household; D006 uses rents/provisional rents, others card.bill.amount | CMS editable; expense-name/value guard protects overrides |
| `persona_expenses.late_fee_amount` | Fixed simulation fee, indexed where configured; not interest | Separate `expense_fee`: card.bill.fee | Independent from amount binding; CMS editable; copied |
| `scenario_edition_prices.clothing_cost` | Indexed clothing baseline | `clothing`: catalog.clothing | No current CMS editor; copied/ensured snapshot |
| `personas.general_starting_balance` | Copied profile value; catalog startingBalances currently overrides Alex | `starting_balance`: household key, only when provided | CMS editable; copied; no universal source rule for all personas |
| `personas.weekly_income` | Stored legacy initial income; CMS/runtime require unemployment initialization semantics | **No proposed binding** | Copied; not a general CMS income-rule editor |
| `cac_support_effects.assistance_amount` | Legacy authored support amount | **No proposed binding** | Copied; ordinary submission rejects unsupported effect records |
| `playthroughs.current_balance` | Initial persona balance plus committed decisions, pay and payments | **No binding** | Protected runtime state; not copied into new content |
| `player_responses.balance_change_applied`, `balance_after` | Committed decision snapshots | **No binding** | Historical outcome preserved |
| `playthrough_expenses.amount_due`, `late_fee_amount`, `payment_balance_after` | Occurrence/settlement snapshots | **No binding** | Remain pinned; later expense edits do not rewrite obligations |
| `playthroughs.employment_state` money strings (`clothingCost`, `weeklyIncome`, history changes) | Initialized pinned clothing, hired job gross, committed action history | **No direct binding** | Protected RPC data; later source update does not rewrite run JSON |
| `group_sessions.shared_balance`, `weekly_income` | Group setup and committed controller/paycheck effects | **No binding** | Session-pinned runtime values |
| `group_private.bill_occurrences.principal`, `late_fee` | Group calendar snapshots of persona expenses | **No binding** | Private runtime obligations |
| Group clothing deduction | Controller/reader currently use fixed 60 after later main replacement | **No edition binding consumed here** | Do not equate with individual clothing price |
| `statistics.value`, `cac_service_facts.value`, Explorer observation values/ranges | May represent money depending on unit, but are contextual/statistical values | **No proposed financial binding** | Not automatically turned into gameplay charges |

Provider catalog fields `taxFee`, `taxRefund`, `refunds`, `clothing`, `rents`, `provisionalRents`, and indexed `bindings.*.amount` are JSON intermediates, not additional authoritative financial SQL columns. Raw annual wages are transformed before hourly storage. Generated weekly gross does not bypass source ownership: changing wage or authored hours recalculates gross automatically.

The binding is a **destination-record slot containing a field bundle**, not a universal one-row-per-column mapping. A wage binding owns three fields; a tax choice includes response text as well as money. Expense amount and fee are separate bindings. `fact` owns display text/copy kind/source URL, with semantic-key guard; it does not maintain every evidence/reporting field.

**Concrete rent example:** RentCast ZIP bedroom data → listing-weighted one-bedroom rent → Alex share 0.5 → catalog.rents.Alex → locator `{kind:'expense_amount',card:'D006',household:'Alex'}` → identified expense row's `amount`. This does not bind its schedule or fee. Provider JSON and observation clocks remain distinct from the final amount.

**Concrete wage example:** job SOC/area → OEUM series 08/13 → validated hourly → wage locator → median_hourly_wage/year/URL → PostgreSQL-generated weekly gross using authored hours. A source update cannot directly write the generated column.

### Editorial implications

The proposal can represent associations for its allowlisted destination tables and hardcoded locator kinds. It does **not** provide a generic existing-source registry picker or association-management RPC. A CMS administrator cannot currently establish a new arbitrary source association through the UI. The conceptual operation would be selecting an already supported source slot and an allowed destination, recording its expected/guard context and ancestry; current code only seeds known mappings and registers BLS jobs automatically.

The requested separation—source collection maintained independently, associations controlled by simulation managers—is only partially supported. Collection and projection are separated, but associations still depend on fixed card/choice/household identifiers and code-defined transformations. No new editorial requirements or interface design are implied by that finding.

## 4. Actual automatic publication sequence

The entry point is `public.publish_scenario_source_edition(jsonb)`, invoked by the maintenance Edge Function. Its effective main implementation is the replacement in `20261117004053_fix_source_edition_validation.sql`, followed by the tax-copy, carry-forward, starting-balance and birthday-retirement patches. Reading the first definition alone is incorrect. The captured hosted publisher includes an additional D019 exclusion absent from main; this investigation did not verify any live implementation.

SQL sequence:

1. Require `auth.role()='service_role'`; take advisory lock `(6310,1115)`.
2. Validate predefined catalog revision/card identities/count. A later patch adjusts the retired birthday catalog count; these are fixed-library assumptions, not a generic edition validator.
3. Derive `new_version=md5(p_catalog::text)::uuid`. If that published ID already exists, return it (payload-based retry).
4. Select latest published `source_version` by descending version_number.
5. INSERT a new draft version with max+1 (the CMS allocation trigger also allocates numbers once installed).
6. INSERT edition price and entire input source_snapshot.
7. Copy **jobs and personas** from the source using deterministic remapped IDs; apply later source wage and starting-balance patches. Jobs retain non-source authored fields; generated gross is not supplied. Persona starting-job IDs are remapped.
8. Iterate every copied persona and predefined catalog card, checking intent/profile applicability. Resolve categories by name.
9. INSERT regenerated scenarios, metadata, choices and facts. Scenario ID is MD5(new version + new persona + library key); choice ID is MD5(scenario ID + choice key). D005 is scheduled Day 18; other generated scenarios use the catalog's library routing assumptions. Choice next_scenario_id is set NULL.
10. INSERT catalog bills as **new** persona_expenses and scenario_bill_links, with deterministic expense ID MD5(scenario ID + 'bill'); no old expense list is copied.
11. Require exactly four personas, two eligible jobs and the expected tax structure. Publish with `published_at=now()` and return the new ID.

No historical scenario rows are deleted by this routine. The loss is **omission from the new default edition**, not in-place deletion: CMS-added scenarios, expenses, choices, destinations, custom facts and other unknown structures are not copied. `statistics`, `scenario_statistics`, and `cac_support_effects` are not part of its jobs/personas copy graph. Thus it cannot safely carry arbitrary authored content forward.

The publisher's SQL is transactional: a validation/constraint error rolls back its new rows. Edge claims/cache/status updates happen in other requests, so the overall refresh operation is not one database transaction. Same-month completed-policy checks can short-circuit another request. No-op/retry behavior depends on full catalog content (including metadata), not only financial equality. A new transaction can create a higher number with an earlier transaction-start timestamp than a CMS publication; the shared lock does not solve that ordering difference. Existing run/session pins remain unchanged.

Other publication mechanisms:

- CMS `cms_publish_draft` uses its reviewed RPC and permits; not described further here.
- `tools/build-library-edition.mjs` → `supabase/content/scenario-library-facts-fixes.sql`: direct INSERT/build/UPDATE-to-published path, bypasses the automatic RPC.
- `tools/build-authored-copy-edition.mjs` → `restore-authored-facts.sql`: payload repair through the RPC, then post-publication summary UPDATE.
- `supabase/content/birthday-removal-and-coworker-lunch.sql`: direct reviewed content publication mechanism; inspect separately before reuse.
- Historical provisioning/fixture tools and privileged direct SQL can also create versions; this is not a supported general administration workflow.
- Explorer `record_explorer_observation`, `publish_explorer_observation`, promotion/restoration functions publish statistical observations, **not simulation editions**.

## 5. Gated compatibility infrastructure assessment

The installer adds relational binding/observation/ancestry/receipt storage, initializes reviewed mappings, changes CMS copying to retain provider snapshots/order, and replaces the automatic publisher with a **copy-the-entire-content-graph, then update bound fields** algorithm. It also freezes published metadata and installs the committed individual selector. Existing collection adapters remain responsible for data retrieval. The proposal does not fetch provider APIs inside PostgreSQL.

Its publisher calls the binding functions described above, tracks exact-payload receipts, rejects stale changed observations, clones twelve content tables with new identities, applies only projected bound field bundles, carries bindings forward, and uses monotonic publication time. This is fundamentally different from main's catalog regeneration. It is unreachable during installation because the unconditional gate precedes DDL.

### Rechecked findings (static evidence, not new execution tests)

| Finding | Status and exact witness |
| --- | --- |
| Malformed snapshot SQL | **Still valid.** `install_cms_on_existing_database.sql:906`, installation_snapshot dynamic query contains `string_agg(..., ORDER BY ...)` and `coalesce(...,)`. The first snapshot call would fail. Renderer reproduces it. |
| Raw gameplay exposure | **Still valid.** `cms_publication_preflight`, around line 2117, aggregates full external referencing rows into returned findings. Published target merely adds PUB-STATE and continues. Staff can receive other players' run/group data. |
| Cross-branch override state | **Still valid.** observations is globally keyed by binding_id; publisher around 2801 respects global overridden. Override $23 on branch A can suppress provider $12 on branch B copied from original $10, although B never contained A's edit. |
| Relationship-sensitive tax binding | **Still valid.** capture's tax guard omits scenario persona ownership; project uses locator.household. Reassigning the scenario without changing its choices retains the previous household's source calculation. |
| Repair caller | **Still valid.** builder's trailing change_summary UPDATE conflicts with freeze_published_version. It rolls back the caller's transaction. The documented `_source_request` scope/prepublication summary has not been adopted by the generator. |
| Wage coordinates | **Still valid, conditional path.** project accepts carried-forward declared URL even when it does not match newly declared area/SOC series. register_wages can establish that new binding during outage. Duplicate SOC across areas is **not** a separate hosted-schema defect: jobs has UNIQUE(version_id,soc_code). |
| Historical D019 expense | **Coverage gap remains.** copying historical content, then deleting/disabling the D019 scenario can retain its independent expense while removing the metadata checked for retirement. No live target occurrence is claimed. Expense lineage requires closer inspection before asserting complete retirement preservation. |

Additional limitations relevant to associations: source semantic-key corrections fail closed rather than remap automatically; fact projection updates only its declared bundle; CMS has no explicit rebind/unbind workflow. Existing Census caller lacks `_source_request.operation='census-facts'` and therefore uses the proposal's general-refresh scope. Neither source bindings nor the proposal's static tests establish compatibility of all administrative callers.

### Meaning for future CMS integration

Keep the employment engine and financial/runtime protections separate from content associations. The metadata table is not evidence that all gameplay rules are configurable. The current collector supports a specific source catalog; the proposed relational layer can attach those supported source slots to destination bundles, but does not yet expose manager-controlled association maintenance. Before expanding CMS coverage, resolve the verified defects and reconcile the existing callers with that exact contract. No new CMS architecture or interface is proposed here.

## Source evidence appendix

The excerpts below preserve exact schemas, source identifiers and request construction without copying credentials. Line numbers refer to repository sources at investigation time. They supplement, rather than replace, the traces above.

### Proposed relational schema

Source: `docs/sql/install_cms_on_existing_database.sql:2418`.

```
CREATE SCHEMA source_refresh_private AUTHORIZATION postgres;

REVOKE ALL ON SCHEMA source_refresh_private FROM PUBLIC,anon,authenticated,service_role;

CREATE TABLE source_refresh_private.receipts (
 request_hash text PRIMARY KEY,
 source_version uuid NOT NULL REFERENCES public.content_versions(version_id),
 result_version uuid NOT NULL REFERENCES public.content_versions(version_id),
 changed boolean NOT NULL,
 operation text NOT NULL,
 catalog jsonb NOT NULL,
 report jsonb NOT NULL,
 committed_at timestamptz NOT NULL DEFAULT clock_timestamp()
);

CREATE UNIQUE INDEX source_refresh_one_parent ON source_refresh_private.receipts(result_version) WHERE changed;

CREATE TABLE source_refresh_private.lineage (
 version_id uuid NOT NULL REFERENCES public.content_versions(version_id),
 table_name text NOT NULL,
 source_id uuid NOT NULL,
 draft_id uuid NOT NULL,
 PRIMARY KEY(version_id,table_name,source_id),
 UNIQUE(version_id,table_name,draft_id)
);

CREATE TABLE source_refresh_private.bindings (
 version_id uuid NOT NULL REFERENCES public.content_versions(version_id),
 binding_id uuid NOT NULL,
 table_name text NOT NULL CHECK(table_name IN('jobs','personas','choices','persona_expenses','scenario_fact_copy','scenario_edition_prices')),
 row_id uuid NOT NULL,
 locator jsonb NOT NULL,
 expected jsonb NOT NULL,
 guard jsonb NOT NULL,
 PRIMARY KEY(version_id,binding_id)
);

CREATE TABLE source_refresh_private.observations (
 binding_id uuid PRIMARY KEY,
 clock jsonb NOT NULL,
 value jsonb NOT NULL,
 overridden boolean NOT NULL DEFAULT false
);

ALTER TABLE source_refresh_private.receipts ENABLE ROW LEVEL SECURITY;

ALTER TABLE source_refresh_private.lineage ENABLE ROW LEVEL SECURITY;

ALTER TABLE source_refresh_private.bindings ENABLE ROW LEVEL SECURITY;

ALTER TABLE source_refresh_private.observations ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON ALL TABLES IN SCHEMA source_refresh_private FROM PUBLIC,anon,authenticated,service_role;
```

### Exact CPI/card/profile formula catalog

Source: `integrations/game_data/catalog.mjs:1`.

```
// Shared source definitions for the edition builder and scheduled refresh.
export const taxCreditBaselines = {
  Alex: 989,
  Jordan: 1989,
  Patricia: 989,
  Sofia: 989,
};
export const baselinePeriod = "2026-10";

const categorySeries = {
  "Housing & Utilities": "SAH",
  "Food & Nutrition": "SAF11",
  "Employment & Adult Education": "SA0",
  "Essential Goods & Clothing": "SAA",
  "Childcare & Youth": "SEEB03",
  "Financial Literacy & Taxes": "SA0",
};
const priceSeries = {
  D002: "SAA",
  D004: "SAA",
  D005: "SS68023",
  D008: "SEHG01",
  D009: "SEED03",
  D010: "SEEE03",
  D011: "SETE",
  D012: "SEMC01",
  D013: "SEEB03",
  D014: "SA0",
  D015: "SETD03",
  D018: "SEHF02",
  D020: "SEMC01",
  D021: "SETD",
  D022: "SEMC02",
  D024: "SETG",
  D025: "SEEB03",
  D026: "SETC01",
  D027: "SEAE",
  D028: "SEHP",
  D029: "SEMC04",
  D030: "SEEE01",
  D031: "SETD02",
  D032: "SEHA",
  D033: "SEHK",
  D034: "SEHJ01",
  D035: "SAF11",
  D036: "SAF11",
  D037: "SETG",
  D038: "SEGD03",
  D039: "SA0",
  D040: "SAA",
  D041: "SEFV",
  D042: "SEEA",
  D043: "SS33032",
  D044: "SETG",
  D045: "SEAD",
  D046: "SAF11",
  D047: "SEGE",
  D048: "SEFV03",
  D049: "SS68021",
  D050: "SEGB",
  D051: "SERF03",
  D052: "SS02041",
  D053: "SEFF02",
  D054: "SA311",
  D055: "SA0",
  D056: "SERE01",
  D058: "SEHN01",
  D059: "SEFV",
  D060: "SAF11",
};
const revisedCents = {
  "D025-AGENCY": -12996,
  "D025-SHORT": -6498,
  "D034-FULL": -27999,
  "D037-TRANSIT": -500,
  "D044-TRANSIT": -500,
  "D038-FULL": -400,
  "D038-SMALL": -250,
  "D057-PASS": -2375,
  "D057-FARES": -1000,
};
const bills = {
  D006: { day: 6, amount: 1387, fee: 35, source: "rentcast" },
  D007: { day: 12, amount: 145, fee: 10, source: "eia" },
  D008: { day: 27, amount: 68, fee: 8 },
  D009: { day: 16, amount: 100, fee: 5 },
  D010: { day: 23, amount: 65, fee: 7 },
  D011: { day: 4, amount: 130, fee: 0 },
  D012: { day: 7, amount: 190, fee: 0 },
  D013: { day: 8, amount: 260, fee: 25 },
  D014: { day: 14, amount: 62, fee: 0 },
  D015: { day: 11, amount: 240, fee: 0 },
  D018: { day: 29, amount: 75, fee: 9 },
  D020: { day: 21, amount: 320, fee: 0 },
};

export function buildCatalog(library) {
  const bindings = {};
  const bind = (key, amount, series, source = "cpi") => {
    bindings[key] = {
      amount,
      series: `CUUR0000${series}`,
      source,
      baselinePeriod,
    };
    return amount;
  };
  const cards = library.cards.map((card) => {
    const series = priceSeries[card.key] ?? categorySeries[card.category];
    const bill = bills[card.key];
    const compiled = {
      key: card.key,
      title: card.title,
      category: card.category,
      engine: card.engine,
      intent: card.personaIntent === "CAR" ? "ALL" : card.personaIntent,
      description: card.situation,
      choices:
        card.engine === "ordinary"
          ? card.choices.map((choice) => {
              let amount =
                (revisedCents[choice.key] ?? choice.draftCents ?? 0) / 100;
              if (card.key === "D005")
                amount =
                  choice.key === "PAID"
                    ? taxCreditBaselines.Alex - 250
                    : choice.key === "CAC"
                      ? taxCreditBaselines.Alex
                      : 0;
              if (amount && card.key !== "D005")
                bind(
                  choice.key,
                  Math.abs(amount),
                  ["D021-TRANSIT", "D044-TRANSIT"].includes(choice.key)
                    ? "SA0"
                    : series,
                );
              return {
                key: choice.key,
                text: choice.text,
                response: choice.responseText,
                requires_cac: choice.requiresCac,
                amount,
                upfront_cost:
                  card.key === "D005" && choice.key === "PAID" ? 250 : 0,
              };
            })
          : [],
      facts: ["general", "cac"].flatMap((role) => {
        const fact = card[role === "general" ? "generalFact" : "cacFact"];
        if (!fact.text) return [];
        return [
          {
            role,
            text: fact.hasUnresolvedTokens
              ? fact.text.split(/(?<=[.!?])\s+/)[0]
              : fact.text,
            template: fact.text,
            semantic_key: fact.semanticKey,
            copy_kind: fact.hasUnresolvedTokens ? "context" : "fact",
            source_url: fact.sourceUrls[0] ?? "https://ourcac.org/",
            evidence: fact.evidenceNotes,
          },
        ];
      }),
    };
    if (bill) {
      compiled.bill = { ...bill };
      bind(`${card.key}:bill`, bill.amount, series, bill.source ?? "cpi");
      bind(`${card.key}:fee`, bill.fee, "SA0");
    }
    return compiled;
  });
  bind("clothing", 60, "SAA");
  bind("tax-fee", 250, "SS68023");
  for (const [name, amount] of Object.entries(taxCreditBaselines))
    bind(`tax:${name}`, amount, "SA0");
  return {
    schemaVersion: 1,
    startingBalances: { Alex: 1500 },
    refreshPolicy: "monthly-carry-forward-v4",
    rentZipCodes: ["30327", "30328", "30338", "30342", "30346", "30350"],
    revision: "facts-fixes-20261116",
    baselinePeriod,
    sourceHash: library.sourceHash,
    cards,
    bindings,
    rentHouseholds: {
      Alex: { bedrooms: 1, share: 0.5 },
      Sofia: { bedrooms: 2, share: 0.5 },
      Jordan: { bedrooms: 2, share: 1 },
      Patricia: { bedrooms: 1, share: 1 },
    },
    provisionalRents: {
      Alex: 693.5,
      Sofia: 868.5,
      Jordan: 1737,
      Patricia: 1387,
    },
    clothing: 60,
    taxFee: 250,
    taxRefund: 989,
    refunds: taxCreditBaselines,
    taxPolicy:
      "CPI-adjusted simulation credit, with a $1000 baseline child-household supplement for Jordan",
  };
}
```

### Simulation request construction and wages

Source: `supabase/functions/_shared/game-data.mjs:190`.

```
export async function refreshWages(request, jobs, env, now) {
  const wages = [];
  const freshness = {};
  const warnings = [];
  let series = [];
  const seriesId = (job, type) =>
    "OEUM" +
    job.area_code.padStart(7, "0") +
    "000000" +
    job.soc_code.replaceAll("-", "") +
    type;
  try {
    if (jobs.length) {
      const body = await request(endpoints.bls, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          seriesid: jobs.flatMap((job) => [
            seriesId(job, "08"),
            seriesId(job, "13"),
          ]),
          startyear: String(now.getUTCFullYear() - 4),
          endyear: String(now.getUTCFullYear()),
          ...(env.BLS_API_KEY ? { registrationkey: env.BLS_API_KEY } : {}),
        }),
      });
```

### Simulation CPI requests

Source: `supabase/functions/_shared/game-data.mjs:337`.

```
  const cpiIds = [
    ...new Set([
      "CUUR0000SA0",
      ...Object.values(result.bindings)
        .filter((b) => b.source === "cpi" && b.amount > 0)
        .map((b) => b.series),
      ...result.cards.flatMap((c) =>
        c.facts
          .filter(
            (f) => f.role === "general" && f.semantic_key.startsWith("cpi:"),
          )
          .map((f) => "CUUR0000" + f.semantic_key.split(":")[1]),
      ),
    ]),
  ];
  const blsRequest = attempt("bls", async () => {
    for (let offset = 0; offset < cpiIds.length; offset += 20) {
      const body = await request(endpoints.bls, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          seriesid: cpiIds.slice(offset, offset + 20),
          startyear: String(
            Math.min(
              Number(input.baselinePeriod.slice(0, 4)),
              now.getUTCFullYear() - 2,
            ),
          ),
          endyear: String(now.getUTCFullYear()),
          ...(env.BLS_API_KEY ? { registrationkey: env.BLS_API_KEY } : {}),
        }),
      });
      if (body.status !== "REQUEST_SUCCEEDED")
        throw new Error("BLS rejected request");
```

### Simulation RentCast requests

Source: `supabase/functions/_shared/game-data.mjs:378`.

```
    const failures = [];
    for (const zipCode of input.rentZipCodes) {
      try {
        let market = options.rentcastZipCache?.[zipCode];
        if (!market) {
          if (!env.RENTCAST_API_KEY) throw new Error("Set RENTCAST_API_KEY");
          if (options.rentcastAttemptedZips?.includes(zipCode))
            throw new Error(
              "Monthly request already used and no cached response available",
            );
          if ((await options.beforeRentcast?.(zipCode)) === false)
            throw new Error("Monthly request allowance is already used");
          const url = new URL(endpoints.rentcast);
          url.searchParams.set("zipCode", zipCode);
          url.searchParams.set("dataType", "Rental");
          const body = await request(url, {
            headers: { "X-Api-Key": env.RENTCAST_API_KEY },
          });
          market = rentcastMarket(body, zipCode);
          await options.saveRentcast?.(zipCode, market);
        }
        markets.push(
          rentcastMarket(
            { zipCode: market.zipCode, rentalData: market },
            zipCode,
```

### Simulation EIA requests

Source: `supabase/functions/_shared/game-data.mjs:411`.

```
  });
  const electricityRequest = attempt("electricity", async () => {
    if (!env.EIA_API_KEY) throw new Error("Set EIA_API_KEY");
    const url = new URL(endpoints.eia);
    for (const [key, value] of Object.entries({
      api_key: env.EIA_API_KEY,
      frequency: "monthly",
      "data[0]": "revenue",
      "data[1]": "customers",
      "facets[stateid][]": "GA",
      "facets[sectorid][]": "RES",
      "sort[0][column]": "period",
      "sort[0][direction]": "desc",
      length: "1",
    }))
      url.searchParams.set(key, value);
    const body = await request(url);
    const row = body.response?.data?.[0];
    return { amount: electricityBill(row ?? {}), period: row.period };
  });
  const censusRequest = attempt(
```

### Census fixed cells

Source: `supabase/functions/_shared/census-facts.mjs:1`.

```
// ACS detailed-table cells verified against the Census 2024 ACS five-year catalogue.
const cells = (table, numbers) =>
  numbers.map((n) => `${table}_${String(n).padStart(3, "0")}E`);
const binding = (table, numerator, denominator, subtract = []) => ({
  table,
  numerator: cells(table, numerator),
  denominator: cells(table, denominator),
  subtract: cells(table, subtract),
});
export const censusBindings = {
  D001: binding("B23025", [5], [3]),
  D003: binding("B23025", [7], [1]),
  D004: binding("B08303", [12, 13], [1]),
  D006: binding("B25070", [7, 8, 9, 10], [1], [11]),
  D020: binding(
    "B27001",
    [5, 8, 11, 14, 17, 20, 23, 26, 29, 33, 36, 39, 42, 45, 48, 51, 54, 57],
    [1],
  ),
  D028: binding("B25048", [3], [1]),
  D032: { ...binding("B25010", [3], []), average: true },
  D044: binding("B08201", [2], [1]),
  D055: binding("B17010", [2], [1]),
};
export const censusVariables = [
  ...new Set(
    Object.values(censusBindings)
      .flatMap((b) => [...b.numerator, ...b.denominator, ...b.subtract])
      .flatMap((v) => [v, v.replace(/E$/, "M")]),
  ),
];

```

### Census release/geography requests

Source: `supabase/functions/_shared/census-facts.mjs:91`.

```
export async function fetchCensusFacts(env, options = {}) {
  const now = options.now ?? new Date();
  const fetcher = options.fetcher ?? fetch;
  const key = env.CENSUS_API_KEY?.trim();
  const failures = [];
  // No other provider is called by this adapter.
  for (
    let year = now.getUTCFullYear() - 1;
    year >= now.getUTCFullYear() - 3;
    year--
  ) {
    try {
      let values = {};
      for (let offset = 0; offset < censusVariables.length; offset += 40) {
        const variables = censusVariables.slice(offset, offset + 40);
        const url = new URL(`https://api.census.gov/data/${year}/acs/acs5`);
        url.searchParams.set("get", ["NAME", ...variables].join(","));
        url.searchParams.set("for", "place:68516");
        url.searchParams.set("in", "state:13");
        if (key) url.searchParams.set("key", key);
        const response = await fetcher(url, {
          signal: AbortSignal.timeout(20000),
        });
        if (!response.ok) throw new Error("Census release unavailable");
        if (/(?:missing|invalid)_key/.test(response.url ?? ""))
```

### Explorer declared dataset and series inventory

Source references below are the exact migration lines that declare dataset, variable, series, geography or query identities; adapters validate and interpret these declarations. A source definition is not evidence of a successful retrieval.


`supabase/migrations/20261117160000_explorer_food_cpi_statistic.sql`

```text
26:   '{"provider": "fred", "series_id": "CUURA319SAF", "transform": "yoy_percent_change", "base_period": "1982-1984=100"}'::jsonb,
```

`supabase/migrations/20261117170000_explorer_electricity_statistic.sql`

```text
27:   '{"provider": "eia", "route": "electricity/retail-sales", "field": "price", "facets": {"stateid": "GA", "sectorid": "RES"}, "frequency": "monthly"}'::jsonb,
```

`supabase/migrations/20261117180000_explorer_census_statistics.sql`

```text
34:   '{"provider": "census", "dataset": "acs/acs5/subject", "variable": "S1701_C03_001E", "moe_variable": "S1701_C03_001M", "geography": {"for": "place:68516", "in": "state:13"}, "expected_name": "Sandy Springs city, Georgia", "expect": "percent"}'::jsonb,
49:   '{"provider": "census", "dataset": "acs/acs5/subject", "variable": "S1601_C02_003E", "moe_variable": "S1601_C02_003M", "geography": {"for": "place:68516", "in": "state:13"}, "expected_name": "Sandy Springs city, Georgia", "expect": "percent"}'::jsonb,
64:   '{"provider": "census", "dataset": "timeseries/poverty/saipe", "variable": "SAEPOVRT0_17_PT", "lower_variable": "SAEPOVRT0_17_LB90", "upper_variable": "SAEPOVRT0_17_UB90", "geography": {"for": "county:121", "in": "state:13"}, "expected_name": "Fulton County", "expect": "percent"}'::jsonb,
79:   '{"provider": "census", "dataset": "timeseries/poverty/saipe", "variable": "SAEPOVRT0_17_PT", "lower_variable": "SAEPOVRT0_17_LB90", "upper_variable": "SAEPOVRT0_17_UB90", "geography": {"for": "county:089", "in": "state:13"}, "expected_name": "DeKalb County", "expect": "percent"}'::jsonb,
```

`supabase/migrations/20261117190000_explorer_fulton_evictions_statistic.sql`

```text
31:   '{"provider": "socrata", "domain": "sharefulton.fultoncountyga.gov", "dataset_id": "cbu2-qs5w", "period_field": "month", "value_field": "filings"}'::jsonb,
```

`supabase/migrations/20261117200000_explorer_additional_statistics.sql`

```text
34:   '{"provider": "fred", "series_id": "ATLA013URN", "transform": "level"}'::jsonb,
48:   '{"provider": "fred", "series_id": "CUUR0000SAF11", "transform": "yoy_percent_change", "base_period": "1982-1984=100"}'::jsonb,
64:   '{"provider": "fred", "series_id": "PSAVERT", "transform": "level"}'::jsonb,
78:   '{"provider": "fred", "series_id": "DRCLACBS", "transform": "level", "frequency": "quarterly"}'::jsonb,
92:   '{"provider": "census", "dataset": "acs/acs5/subject", "variable": "S1701_C03_002E", "moe_variable": "S1701_C03_002M", "geography": {"for": "place:68516", "in": "state:13"}, "expected_name": "Sandy Springs city, Georgia", "expect": "percent"}'::jsonb,
106:   '{"provider": "census", "dataset": "acs/acs5/profile", "variable": "DP04_0141PE", "add_variables": ["DP04_0142PE"], "moe_variable": "DP04_0141PM", "add_moe_variables": ["DP04_0142PM"], "geography": {"for": "place:68516", "in": "state:13"}, "expected_name": "Sandy Springs city, Georgia", "expect": "percent"}'::jsonb,
```

`supabase/migrations/20261118130000_explorer_education_local_and_us_statistics.sql`

```text
49:   '{"provider": "census", "dataset": "acs/acs5/subject", "variable": "S2201_C04_001E", "moe_variable": "S2201_C04_001M", "geography": {"for": "place:68516", "in": "state:13"}, "expected_name": "Sandy Springs city, Georgia", "expect": "percent"}'::jsonb,
63:   '{"provider": "census", "dataset": "acs/acs5/subject", "variable": "S1501_C02_014E", "moe_variable": "S1501_C02_014M", "geography": {"for": "place:68516", "in": "state:13"}, "expected_name": "Sandy Springs city, Georgia", "expect": "percent"}'::jsonb,
77:   '{"provider": "census", "dataset": "acs/acs5/subject", "variable": "S2801_C02_011E", "moe_variable": "S2801_C02_011M", "geography": {"for": "place:68516", "in": "state:13"}, "expected_name": "Sandy Springs city, Georgia", "expect": "percent"}'::jsonb,
91:   '{"provider": "census", "dataset": "acs/acs5/subject", "variable": "S1601_C06_003E", "moe_variable": "S1601_C06_003M", "geography": {"for": "place:68516", "in": "state:13"}, "expected_name": "Sandy Springs city, Georgia", "expect": "percent"}'::jsonb,
106:   '{"provider": "census", "dataset": "acs/acs1/subject", "variable": "S1701_C03_001E", "moe_variable": "S1701_C03_001M", "geography": {"for": "us:1"}, "expected_name": "United States", "expect": "percent"}'::jsonb,
120:   '{"provider": "census", "dataset": "acs/acs1/subject", "variable": "S1701_C03_002E", "moe_variable": "S1701_C03_002M", "geography": {"for": "us:1"}, "expected_name": "United States", "expect": "percent"}'::jsonb,
134:   '{"provider": "census", "dataset": "acs/acs1/profile", "variable": "DP04_0141PE", "add_variables": ["DP04_0142PE"], "moe_variable": "DP04_0141PM", "add_moe_variables": ["DP04_0142PM"], "geography": {"for": "us:1"}, "expected_name": "United States", "expect": "percent"}'::jsonb,
151:   '{"provider": "fred", "series_id": "LNS14027659", "transform": "level"}'::jsonb,
165:   '{"provider": "fred", "series_id": "LNS14027660", "transform": "level"}'::jsonb,
179:   '{"provider": "fred", "series_id": "LNS14027662", "transform": "level"}'::jsonb,
193:   '{"provider": "fred", "series_id": "LEU0252916700Q", "transform": "level", "frequency": "quarterly"}'::jsonb,
207:   '{"provider": "fred", "series_id": "LEU0252917300Q", "transform": "level", "frequency": "quarterly"}'::jsonb,
221:   '{"provider": "fred", "series_id": "LEU0252918500Q", "transform": "level", "frequency": "quarterly"}'::jsonb,
235:   '{"provider": "fred", "series_id": "CUUR0000SEHF01", "transform": "yoy_percent_change", "base_period": "1982-1984=100"}'::jsonb,
```

### Explorer Census URL construction

`supabase/functions/_shared/explorer-census.mjs:82`

```
export function buildCensusUrl(ref, year, apiKey) {
  requireBinding(ref)
  const isAcs = ACS_DATASETS.has(ref.dataset)
  const fields = [
    ...new Set(
      [
        'NAME',
        ref.variable,
        ...(ref.add_variables ?? []),
        ref.moe_variable,
        ...(ref.add_moe_variables ?? []),
        ref.lower_variable,
        ref.upper_variable,
      ].filter(Boolean),
    ),
  ]
  const url = new URL(
    isAcs ? `${CENSUS_BASE_URL}/${year}/${ref.dataset}` : `${CENSUS_BASE_URL}/${ref.dataset}`,
  )
  url.searchParams.set('get', fields.join(','))
  url.searchParams.set('for', ref.geography.for)
  if (ref.geography.in) url.searchParams.set('in', ref.geography.in)
  if (!isAcs) url.searchParams.set('time', String(year))
  url.searchParams.set('key', apiKey)
  return url
}

```

### Explorer EIA URL construction

`supabase/functions/_shared/explorer-eia.mjs:30`

```
export function buildRetailPriceUrl({ stateId, sectorId, apiKey }) {
  if (!FACET.test(stateId ?? '') || !FACET.test(sectorId ?? '')) {
    throw new Error('EIA source_reference needs valid state and sector facets')
  }
  const url = new URL(EIA_RETAIL_SALES_URL)
  const params = {
    api_key: apiKey,
    frequency: 'monthly',
    'data[0]': 'price',
    'facets[stateid][]': stateId,
    'facets[sectorid][]': sectorId,
    'sort[0][column]': 'period',
    'sort[0][direction]': 'desc',
    length: String(ROW_LIMIT),
  }
  for (const [key, value] of Object.entries(params)) {
    url.searchParams.set(key, value)
  }
  return url
}

function monthLabel(period) {
  const [year, month] = period.split('-')
  return `${MONTHS[Number(month) - 1]} ${year}`
```

### Explorer FRED request

`supabase/functions/_shared/explorer-fred.mjs:146`

```
export async function fetchFredObservations({ seriesId, apiKey, fetchImpl }) {
  if (!apiKey) throw new Error('FRED_API_KEY is not configured')
  const params = new URLSearchParams({
    series_id: seriesId,
    api_key: apiKey,
    file_type: 'json',
    sort_order: 'desc',
    limit: String(OBSERVATION_LIMIT),
  })
  let response
  try {
    response = await fetchImpl(`${FRED_OBSERVATIONS_URL}?${params}`, {
      signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
    })
  } catch (error) {
    throw new Error(`FRED request failed: ${redact(error?.message ?? error, apiKey)}`)
  }
  if (!response.ok) {
    throw new Error(`FRED responded with HTTP ${response.status} for ${seriesId}`)
```

### Explorer Socrata request

`supabase/functions/_shared/explorer-socrata.mjs:38`

```

/** Request URL: the newest periods first, only the two fields needed. */
export function buildSocrataUrl(ref) {
  requireBinding(ref)
  const url = new URL(`https://${ref.domain}/resource/${ref.dataset_id}.json`)
  url.searchParams.set('$select', `${ref.period_field},${ref.value_field}`)
  url.searchParams.set('$order', `${ref.period_field} DESC`)
  url.searchParams.set('$limit', String(ROW_LIMIT))
  return url
}

function monthBounds(period) {
```

### Electricity units and calculation

`supabase/functions/_shared/game-data.mjs:78`

```
  if (
    row.stateid !== "GA" ||
    row.sectorid !== "RES" ||
    !/^\d{4}-\d{2}$/.test(row.period)
  )
    throw new Error("Wrong electricity population or period");
  if (row["revenue-units"] !== "million dollars")
    throw new Error("Unexpected EIA revenue units");
  if (!/customers/i.test(row["customers-units"] ?? ""))
    throw new Error("Unexpected EIA customer units");
  return money(
    (positive(row.revenue, "electricity revenue") * 1000000) /
      positive(row.customers, "electricity customers"),
  );
}
export function rentcastMarket(body, expectedZip) {
  if (body.zipCode !== expectedZip)
```

## Implications for future CMS integration

The existing library metadata classifies and filters content; it does not replace the hardcoded employment sequence. Main's publisher is a catalog rebuilder, not a complete relational copy. The proposed publisher connects supported source slots to field bundles and preserves a larger content graph, but its defects and missing manager-facing association operations remain unresolved. Managers controlling associations while adapters maintain observations is compatible with parts of that proposal, not a capability the current CMS already provides. Use these concrete limitations to decide the next integration changes; no new architecture or editorial requirements are prescribed here.
