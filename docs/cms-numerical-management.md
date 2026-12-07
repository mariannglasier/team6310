# CMS numerical updater management

## Staff workflow

Open an unpublished draft and expand **Automatic updates** for a saved choice, job, or expense field. The **Automatic updates** tab lists connections in the edition and includes the interview clothing price when that row exists. Save pending content edits before changing a connection. Select a calculation, review its source and baseline, and confirm. The connection takes effect after draft publication. The published view provides read-only inspection.

A choice has independent controls for its signed balance effect and individual affordability threshold. The current choice-price calculations represent costs. Bill principal and late fee also have independent controls. Bill occurrences already created in individual and group games keep their original amounts. Median hourly wage can be connected for the job's saved occupation and area. Weekly gross income remains generated from wage and authored weekly hours. The clothing slot updates an existing edition price. Individual interviews use the edition price in the intended installer runtime. The captured group runtime uses a fixed $60 price.

Pause preserves both the amount and the saved connection. A changed manual value in an associated field creates an override. Saving the same value leaves ownership alone. Returning to an earlier amount keeps the override. Resume or reconfirm explicitly to clear the hold. A scenario's household assignment or relevant persona/job context changes can mark its connections as needing review. The review does not transfer a connection to another row. Draft recovery opens a copy of the latest publication. Inspect the previous draft for connection changes to reapply.

The field details show the saved value, latest accepted observation and operation when available, up to ten applied changes on the edition's lineage, and up to ten connection events for the selected edition. An accepted observation can leave the value unchanged. Missing observations or a changed definition can leave a field held. Saved provider warnings include CPI fallback or unavailability where present. Failed refreshes that never record a numerical operation may have no field history entry.

## Calculation selection

The server builds the menu from the committed worker catalog. The browser sends a calculation selection key and the saved destination. The server resolves the pinned definition and validates it before delegating to the existing staff confirmation RPC. It does not receive a formula, baseline, provider credential, or tax approval from the browser.

| Field | Calculation menu |
| --- | --- |
| Choice balance effect | Existing positive, indexed ordinary choice-price slots, as signed costs |
| Choice upfront cost | Existing indexed ordinary choice-price slots, as positive thresholds |
| Median hourly wage | BLS occupational wage for the saved SOC and metropolitan area |
| Expense amount | Existing indexed bill slots, EIA Georgia residential electricity, and the four configured RentCast allocations |
| Late fee | Existing positive, individually selectable indexed-fee slots |
| Interview clothing | Existing CPI apparel slot |

CPI uses the existing October 2026 baseline and latest available index, and keeps the saved value when the selected series is unavailable. CPI has no general calendar-age cutoff. Staff can see the period actually used. Wage refresh also enforces an accepted-release floor. Baselines are displayed as explanation only. Save current amounts separately from CPI connections. The Editor can save an existing draft interview clothing row through the staff-only clothing price operation. A changed amount creates the usual sticky manual override until staff explicitly resume. Disabling CPI pauses its association and keeps the saved amount. Fixed zero fees have no automatic calculation in the menu. Tax-related slots stay outside the ordinary staff menu. Choice titles and response text do not affect numerical connection eligibility. Neither the staff catalog nor the UI grants authority merely because a price matches a provider value.

The additive staff migration introduces `cms_numerical_field`, `cms_set_numerical_connection`, and `cms_fact_observation_preview`. It uses the existing listing, confirmation, workspace revisions, audit events, and history tables. The existing worker treats every non-confirmed state as held, so the pause state requires no worker rewrite. The catalog consistency command is `node tools/render_staff_calculations.mjs --check`. A future change to supported calculations should carry a new reviewed SQL revision alongside the worker changes.

## Scenario fact evidence

The former full-catalog worker rendered general facts with BLS CPI, Census ACS, and EIA observations. The current scheduled publisher leaves every authored fact field intact. The old renderers remain in the historical full-catalog path and its tests.

- CPI used the latest available same-month year-over-year pair and formatted the direction and absolute percentage to one decimal place. The compiled catalog mapped D002 apparel (`SAA`), D008 water (`SEHG01`), D009 wireless (`SEED03`), D015 vehicle repair (`SETD03`), D026 tires (`SETC01`), D029 other medical professionals (`SEMC04`), D034 bedroom furniture (`SEHJ01`), D035 food at home (`SAF11`), D042 educational books and supplies (`SEEA`), D043 stationery (`SS33032`), D047 miscellaneous personal goods (`SEGE`), D050 personal care (`SEGB`), D053 uncooked poultry other than chicken (`SEFF02`), D054 clothing other than footwear (`SA311`), D056 toys (`SERE01`), and D058 household cleaning products (`SEHN01`). Missing pairs carried prior eligible rendering or left contextual copy.
- ACS used Sandy Springs five-year releases for D001 unemployment and D003 labor-force participation (`B23025`), D004 long commute (`B08303`), D006 rent burden (`B25070`), D020 uninsured (`B27001`), D028 plumbing (`B25048`), D032 renter household size (`B25010`), D044 vehicle availability (`B08201`), and D055 family poverty (`B17010`). Percentages used one decimal place and household size used two. The adapter attached the release URL, period, table/cells, numerator and denominator where applicable. Older or missing releases could carry forward prior copy and evidence.
- EIA D007 divided Georgia residential revenue in millions of dollars, converted to dollars, by residential customer count. The text included the month and a two-decimal monthly bill. When EIA was unavailable the renderer used prior eligible copy when available or retained context.
- The old SQL wrote rendered copy, kind, citation, verification and generated library evidence. The original insert did not set the separate `reporting_period` field. Evidence in the provider payload and evidence in the published fact row were separate.

The new **Preview source evidence** control uses the saved fact's existing approved semantic mapping. It shows the fact from the draft's published base, current draft wording, the compatible retained observation, geography, unit, period, citation, and evidence. It can report when the fact has no mapped observation or when compatible data is unavailable. It writes no fact data. Staff can still use the existing manual editor. That editor retains saved evidence and can change display text, citation, reporting period, copy kind, and eligibility under its existing rules.

A template authoring and apply workflow remains separate. It needs persistent fact-level template identity, typed placeholder validation, and a revision-checked staff save that writes approved rendered copy and selected evidence together. The existing fact save rejects evidence input and unresolved placeholders in rendered text. This release does not use that save contract to approximate atomic evidence updates.

## Verification and release boundary

Use the owned native harness with `--case numerical_staff_management` to exercise the additional staff API. Run this case in its own disposable cluster because it deliberately publishes real connections. Running it before the fixed-price gameplay fixtures lets their later worker run refresh those connections and changes the fixture totals. Run the regular native regression sequence separately and run the frontend checks with Node 24. The existing installer artifact and gate are outside this change. The new staff migration is supplied separately and must be incorporated into a future authorized release before deploying this frontend against an installed environment.

### November 26, 2026 verification

- The separate staff-management native run passed in PostgreSQL 17.11 with real Auth and PostgREST. It covered allowed and denied staff RPCs, field compatibility, independent destinations, pause and resume, sticky overrides, revision conflicts, missing and ambiguous destinations, metropolitan wage eligibility, definition drift, missing/no-op/changed observations, publication preservation, and read-only ACS, CPI, and EIA previews.
- The regular native regression sequence passed in a fresh cluster. An earlier run hit the existing concurrent-retry lock timeout. The clean retry passed concurrent publication, rollback and recovery, the offline-provider worker, both Day 30 paths, and historical run and bill preservation.
- Frontend formatting, lint, type checking and production build passed. Vitest reported 778 passed and two skipped. Vite emitted a bundle-size warning.
- The provider and calculation suite reported 34 passing tests. The catalog consistency check, captured group-runtime fixture check, and `git diff --check` passed.

No installer was run. No existing database, worker deployment, production schedule, or historical verification artifact was changed.

## November 27 manual-review findings and revised navigation

In **Automatic updates**, open a category, an object, then the field to edit. Choices are ordered by scenario and choice. Scheduled expenses are ordered by persona and expense. The dots show each field independently. A gray outline means the field is staff managed. Green means connected. Yellow means paused or overridden. Red means review is required or the field is unavailable. The overview includes eligible fields without a connection. Choices that cannot be connected remain visible with their reason. Fact evidence remains in the scenario editor.

### Choice eligibility and tax

The Day 5 choices `Gain $25.00` and `Spend $15.00` have the same numeric columns as other choices. The restriction comes from the saved choice and response text, which contain literal dollar amounts. The rule detects a dollar sign followed by optional whitespace and a digit. A numeric field value alone does not trigger it. `No financial change` and `r133r` have no such wording and each returns 59 calculation options per field. The saved rules gave the same results on the published edition and its draft copies. Review wording in both text fields before using a numerical association.

Tax automation refers to the existing indexed tax-credit, preparation-fee, and net refund calculations. They can affect the signed balance change and, in the paid preparation choice, the upfront amount. The paid choice requires compatible, separately authorized refund-minus-fee and preparation-fee calculations. Existing response text can promise an exact amount. Project policy requires separately approved wording and copy review before tax connections become available. The backend already isolates draft associations by edition. A future tax preview could use that isolation, with a publication blocker for unresolved copy or an incomplete pair. A draft preview alone would not justify enabling tax writes.

### Saved amounts and pause

**Saved value** is the authoritative amount for the draft. With a manual override, the panel calls it **Retained manual value**. CPI baseline is a calculation input, not a bill or a current quote. A recorded calculation is a provider-derived result associated with the selected source, when one exists. An applied value shows a historical before-and-after change. Fixture amounts are explicitly simulated. RentCast uses its selected household allocation and local market observations, so it has no CPI baseline. The bill principal and late fee are independently saved. Existing incurred bills use their own edition-pinned snapshots.

For Bills Alex's Local rent in the review draft, the saved principal was $691.00 and the independently saved late fee was $5.00 at inspection. The latest source had no accepted result. The $690.00 in applied history came from the simulated earlier RentCast fixture. The history follows the field even after its calculation is changed.

Pause affects only the field on the selected draft. Unpause and Resume clear the hold after confirmation and keep the saved amount. The existing worker reads the published head and never projects into an arbitrary staff draft. Immediate draft resynchronization still needs an explicit staff operation that resolves a current trusted result for the exact definition and context, rejects missing, stale, or simulated values, and applies it under the draft's revision and audit rules. Reapplying the last stored sample would not establish any of those guarantees. Manual overrides remain sticky until staff explicitly clear them.

### Audit and job wages

Connection audit entries come from the persistent, field-and-edition scoped `cms_private.association_events` table. The trigger records actual timestamps, the authenticated account ID, and before/after state. It can record several changes from one save when multiple associations or several properties change. Copying connections into a staff draft may also write audit events. Refresh maintenance has its own operation, observation and effect records. The former Last refresh line showed an operation associated with the edition lineage, including simulated operations. The revised panel preserves source warnings and applied history without repeating that line.

The reviewed account is `cac-admin@local.test`. That identifies the credential used. It does not identify the human operator. The initial connection rows and some wage transitions came from the local fixture setup and prior automated browser checks, which used that account. Four Local rent audit entries at 18:13–18:14 UTC recorded source and definition changes with status staying Connected. The prior UI displayed only the resulting status. The revised audit labels those as calculation changes and displays the timestamp and account.

The former BLS job-only staging workflow is retired. Its diagnostic adapter is read-only and its historical staging path is exercised only by fixtures. Imported wage year, citation, and last sync remain job metadata. The current automatic wage path uses the same edition-scoped association and publication flow as the other supported fields. It writes the saved median hourly wage in a new edition. PostgreSQL derives weekly gross from wage and authored hours. There is no second active publisher competing for the wage in the checked local environment.

The overview previously listed each connected field as its own row, so the grocery choice appeared twice. Those were its separate balance change and upfront cost associations. The new overview groups by edition object identity and retains both fields, including separate objects with the same label.

## Wage evidence in Jobs and Automatic updates

Opening a saved job now opens the same hourly-wage panel used by **Automatic updates**. The job form shows the job settings and derived weekly gross. The shared panel shows the saved wage alongside any source observation, calculated result, and applied history. The general BLS URL, reference year, review timestamp, and imported sync date remain authored or imported metadata in the form. They do not identify the observation supporting an automatically published value. The legacy job-only BLS staging command still rejects writes and its store remains read-only.

A wage association captures the saved SOC code and metropolitan area code, plus the job context at confirmation. Changing SOC, area code, or geographic level holds the connection for review. A manual wage edit creates an override. Changing hours changes generated weekly gross without replacing the wage source. The panel compares the saved job with the last confirmed context and shows which codes or geography changed when that comparison is available. It keeps the hold until staff explicitly reconfirm a supported metro/SOC setup. A state-level job has no supported metropolitan calculation. Selection checks the saved code formats and wage. A refresh checks whether BLS can supply a valid wage for the saved occupation and area. Reconfirming updates the draft connection and keeps its saved wage.

### How a wage reaches an edition

1. The maintenance worker reads the published head with `numerical_refresh_state` and loads its jobs. `refreshWages` constructs BLS OEWS metropolitan series from the seven-character padded area code, the SOC code, and the series suffix for hourly median (`08`) or annual median (`13`).
2. The adapter looks at the newest annual reporting year (`A01`) in the returned batch. It prefers the hourly median and otherwise divides the annual median by 2,080. It checks the authored wage-year floor and the accepted observation floor from the edition lineage. An unsupported, unavailable, or invalid observation retains the existing wage.
3. `maintenancePayload` matches a current result to the confirmed association's SOC and area. The worker saves provider output through `record_provider_observation`. The protected publisher records the signed-cent result and source provenance in `numerical_observations` and its operation receipt in `numerical_operations`. A change is written to the new edition and recorded in `numerical_effects`. An unchanged result can be recorded without creating another edition. PostgreSQL derives weekly gross by multiplying the saved hourly wage by authored hours.
4. The CMS staff read model matches the current connection to its accepted record and keeps the latest calculation, saved amount, and applied history distinct. Older wage records may have a year, codes, and a series reference but lack the original wage input. The previous adapter used the hourly series reference for both calculation paths, so historical links with missing input are labeled as unconfirmed. Future worker output records the exact hourly or annual input and the matching series in the existing provenance JSON. There is no retrospective backfill.

CPI shows the index value and baseline index when both were retained. New records identify the actual series used, including the all-items fallback. RentCast shows the retained weighted market input and listing coverage where present. EIA shows the reported monthly bill calculation rather than inventing underlying revenue or customer figures. Provider warnings and connection audit remain available.

The manual-review draft has a simulated wage history and no genuine accepted BLS observations. For example, **Local office job** uses area 12060 and needs review because the SOC changed from `00-0003` to `43-4051`. **Local first job** has a saved wage of $18.50 and derived weekly gross of $740.00 for 40 hours. Its simulated calculation is explicitly distinguished from a BLS observation. **Local fallback job** retains a $19.00 manually saved wage. These are local test values.

The overview still has four expandable levels and the existing categories. An ineligible field without an association is hidden there. A previously connected field that now needs review, or has a missing destination, stays visible for staff to investigate. Eligibility continues to be enforced by the same backend guard, and the individual editors can still explain why an ineligible field has no calculation.


### Numerical calculation modes

CPI price adjustments use the calculation's fixed dollar baseline and compare the selected index at its baseline month and latest available month. A direct provider connection uses the provider-derived wage, rent, or electricity amount. Editing the current draft price does not change a CPI definition's baseline. One edition, destination, and field may have one association. Changing the calculation replaces its definition in the same draft association. Existing title and response text is preserved.

The numerical destination eligibility migration changes the publisher and staff RPC definitions, so the original installation-time verifier may report intentional definition drift after this follow-up migration. The active publication runtime pin is updated for the replacement publisher. Historical receipts and the gated foundation remain unchanged.

### Explicit pause and General CPI verification

The forward migration `20261203000200_numerical_explicit_pause.sql` converts confirmed manual overrides into paused connections. Connections already held for a missing destination or changed context stay held. The database rejects manual changes to active fields. Paused fields can be saved without creating an override, and a maintenance publication can still apply its authorized update.

`supabase/tests/general-cpi-publication.sql` is a rollback-only PostgreSQL rehearsal for an owned, disposable clone with the General CPI and explicit-pause migrations. The database must have the `cac.fixture_id=general-cpi` server setting and a publishable local edition with an active staff fixture. It records deterministic CPI readings through the maintenance RPC, then checks first-read anchoring, publication, retries, stale refresh rejection, and both kinds of resume. It uses fixture JWT claims inside SQL and makes no provider requests.

### Version 2 numerical publication

The worker uses the configuration fingerprint returned by the database with `cms-numerical-v2`. Publication checks the fingerprint and both publication heads under the publication lock. A changed edition keeps a compact receipt on its workspace, keyed by the refresh request ID. An unchanged refresh creates neither an edition nor a publication operation or calculated observation row. The worker can still advance pending CPI anchors and accepted wage reporting floors.

The `20261203000300_numerical_publication_fingerprint.sql` upgrade follows the explicit-pause migration. The worker can negotiate with either installed database contract, while the upgraded publisher requires v2. Deploy the compatible worker together with the database upgrade. Changed-publication and provider evidence remain available to their existing readers until those readers move to the current-state model.

### Cache-backed evidence and history retirement

The December 4 forward migrations switch the shared connection editor and fact evidence preview to the latest-observation cache. Wage evidence retains the original source input and citation when the adapter recorded them. CPI fact previews retain a complete year-over-year pair. The migration replays usable retained provider inputs into the cache and excludes fixture observations. A test database upgraded through these migrations will no longer display simulated operation history as source evidence.

The follow-up migration keeps each wage connection's accepted reporting floor, then removes the association audit, provider envelopes, numerical observations, effects, and operation history from the live storage path. The publisher verifies expected graph differences directly from the transaction's authorized changes. A resulting edition still carries its compact retry receipt. The original installation artifacts and historical verification fixtures document the preceding contract.

The disposable General CPI rehearsal now runs after both December 4 migrations. It verifies CPI anchoring and publication, stale refresh rejection, exact retries, wage floor retention, source evidence, and fact previews with no numerical history tables.

### Draft copy and configuration storage

The December 4 cleanup removes `choice_order`, `association_revisions`, and `lineage`. The draft editor reads choices in the same ID order as gameplay. Staff mutations still compare the expected workspace revision, and the v2 worker uses the published connection fingerprint.

Edition copying uses a temporary mapping for IDs and relationships. Unpublished workspaces retain only the immediate scenario pointers used by the fact preview. Deleting a scenario removes its pointer, and publication clears those pointers. The disposable rehearsal covers copying, the published fact comparison, and protected draft deletion after the old tables are removed.

### Draft-save recovery

The final December 4 migration removes the draft mutation receipt table. Draft saves and deletes still lock the workspace and check the expected revision. If a save succeeded before its reply was lost, submitting the old revision again fails before a second change can commit. Staff can reload the draft, and the job and persona editors offer **Check save** to read the current revision before attempting any resubmission. Draft creation and publication still use their own request identities.

### End-to-end General CPI rehearsal

Chromium verified staff sign-in, General CPI selection, the amount lock, pause, the save-before-unpause warning, and draft publication. The wrench and selector were also checked at 390 px. The disposable clone used the repository definitions for the legacy refresh bookkeeping objects that the local review snapshot lacked.

The actual refresh handler used mocked BLS readings through local PostgREST. The first reading anchored a $60 choice cost at index 100 without publishing an edition. Index 105 published a $63 cost. A deliberately lost success response recovered the same publication without another provider read. The rehearsal compared the prior edition's choices and prices, existing playthroughs and expenses, and group sessions before and after the run. It also checked that the retired tables remained absent.

### Removing a connection

Use **Remove connection** in the wrench panel or Automatic Updates and confirm. The draft keeps the saved amount and removes just that field's association. Publishing the draft stops automatic updates for that field in the resulting edition. Use **Pause** to keep the calculation attached for later resumption. Selecting a calculation after removal creates a new connection, and General CPI uses a new anchor.

### Existing calculation compatibility rehearsal

In a disposable copy of the local review database, staff confirmed the existing `D040-BUY` apparel CPI and occupational wage connections through PostgREST and published the draft. The real refresh handler then used deterministic BLS responses. Apparel CPI series `CUUR0000SAA` moved from 100 to 105 and produced a signed choice effect of −$63 from the catalog's $60 baseline. The wage observation produced $27 per hour. Authored hours were preserved and weekly gross was derived from the new wage. The staff read model returned the calculated choice value and the wage's original amount and series reference.

Repeating the readings in a fresh refresh window created no edition. Removing the selected apparel series from the next response held the saved price even with an all-items reading present. The earlier edition's checked values and existing gameplay records were preserved. This rehearsal used local services and mocked BLS responses.

### Reusable CPI series

The connection editor offers 16 predefined, unadjusted U.S. city average CPI series. **(SA0) General Item Adjustment** keeps the original General CPI key and existing anchors. Tuition uses `CUUR0000SEEB`, and the Services option uses `CUUR0000SAS`. Each connection uses the saved amount and the reading for its own selected series. Changing series sets a new anchor from the saved amount. A missing selected series leaves the value in place.

Existing fixed-baseline CPI connections retain their definitions and can still pause, resume, or be removed. A field that has never used one of these calculations, or has replaced or removed it in the current draft, cannot select it as a new connection. Keep the legacy worker catalog entries for refresh compatibility. Release `20261204040600_general_cpi_series.sql` with the updated worker so newly selected series are requested and validated against their own readings.

### Choice backfill and popup balance changes

The Popup Events editor uses the balance-change wrench on saved events. It offers the same reusable CPI series as scenario choices. Save the amount before connecting it. The number stays in place on connection. The anchor records the signed amount and the latest cached index for the selected series. If the cache has no reading, the first compatible reading establishes the index and keeps the amount unchanged. Later refreshes calculate **anchor amount × latest index ÷ anchor index**, rounded to cents. A move from 100 to 105 changes −$32.00 to −$33.60. Each calculation starts from the fixed anchor. The published edition supplies the amount used when a popup fires, and existing runs continue to use their pinned edition. To change an active amount, pause the connection, save the amount, then resume to establish a new baseline.

Individual and group popups display the exact CMS description, including any amounts written in it. A separate sentence shows the saved signed balance change from the run's edition when that amount is nonzero.

Run `tools/connect-popup-event-cpi.sql` with the same draft, revision, and staff arguments below to preview the original CMS text, proposed price-free text, rendered popups, and CPI selection for every event. Apply mode saves the text and CPI connections in one transaction. It keeps valid existing selections, then uses a matched category or defaults to All Items CPI (SA0). An optional `-v selections='{"POPUP_UUID":"general-cpi-SAM"}'` overrides the selection. If the preview flags a price that could not be removed safely, provide the exact edited description using `-v descriptions='{"POPUP_UUID":"Your revised description."}'`. Apply mode requires all flagged prices to be resolved before saving.

On Windows, `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tools\save-hosted-popup-cpi-draft.ps1` runs the hosted CMS workflow from the repository root. It reads the frontend's public configuration, prompts for CAC staff credentials, and creates a draft from the latest published edition. Review proposed text at the prompts and type `SAVE` to write the changes. Use `-DraftId` with the printed UUID to resume a draft after interruption. The script uses revision-checked CMS calls and verifies the saved draft. Publication remains a CMS action.

The operator script `tools/connect-scenario-choice-cpi.sql` previews saved scenario choice amounts in a specific draft. Its mapping uses library keys and, for mixed purchases, explicit choice text. It keeps existing reusable CPI selections and defaults unmatched prices to All Items CPI (SA0). The preview flags hard-coded amounts in choice or response copy. Those words stay as authored as numeric values move. Text-only prices with a zero saved amount start from zero.

Run with a database operator connection and the UUID of an active staff user. The draft revision comes from the CMS draft workspace. The default invocation rolls back after reporting the plan.

```sh
psql -X -v draft_id="DRAFT_UUID" -v revision="DRAFT_REVISION" -v staff_id="STAFF_UUID" -f tools/connect-scenario-choice-cpi.sql
```

Add `-v apply=true` to connect all eligible fields in that draft. Both scripts check the revision, use the same confirmation RPC as the wrench, activate paused CPI connections, replace older calculation types with a reusable CPI selection, and roll back if a save fails or a stored amount changes. Publish the draft through the CMS to put the connections into use for new runs.

### Scenario fact text connections

Use the wrench in a scenario fact to select CAC, CPI, ACS, or EIA and write a template using that source's listed keywords. The Semantic key is visible and read-only. **Preview resolved text** uses the latest available result for the selected configuration and requests provider data on a cache miss. CAC previews read the selected registry entry. For CPI, use a complete U.S. city average unadjusted series ID. The CPI percentage is the absolute change and the direction shows whether the rounded result is higher, lower, or unchanged.

ACS presets supply the table and cell numbers. The denominator is the sum of its cells minus the sum of the exclusion cells. The published-average mode reads one estimate cell. Both modes use ACS five-year data for the connection's selected State and Place. The editor loads the choices from Census through the fact preview service and defaults to Sandy Springs, Georgia. Applying a calculation preset keeps the selected place. The source evidence identifies the returned geography, and the observation cache keeps different places separate. Apply `20261205000100_acs_fact_geography.sql` and use the updated preview and refresh functions to enable geography selection and resolution. Write literal percent and dollar signs next to the corresponding keywords where appropriate.

Save the source and template with the draft. Staff publication requires a usable reading and saves its resolved text, citation, period, and evidence. When numerical changes create an automatic edition, the same renderer updates connected facts and retains the previous resolved data when a reading is unavailable. To restore manual text editing, disconnect the fact in the draft.

The schema change and the two Edge Function updates are required for a full installation. Apply the fact connection migration after the General CPI series migration, and deploy `preview-scenario-fact` and the updated `refresh-game-data`. The preview checks staff access before fetching provider data. The rollback-only publication rehearsal covers both publication paths and checks that prior displayed text is preserved.

### Popup events and numerical publication

Main's popup event migration runs before the branch migrations that retire numerical history, choice order, persistent copy mappings, and draft receipts. The unreleased cleanup migrations were moved to the 20261204040100–20261204040600 range to preserve that order in a fresh migration replay. When copying an edition, the popup remapper uses the same temporary mapping as the numerical associations to resolve its choice or bill trigger in the destination edition. Popup saves use the locked draft revision. A retry with the old revision requires reloading the draft.

The combined sequence was rehearsed in disposable copies of the earlier local review backup, after applying its missing repository group prerequisites. Both chronological order and popup migrations applied before the numerical changes passed the publication regression. It exercises popup creation, stale popup-save rejection, trigger remapping through staff copy and automatic publication, fact rendering, and the ACS geography cache. The local review database previously received the unreleased numerical migrations manually. It needs a separately rehearsed upgrade path before applying the merged sequence there.
