# CMS numerical connection catalog

This reference lists the predefined calculations the CMS can offer by destination field. It is derived from the worker catalog and the same mapping logic used to generate the staff calculation menu. The CMS filters this catalog by the field being configured and applies additional eligibility checks, including job configuration and tax restrictions. A listed calculation is not automatically connected to any scenario, choice, job, or expense.

The names identify individual configured calculations. Two entries can share a formula or CPI series while having different keys, baselines, signs, or destinations. Choice entries are listed separately for `balance_change` and `upfront_cost` because these are independently managed fields.

For CPI entries, **Baseline** is the fixed catalog dollar amount and **Baseline period** is the CPI month used for its index reference. The worker calculates baseline amount × latest selected-series index ÷ baseline-period index. **Series** is the BLS CPI series identifier. For direct entries, the provider data produces or supplies the resulting amount. “Other inputs” records the additional inputs used by the predefined calculation.

## Interview clothing

| Name | Type | Baseline | Series | Baseline period | Other inputs |
|---|---|---:|---|---|---|
| Interview apparel | CPI | $60.00 | `CUUR0000SAA` | 2026-10 | Destination: `scenario_edition_prices.clothing_cost` |

## Scheduled expense principal

### Direct provider calculation

| Name | Type | Baseline | Series | Other inputs |
|---|---|---:|---|---|
| Keeping the lights on | Direct | — | — | EIA Georgia residential monthly revenue and customer count. Result is revenue ÷ customers. Destination: `persona_expenses.amount`. |

### CPI calculations

| Name | Type | Baseline | Series | Baseline period | Other inputs |
|---|---|---:|---|---|---|
| The water bill | CPI | $68.00 | `CUUR0000SEHG01` | 2026-10 | Destination: expense principal |
| Staying connected | CPI | $100.00 | `CUUR0000SEED03` | 2026-10 | Destination: expense principal |
| The internet bill | CPI | $65.00 | `CUUR0000SEEE03` | 2026-10 | Destination: expense principal |
| Car insurance is due | CPI | $130.00 | `CUUR0000SETE` | 2026-10 | Destination: expense principal |
| A clinic bill arrives | CPI | $190.00 | `CUUR0000SEMC01` | 2026-10 | Destination: expense principal |
| The childcare bill | CPI | $260.00 | `CUUR0000SEEB03` | 2026-10 | Destination: expense principal |
| Maya’s school meal balance | CPI | $62.00 | `CUUR0000SA0` | 2026-10 | Destination: expense principal |
| The repair bill | CPI | $240.00 | `CUUR0000SETD03` | 2026-10 | Destination: expense principal |
| The gas bill | CPI | $75.00 | `CUUR0000SEHF02` | 2026-10 | Destination: expense principal |
| A medical bill remains | CPI | $320.00 | `CUUR0000SEMC01` | 2026-10 | Destination: expense principal |

RentCast principal calculations are grouped separately because the catalog generates them from four household profiles rather than scenario bill names.

| Name | Type | Baseline | Series | Other inputs |
|---|---|---:|---|---|
| Rent profile · 1 bedroom(s), 50% share (Alex) | Direct | — | — | ZIP codes `30327`, `30328`, `30338`, `30342`, `30346`, `30350`; 1-bedroom rents weighted by listing count × 50%. |
| Rent profile · 2 bedroom(s), 50% share (Sofia) | Direct | — | — | Same ZIP codes; 2-bedroom rents weighted by listing count × 50%. |
| Rent profile · 2 bedroom(s), 100% share (Jordan) | Direct | — | — | Same ZIP codes; 2-bedroom rents weighted by listing count × 100%. |
| Rent profile · 1 bedroom(s), 100% share (Patricia) | Direct | — | — | Same ZIP codes; 1-bedroom rents weighted by listing count × 100%. |

## Scheduled expense late fees

| Name | Type | Baseline | Series | Baseline period | Other inputs |
|---|---|---:|---|---|---|
| Rent is due late fee | CPI | $35.00 | `CUUR0000SA0` | 2026-10 | Destination: expense late fee |
| Keeping the lights on late fee | CPI | $10.00 | `CUUR0000SA0` | 2026-10 | Destination: expense late fee |
| The water bill late fee | CPI | $8.00 | `CUUR0000SA0` | 2026-10 | Destination: expense late fee |
| Staying connected late fee | CPI | $5.00 | `CUUR0000SA0` | 2026-10 | Destination: expense late fee |
| The internet bill late fee | CPI | $7.00 | `CUUR0000SA0` | 2026-10 | Destination: expense late fee |
| The childcare bill late fee | CPI | $25.00 | `CUUR0000SA0` | 2026-10 | Destination: expense late fee |
| The gas bill late fee | CPI | $9.00 | `CUUR0000SA0` | 2026-10 | Destination: expense late fee |

The catalog includes only positive indexed fees. Fixed zero fees have no connection option.

## Choice balance changes and upfront costs

Each row below represents one named calculation offered separately for `choices.balance_change` and `choices.upfront_cost` when the destination passes eligibility checks. The baseline, CPI series, and period are the same for the two fields. `balance_change` carries a negative sign for purchase choices. `upfront_cost` is the affordability threshold and has no signed balance effect.

| Name | Type | Baseline | Series | Baseline period | Other inputs |
|---|---|---:|---|---|---|
| The car will not start · Pay for the repair | CPI | $620.00 | `CUUR0000SETD` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| The car will not start · Use MARTA this month with a 30-day pass | CPI | $95.00 | `CUUR0000SA0` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| An unexpected dental expense · Pay for the quoted treatment | CPI | $480.00 | `CUUR0000SEMC02` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| An unexpected dental expense · Pay for an assessment only | CPI | $90.00 | `CUUR0000SEMC02` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| A family emergency · Pay for the trip | CPI | $360.00 | `CUUR0000SETG` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| Childcare falls through · Arrange three hours of after-school care on each of the two days | CPI | $129.96 | `CUUR0000SEEB03` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| Childcare falls through · Arrange 90 minutes of care each day and agree on earlier shifts with your employer | CPI | $64.98 | `CUUR0000SEEB03` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| Time for new tires · Buy the new set | CPI | $520.00 | `CUUR0000SETC01` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| Time for new tires · Buy the lower-cost set | CPI | $310.00 | `CUUR0000SETC01` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| Broken work shoes · Buy replacement work shoes | CPI | $90.00 | `CUUR0000SEAE` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| Broken work shoes · Repair your current work shoes | CPI | $25.00 | `CUUR0000SEAE` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| A plumbing problem · Pay for the full quoted repair | CPI | $410.00 | `CUUR0000SEHP` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| A plumbing problem · Pay for the temporary workaround | CPI | $75.00 | `CUUR0000SEHP` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| An unexpected appointment for Maya · Pay for the full appointment | CPI | $380.00 | `CUUR0000SEMC04` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| An unexpected appointment for Maya · Pay for the initial appointment | CPI | $120.00 | `CUUR0000SEMC04` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| A broken laptop · Buy the replacement | CPI | $600.00 | `CUUR0000SEEE01` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| A broken laptop · Pay for the repair | CPI | $180.00 | `CUUR0000SEEE01` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| A larger share to cover · Pay the larger share | CPI | $420.00 | `CUUR0000SEHA` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| A larger share to cover · Pay the smaller agreed contribution | CPI | $180.00 | `CUUR0000SEHA` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| A broken bag · Buy the replacement bag | CPI | $45.00 | `CUUR0000SEGE` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| A broken bag · Repair the existing bag | CPI | $15.00 | `CUUR0000SEGE` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |
| A chance to learn · Pay for and attend the workshop | CPI | $45.00 | `CUUR0000SERF03` | 2026-10 | Balance change sign −1; upfront cost uses positive threshold. |

The table is intended to reproduce every catalog row. The generation check below ensures the underlying staff calculation menu remains synchronized with its source catalog, but does not automatically regenerate this Markdown file.

## Job hourly wage

| Name | Type | Baseline | Series | Other inputs |
|---|---|---|---|---|
| Occupational median hourly wage | Direct | — | BLS OEWS series is constructed for the saved occupation code (SOC) and metropolitan area code. | Use the hourly median when published. If unavailable, convert the annual median to an hourly amount by dividing by 2,080. The saved minimum acceptable reporting year is an acceptance floor. |

## Source and synchronization

The calculation definitions originate in `supabase/functions/_shared/game-data-catalog.json`. The staff menu is generated by `tools/render_staff_calculations.mjs` into `cms_private.staff_calculation_catalog()` in the numerical staff-management migration. Check that generated SQL is synchronized with:

```sh
node tools/render_staff_calculations.mjs --check
```

The menu’s predefined calculation list is separate from whether a destination currently has an association or a usable provider observation. Eligibility and connection status are evaluated for the selected destination by the CMS database functions.
