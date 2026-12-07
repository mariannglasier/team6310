# Explore Data page — phase 1 notes

Staff and developer reference for the public Explore Data page (`/data`). The player-facing behavior is specified in `design/ui-spec.md` section 9A.

## Status

- Implemented: the UI in `frontend/src/pages/public/data/` (six topic scenes on a topic path, one object per published figure, Sandy Springs / Dunwoody split popups), the `/data` route, and tests (`cacFacts.test.ts`, `explorerService.test.ts`, `sceneHotspots.test.ts`, `DataExplorerPage.test.tsx`, `e2e/data-explorer.spec.ts`).
- **Where facts come from (decided November 18, 2026; CAC source changed December 6, 2026).** The page shows exactly two kinds of facts and nothing else: CAC's own yearly outcome totals, read from the newest published content edition (the CAC facts staff publish in the CMS), and published statistics read from official APIs through the database. No fact is hand-entered. A figure with no API behind it is not shown (see "Facts with no API yet").
- The page reads published statistics through the two public RPCs only (`get_explorer_categories`, `get_explorer_category_statistics`). Statistics need no staff approval: the monthly refresh publishes each value automatically (see the catalog). Until a statistic has a published value, it has no object in the scene. As of November 18, 2026 all 27 defined statistics are published on the hosted project; the page code that shows them is not yet released.
- The sample grocery prices and clothing rail used before December 7, 2026 were illustrative and never fed the simulation. The current scenes do not draw a figure that is not published.

## CAC outcome facts

Since December 6, 2026 the CAC figures come from the same CAC facts the simulation is published with. The bundled `frontend/src/data/cac-outcomes.csv` and its loader were removed. The page calls `public.get_published_cac_facts()` (migration `20261206090000_public_cac_facts.sql`) once, through `loadPublishedCacFacts` in `explorerService.ts`, and shows the newest year of each statistic. Staff change a figure in a CMS draft's CAC facts tab; it appears on this page when that draft is published (after at most the 5-minute explorer cache). See [CMS CAC facts](cms-cac-facts.md#explore-data). Rules:

- The service validates every row (key format, title, whole-number year, non-negative number, unit `Number`, `Dollars` or `Pounds`). A malformed response or a failed request shows "CAC outcomes could not be loaded right now." with Retry in the CAC panel; the scene, controls and community data keep working, and the CAC lines inside scenes are left out. It never shows partial or guessed data.
- `cacFacts.ts` chooses which statistics each topic shows, by `service_key/fact_key`, and the wording after the figure. The wording is a literal reading of the workbook row and needs CAC confirmation. A statistic missing from the published edition is left out.
- Not used because the workbook does not make the meaning clear: Coats for Kids (goal or actual), Canopy Thrift sales (+taxes), the volunteer figures, and VITA "tax returns" (503) beside "federal returns prepared" (590). The workbook states no geography or fiscal-year definition, so cards say "CAC clients" and the year.

| Topic | CAC statistics shown (`service_key`) |
| --- | --- |
| Housing | Evictions prevented (`eviction_prevention`), individuals who remained housed (`homelessness_prevention`), financial assistance amount paid (`financial_assistance`) |
| Food | Mini-Market households, visits, pounds of food provided, meals provided (`mini_market`) |
| Employment | Adult education students (`adult_education`), ESOL (`esol`), computer classes (`computer_classes`), job placements and people helped (`career_services`), Empowerment Center event participants (`empowerment_center`) |
| Clothing | Canopy Thrift households, individuals, client credits (`canopy_thrift`) |
| Youth | Meals for Kids, Tools for School and Teacher's Closet children; Hope for the Holidays individuals |
| Finances | VITA federal returns prepared, federal refunds, total tax credits, earned income credits (`vita`) |

The Food, Youth, Finances and Employment scenes' CAC impact lines read the Mini-Market households, Meals for Kids, VITA federal returns, and ESOL and computer class statistics.

## Facts with no API yet

These figures were on the earlier hand-entered page and were removed because no API backs them. They return only as API-backed statistics. Some were replaced on November 18, 2026 (see the right-hand column).

| Former fact | Why it is removed | What could replace it |
| --- | --- | --- |
| U.S. cost-burdened renters (JCHS) | JCHS publishes reports and files, no API | The Sandy Springs renter cost burden (ACS, built) covers the Housing windows. Replaced November 18, 2026 by `us_renter_cost_burden` (ACS 1-year, whole U.S.) |
| Energy-insecure households (EIA RECS) | RECS is a survey file, not in the EIA API | None found. The Housing Utilities view is unmarked until an energy-cost share exists |
| Food-insecure households (USDA ERS) | ERS publishes downloads, no API | None found |
| "1 in 6 children may face hunger" (Atlanta Community Food Bank) | Report figure, no API, no stated year | None found. The Youth bus now marks riders from the published Sandy Springs child poverty share |
| Earnings and unemployment by education (BLS Education Pays) | The published page has no API | BLS and FRED expose the underlying series (for example FRED `LNS14027659`, `LNS14027660`, `LNS14027689`, `LNS14027662` unemployment by education (monthly, seasonally adjusted, latest October 2026); FRED `LEU0252916700Q`, `LEU0252917300Q` and `LEU0252918500Q` median usual weekly earnings (less than high school, high school graduates, bachelor's and higher)). Replaced November 18, 2026 by `us_unemployment_*` and `us_weekly_earnings_*` (three education levels each; "some college" is not defined) |
| U.S. poverty rate and U.S. child poverty (Census report) | Hand-entered | Replaced November 18, 2026 by `us_poverty_rate` and `us_child_poverty_rate` (ACS 1-year, whole U.S.) |
| 37% cannot cover a $400 emergency (Federal Reserve SHED) | SHED is a downloadable survey, no API | None found; FINRA NFCS is a CSV, not an API |
| $67,000 VITA income limit; EITC non-claim rate (IRS) | IRS web pages, no API | None found |
| Derived Sandy Springs child estimate (1,600-2,000) | Hand-derived | Superseded by the published ACS share |

## Illustrative content (not source data)

The November 18 scenes used a sample grocery basket, a clothing rail, relit windows, and an equalized school bus as pictures of support. Those pictures were removed on December 7, 2026. A scene object is drawn only for a published figure. The jar filling and the car arriving show how many objects have been opened, not the size of a statistic.

## Scenes and the published statistics they use

Updated December 7, 2026. Each published statistic or CAC outcome is an object in its category scene (`sceneHotspots.ts`). A blue circle opens a community figure. A red circle labeled CAC opens a CAC impact figure. Topic headers keep a short scene headline and atmospheric line beside a compact legend ("Community" and "CAC impact"); long category titles are not shown above the scene. After the visitor confirms the popup, the circle turns green and shows a check. Sandy Springs and Dunwoody twins share one popup, one half each. A popup shows the value, the period it covers (the published period label with margin-of-error, interval and "estimate" wording removed, by `popupPeriod` in `explorerStatistics.ts`), the description, and the source. The stored context note and calculation note stay in the published data but are not shown. A place that is not published is left out of that popup, and a figure that is not published has no object.

- Housing: a neighborhood. Houses open renter cost burden (Sandy Springs and Dunwoody together, the United States on its own), Fulton eviction filings, Georgia electricity price, U.S. electricity price change, and the three Housing CAC outcomes. When every house on screen has been opened, a car drives into the neighborhood.
- Food: grocery shelves and a cart. Items open SNAP (Sandy Springs and Dunwoody), the Atlanta food and beverage price change, the U.S. grocery price change, and the four Mini-Market outcomes. Confirming the popup is labeled "Add to cart".
- Employment: an office with a desktop monitor showing a "To-do list" header, a done count, and a grid of clipboard documents. A woman works on a laptop at her desk beside it, drawn as SVG (`OfficeDesk.tsx`) so it can react. Each document is a task named for its statistic. Opening one and choosing Done gives it a green check and strikes through its name. On narrow screens the desk is hidden and the documents wrap into four columns. Documents open limited English and no computer (each a Sandy Springs / Dunwoody pair), local and U.S. poverty, Atlanta and U.S. unemployment, one weekly-pay-by-education comparison that captions the pay gap, and six CAC outcomes (adult education, ESOL, computer classes, job placements, Career services, Empowerment center). Languages at home, high school diplomas, unemployment-by-education, and Workforce Development figures remain in the database but are not scene objects. Monthly API refresh updates values and period labels on existing objects only; a new statistic key needs an explicit scene slot before it appears. Overall poverty (Sandy Springs, Dunwoody, and the United States) lives here, where those statistics are published.
- Clothing: a closet. Two community objects sit on the bottom shelf: folded clothes (U.S. apparel price change) and a shopping bag (Atlanta apparel price change). The hanging garments are the three Canopy Thrift outcomes.
- Youth: a daycare. Toys open child poverty for Sandy Springs and Dunwoody together, and for Fulton, DeKalb, and the United States separately, plus the four youth CAC outcomes.
- Finances: bills beside a jar. Bills open the U.S. saving rate, consumer-loan delinquency, and the four VITA outcomes. The jar rises with each opened bill and is full when all of them are open.

Scene artwork (December 7, 2026): Soft room atmospheres (`SceneBackdrops.tsx`) sit behind the main visuals for Housing (neighborhood sky), Food (grocery aisle), Employment (office), Clothing (bedroom), and Youth (daycare). Food uses a flat-cartoon shelf raster (`frontend/src/assets/explorer/food-shelf.png`, near-white areas transparent so the aisle shows through) with markers on the drawn items. The shelves sit on the right. The woman pushing her cart stands on the left, facing right, as a hand-drawn cartoon SVG (`FoodShopper.tsx`) in the shelf image's pixel coordinates so the basket rim matches where tossed items land. Clothing is a hand-drawn cartoon SVG (`ClosetScene.tsx`) with no opaque page fill, so the bedroom shows around the wardrobe. Youth (`PlayroomScene.tsx`) and Finances (`MoneyJarScene.tsx`) stay hand-drawn; Youth is a daycare with bunting, a window, cubbies, a coat rail, toys and a child on the rug. Finances is a glass money jar on a table with a cartoon man and six large bills ($1 to $100). Housing (`NeighborhoodScene.tsx`) is a street of houses with a semi-transparent lawn so the sky backdrop peeks through. A red car rolls in once every house is opened. The illustration's package labels are decorative and are not data. The seven statistic items are also cut out as transparent images (`frontend/src/assets/explorer/food-items/`). Choosing Add to cart tosses a copy of the item into the cart basket, where it stays, while the checked item remains on the shelf. Only the newest addition animates, and reduced-motion settings place it in the cart without the toss. The Atlanta food-price statistic sits on the egg carton because the apple overlaps the banana and cannot be cut out cleanly.

Finales (December 7, 2026): each scene celebrates once every object on screen has been opened. Food: the shopper pushes the full cart to the right, in front of the shelves and out of the scene. Employment: the laptop closes, the woman smiles, sparkles appear, and the count reads "All N done!". Clothing: the shirt, coat and dress shoes leave the closet, and the person reappears wearing them, jumping with arms raised under confetti. Youth: balloons rise and the child cheers under confetti. Finances: cash rains over the full jar. Housing: the car drives in. The changes are decorative (`Celebration.tsx` holds the shared confetti and cash rain), and the image descriptions change to match. Reduced-motion settings show the final pose without movement, confetti or falling cash.

There is no separate "Zoom out: poverty at different scales" section. Those published figures are the Employment and Youth objects above. Dunwoody's other ACS figures open on the same popup as their Sandy Springs counterparts. See the catalog's "Dunwoody statistics added December 6, 2026".

## Scenes tied to statistics (November 18, 2026, User Story 16; scenes replaced December 7, 2026)

Interactions exist only to open a published number (see `design/ui-spec.md` 9A). The December 7 scenes replaced the icon-count pictures: choosing an object opens that figure, and the picture does not change the figure's scale. Two BLS apparel price statistics (U.S. and Atlanta) are defined by migration `20261207120000_explorer_apparel_statistics.sql` and fetched by the BLS adapter (`explorer-bls.mjs`). They are drawn on the closet's bottom shelf (folded clothes for U.S., shopping bag for Atlanta) and appear only once published. They were applied to hosted Supabase and published on December 7, 2026 (U.S. 3.4108%, Atlanta 3.209%, September 2026 compared with September 2025), and the closet shows them on the live page. Published counts verified through the public read function on November 18, 2026: Housing 5, Food 3, Employment 13, Youth 4, Finances 2, Clothing 0. Dunwoody twins were added December 6, 2026.

## Layout simplification (November 18, 2026)

In response to feedback that the page was wordy and boxy, the intro paragraphs and fact cards were removed. Topics were chosen on an icon path with a `Next` button and visited checks; the view toggle slid between modes; the control rail spoke through a status bubble; the numbers behind the scene appeared one set at a time. December 7, 2026 replaced the visited checks, view toggle, and paged cards with the category scenes above. The `Next` button remains and does not mark a topic complete.

## Phase 2 database foundation (November 17, 2026)

- Added `supabase/migrations/20261117150000_explorer_statistics.sql` and `supabase/tests/explorer-statistics.sql`: separate explorer tables, published-only public read functions, and staff-only publish and restore. Verified on a disposable local database, then applied to the hosted project on November 17, 2026 (see the catalog's hosted deployment record). The page code that reads these functions is not yet released, and no value is published.
- The proposed statistics, their sources, and verification flags are in [explorer-statistics-catalog.md](explorer-statistics-catalog.md). Schema details are in `data-model.md`.
- Decisions: keep the tab layout (add icon and description to the tabs), store explorer statistics separately (this resolves open decision 1 below), and defer simulation-player data.
- Statistics publish and refresh without staff approval (decided November 17 and 18, 2026). `record_explorer_observation` publishes a first value at once, keeps the published value when the source returns the same value, replaces it when the source returns a newer one, and leaves a value for an older period staged. Ingestion for FRED, EIA, Census and Fulton County open data exists; the `refresh-explorer-statistics` Edge Function is deployed and scheduled monthly (the 2nd at 06:00 UTC), and all 27 statistics were published on November 18, 2026 (see the catalog's deployment record). The page never falls back to hand-entered facts (see Status).

## Later phase: API connections

The notes list candidate sources. Each fact must keep source, units, geography, and period (see `docs/api.md`). A new statistic is added with a migration, after its series or variables are checked against the live API.

| Topic | Candidate source | Possible use |
| --- | --- | --- |
| Housing | Eviction Lab data files (CSV, no API); Fulton County open-data eviction filings; EIA electricity retail price API | Share of windows; a seasonal utility view |
| Food | FRED series `CUURA319SAF` (Atlanta food and beverage CPI) | Slider presets (built) |
| Employment | FRED `ATLA013URN`; Census ACS 5-year (Sandy Springs place 1368516); O*NET knowledge and education data | Language and education shares; requirement filters for the job board |
| Clothing | CAC records; BLS apparel CPI (U.S. and Atlanta; published to hosted Supabase December 7, 2026) | Garment totals on the belt; apparel price change |
| Youth | Census SAIPE; KIDS COUNT Data Center API | Children in poverty; free and reduced-price lunch eligibility |
| Finances | FRED savings and delinquency series; FINRA NFCS CSV for Georgia; GFLEC P-Fin | Cushion and literacy comparisons |

Open decisions for the team:

1. Resolved: explorer statistics are stored in separate tables and publish automatically with no approval (November 17 and 18, 2026).
2. Whether the sample job board stays illustrative or later reads the approved job catalog.
3. CAC outcome figures now come from the CSV above. Open: CAC's confirmation of each label, the geography and fiscal year, the meaning of the Coats for Kids row, and the staff admin section that will replace the file (yearly entry, validation, audit).
4. Whether any sample budget value should be tied to a sourced cost.
5. The notes also describe a seasonal utility price bar and a scroll-linked clothing animation. The first version uses a winter/summer toggle and a timed, pausable belt instead.
