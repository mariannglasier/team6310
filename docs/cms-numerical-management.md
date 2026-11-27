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

CPI uses the existing October 2026 baseline and latest available index, with the established all-items fallback. CPI has no general calendar-age cutoff. Staff can see the period actually used. Wage refresh also enforces an accepted-release floor. Baselines are displayed as explanation only. Fixed zero fees have no automatic calculation in the menu. Existing tax-related slots and guarded fixed-dollar choice copy stay outside the workflow. Neither the staff catalog nor the UI grants authority merely because a price matches a provider value.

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
