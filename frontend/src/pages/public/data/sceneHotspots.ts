// Which published figure each object in a category scene opens.
//
// A Sandy Springs key with `pairCities` also opens its Dunwoody twin
// (`dunwoody_*`) when that twin is published. The two places share one popup.
// Overall poverty stays on Employment and child poverty stays on Youth, which
// is where those statistics are published. They used to be repeated in a
// separate "poverty at different scales" section.
import type {
  CacFact,
  ExplorerStatistic,
} from '../../../services/explorerService'
import { CAC_FACT_SPECS, formatCacValue, latestFact } from './cacFacts'
import { sources, type CategoryId } from './dataExplorerContent'
import { formatStatisticValue, popupPeriod } from './explorerStatistics'

export interface SceneSlot {
  readonly id: string
  /** Name of the drawn object, used in the button's accessible name. */
  readonly objectLabel: string
  readonly kind: 'community' | 'cac'
  /**
   * Community statistic keys, or one CAC `service_key/fact_key`.
   * A paired city slot lists the Sandy Springs key only.
   */
  readonly keys: readonly string[]
  readonly pairCities?: boolean
  /** Popup heading when it should not come from the published title. */
  readonly title?: string
  /**
   * Column headings for a multi-statistic comparison, keyed by statistic key.
   * When set, the columns keep the slot's key order.
   */
  readonly columnLabels?: Readonly<Record<string, string>>
  /** Center of the selection circle, as a percent of the scene frame. */
  readonly x: number
  readonly y: number
}

export const SCENE_SLOTS: Readonly<Record<CategoryId, readonly SceneSlot[]>> = {
  housing: [
    {
      id: 'rent-burden',
      objectLabel: 'Yellow house',
      kind: 'community',
      keys: ['sandy_springs_renter_cost_burden'],
      pairCities: true,
      x: 10.9,
      y: 39,
    },
    {
      id: 'us-rent',
      objectLabel: 'Peach house',
      kind: 'community',
      keys: ['us_renter_cost_burden'],
      x: 30.5,
      y: 38,
    },
    {
      id: 'evictions',
      objectLabel: 'Red house',
      kind: 'community',
      keys: ['fulton_eviction_filings'],
      x: 50,
      y: 39.5,
    },
    {
      id: 'ga-electric',
      objectLabel: 'Blue house',
      kind: 'community',
      keys: ['ga_residential_electricity_price'],
      x: 69.5,
      y: 38,
    },
    {
      id: 'us-electric',
      objectLabel: 'Green house',
      kind: 'community',
      keys: ['us_electricity_price_change'],
      x: 89.1,
      y: 39,
    },
    {
      id: 'cac-evictions',
      objectLabel: 'White house',
      kind: 'cac',
      keys: ['eviction_prevention/evictions_prevented'],
      x: 25,
      y: 68,
    },
    {
      id: 'cac-housed',
      objectLabel: 'Brown house',
      kind: 'cac',
      keys: ['homelessness_prevention/individuals_who_remained_housed'],
      x: 50,
      y: 68,
    },
    {
      id: 'cac-paid',
      objectLabel: 'Gray house',
      kind: 'cac',
      keys: ['financial_assistance/amount_paid_through_financial_assistance'],
      x: 75,
      y: 68,
    },
  ],
  food: [
    {
      id: 'snap',
      objectLabel: 'Box of pasta',
      kind: 'community',
      keys: ['sandy_springs_snap_households'],
      pairCities: true,
      x: 66.5,
      y: 22,
    },
    {
      id: 'atl-food',
      objectLabel: 'Egg carton',
      kind: 'community',
      keys: ['atl_food_beverage_cpi_change'],
      x: 74.5,
      y: 35,
    },
    {
      id: 'us-food',
      objectLabel: 'Banana',
      kind: 'community',
      keys: ['us_food_at_home_price_change'],
      x: 54,
      y: 22,
    },
    {
      id: 'cac-households',
      objectLabel: 'Cereal',
      kind: 'cac',
      keys: ['mini_market/households_served_by_the_cac_mini_market'],
      x: 51.5,
      y: 44,
    },
    {
      id: 'cac-visits',
      objectLabel: 'Milk',
      kind: 'cac',
      keys: ['mini_market/visits_to_the_cac_mini_market'],
      x: 61.5,
      y: 56,
    },
    {
      id: 'cac-pounds',
      objectLabel: 'Bread',
      kind: 'cac',
      keys: [
        'mini_market/pounds_of_food_provided_to_clients_by_the_cac_mini_market',
      ],
      x: 86.5,
      y: 25,
    },
    {
      id: 'cac-meals',
      objectLabel: 'Juice',
      kind: 'cac',
      keys: ['mini_market/meals_provided_by_the_cac_mini_market'],
      x: 50.5,
      y: 78,
    },
  ],
  /** Employment lays these out as a to-do grid, so x and y are unused. */
  employment: [
    {
      id: 'limited-english',
      objectLabel: 'English ability',
      kind: 'community',
      keys: ['sandy_springs_limited_english'],
      pairCities: true,
      x: 32,
      y: 52,
    },
    {
      id: 'no-computer',
      objectLabel: 'Computer access',
      kind: 'community',
      keys: ['sandy_springs_no_computer'],
      pairCities: true,
      x: 72,
      y: 56,
    },
    {
      id: 'poverty',
      objectLabel: 'Local poverty',
      kind: 'community',
      keys: ['sandy_springs_poverty_rate'],
      pairCities: true,
      x: 62,
      y: 22,
    },
    {
      id: 'us-poverty',
      objectLabel: 'U.S. poverty',
      kind: 'community',
      keys: ['us_poverty_rate'],
      x: 40,
      y: 20,
    },
    {
      id: 'us-unemployment',
      objectLabel: 'U.S. unemployment',
      kind: 'community',
      keys: ['us_unemployment_rate'],
      x: 50,
      y: 48,
    },
    {
      id: 'unemployment',
      objectLabel: 'Atlanta unemployment',
      kind: 'community',
      keys: ['atl_unemployment_rate'],
      x: 86,
      y: 48,
    },
    {
      id: 'pay-gap',
      objectLabel: 'Weekly pay by education',
      kind: 'community',
      keys: [
        'us_weekly_earnings_less_than_high_school',
        'us_weekly_earnings_high_school_graduates',
        'us_weekly_earnings_bachelors_degree',
      ],
      title: 'Weekly pay by education',
      columnLabels: {
        us_weekly_earnings_less_than_high_school: 'No diploma',
        us_weekly_earnings_high_school_graduates: 'High school diploma',
        us_weekly_earnings_bachelors_degree: "Bachelor's or higher",
      },
      x: 68,
      y: 76,
    },
    {
      id: 'cac-adult-ed',
      objectLabel: 'Adult education',
      kind: 'cac',
      keys: ['adult_education/total_students_in_adult_education_programs'],
      x: 12,
      y: 78,
    },
    {
      id: 'cac-esol',
      objectLabel: 'ESOL classes',
      kind: 'cac',
      keys: ['esol/students_enrolled_in_esol_classes'],
      x: 84,
      y: 26,
    },
    {
      id: 'cac-computers',
      objectLabel: 'Computer classes',
      kind: 'cac',
      keys: ['computer_classes/students_in_computer_classes'],
      x: 58,
      y: 50,
    },
    {
      id: 'cac-jobs',
      objectLabel: 'Job placements',
      kind: 'cac',
      keys: ['career_services/job_placements'],
      x: 90,
      y: 64,
    },
    {
      id: 'cac-career-services',
      objectLabel: 'Career services',
      kind: 'cac',
      keys: ['career_services/people_helped_by_career_services'],
      x: 24,
      y: 34,
    },
    {
      id: 'cac-empowerment',
      objectLabel: 'Empowerment center',
      kind: 'cac',
      keys: ['empowerment_center/event_participants_at_the_empowerment_center'],
      x: 44,
      y: 70,
    },
  ],
  clothing: [
    {
      id: 'us-apparel',
      objectLabel: 'Folded clothes',
      kind: 'community',
      keys: ['us_apparel_price_change'],
      x: 15.5,
      y: 78,
    },
    {
      id: 'atl-apparel',
      objectLabel: 'Shopping bag',
      kind: 'community',
      keys: ['atl_apparel_price_change'],
      x: 61,
      y: 76,
    },
    {
      id: 'cac-households',
      objectLabel: 'Blue shirt',
      kind: 'cac',
      keys: ['canopy_thrift/households_served_by_cac_canopy_thrift'],
      x: 29,
      y: 32,
    },
    {
      id: 'cac-individuals',
      objectLabel: 'Coat',
      kind: 'cac',
      keys: ['canopy_thrift/individuals_served_by_cac_canopy_thrift'],
      x: 44.5,
      y: 52,
    },
    {
      id: 'cac-credits',
      objectLabel: 'Dress shoes',
      kind: 'cac',
      keys: [
        'canopy_thrift/dollar_amount_of_client_credits_used_at_cac_canopy_thrift',
      ],
      x: 47,
      y: 88,
    },
  ],
  youth: [
    {
      id: 'child-poverty',
      objectLabel: 'Building blocks',
      kind: 'community',
      keys: ['sandy_springs_child_poverty_rate'],
      pairCities: true,
      x: 26,
      y: 78,
    },
    {
      id: 'fulton',
      objectLabel: 'Ball',
      kind: 'community',
      keys: ['fulton_child_poverty_rate'],
      x: 49,
      y: 86,
    },
    {
      id: 'dekalb',
      objectLabel: 'Picture book',
      kind: 'community',
      keys: ['dekalb_child_poverty_rate'],
      x: 42,
      y: 20,
    },
    {
      id: 'us-child',
      objectLabel: 'Crayons',
      kind: 'community',
      keys: ['us_child_poverty_rate'],
      x: 43.5,
      y: 50,
    },
    {
      id: 'cac-meals',
      objectLabel: 'Lunchbox',
      kind: 'cac',
      keys: ['meals_for_kids/children_served_by_meals_for_kids'],
      x: 32,
      y: 25,
    },
    {
      id: 'cac-school',
      objectLabel: 'Backpack',
      kind: 'cac',
      keys: ['tools_for_school/children_served_by_tools_for_school'],
      x: 68,
      y: 28,
    },
    {
      id: 'cac-closet',
      objectLabel: 'Coat hook',
      kind: 'cac',
      keys: ['teachers_closet/children_served_by_teachers_closet'],
      x: 83,
      y: 42,
    },
    {
      id: 'cac-holidays',
      objectLabel: 'Gift',
      kind: 'cac',
      keys: [
        'hope_for_the_holidays/individuals_served_by_hope_for_the_holidays',
      ],
      x: 91.5,
      y: 76,
    },
  ],
  finances: [
    {
      id: 'saving',
      objectLabel: 'One-dollar bill',
      kind: 'community',
      keys: ['us_personal_saving_rate'],
      x: 66.9,
      y: 27.8,
    },
    {
      id: 'delinquency',
      objectLabel: 'Five-dollar bill',
      kind: 'community',
      keys: ['us_consumer_loan_delinquency_rate'],
      x: 87.8,
      y: 27.8,
    },
    {
      id: 'cac-returns',
      objectLabel: 'Ten-dollar bill',
      kind: 'cac',
      keys: ['vita/federal_returns_prepared_through_the_vita_program'],
      x: 66.9,
      y: 52.8,
    },
    {
      id: 'cac-refunds',
      objectLabel: 'Twenty-dollar bill',
      kind: 'cac',
      keys: ['vita/federal_refunds_through_the_vita_program'],
      x: 87.8,
      y: 52.8,
    },
    {
      id: 'cac-credits',
      objectLabel: 'Fifty-dollar bill',
      kind: 'cac',
      keys: ['vita/total_tax_credits_earned_through_the_vita_program'],
      x: 66.9,
      y: 77.8,
    },
    {
      id: 'cac-eitc',
      objectLabel: 'Hundred-dollar bill',
      kind: 'cac',
      keys: ['vita/earned_income_credits_through_the_vita_program'],
      x: 87.8,
      y: 77.8,
    },
  ],
}

export interface PopupColumn {
  readonly label: string
  readonly value: string
  /** The year or months the figure covers. CAC outcomes carry none. */
  readonly period?: string
  readonly detail: string
  readonly sourceName: string
  readonly sourceTitle: string
  readonly sourceUrl: string
}

export interface ResolvedHotspot {
  readonly id: string
  readonly slotId: string
  readonly objectLabel: string
  readonly kind: 'community' | 'cac'
  readonly x: number
  readonly y: number
  /** Dialog heading. Community figures use the published title. */
  readonly title: string
  /** Short line under the title, used for comparisons such as the pay gap. */
  readonly caption?: string
  readonly places: readonly PopupColumn[]
}

/** Short place name for a popup half. The full geography stays in the column. */
export function placeLabel(key: string, geography: string): string {
  if (key.startsWith('sandy_springs_')) return 'Sandy Springs'
  if (key.startsWith('dunwoody_')) return 'Dunwoody'
  if (key.startsWith('us_')) return 'United States'
  if (key.startsWith('fulton_')) return 'Fulton County'
  if (key.startsWith('dekalb_')) return 'DeKalb County'
  if (key.startsWith('atl_')) return 'Atlanta area'
  if (key.startsWith('ga_')) return 'Georgia'
  return geography
}

export function dunwoodyTwin(key: string): string | null {
  return key.startsWith('sandy_springs_')
    ? key.replace('sandy_springs_', 'dunwoody_')
    : null
}

function placeRank(label: string): number {
  if (label === 'Sandy Springs') return 0
  if (label === 'Dunwoody') return 1
  return 2
}

function communityColumn(
  statistic: ExplorerStatistic,
  labelOverride?: string,
): PopupColumn {
  return {
    label: labelOverride ?? placeLabel(statistic.key, statistic.geography),
    value: formatStatisticValue(statistic),
    period: popupPeriod(statistic.periodLabel),
    detail: statistic.description,
    sourceName: statistic.sourceName,
    sourceTitle: statistic.sourceTitle,
    sourceUrl: statistic.sourceUrl,
  }
}

function measureTitle(statistics: readonly ExplorerStatistic[]): string {
  const sandy = statistics.find((statistic) =>
    statistic.key.startsWith('sandy_springs_'),
  )
  const chosen = sandy ?? statistics[0]
  return chosen.title.replace(/, Dunwoody$/, '')
}

/** Caption that calls out the weekly pay gap between the ends of the set. */
export function payGapCaption(
  statistics: readonly ExplorerStatistic[],
): string | undefined {
  const lowest = statistics.find(
    (statistic) => statistic.key === 'us_weekly_earnings_less_than_high_school',
  )
  const highest = statistics.find(
    (statistic) => statistic.key === 'us_weekly_earnings_bachelors_degree',
  )
  if (!lowest || !highest) return undefined
  const gap = highest.value - lowest.value
  if (!Number.isFinite(gap) || gap <= 0) return undefined
  const amount = formatStatisticValue({
    ...highest,
    value: gap,
    valueHigh: null,
  })
  return `Workers with a bachelor's degree earn about ${amount} more per week than workers without a diploma.`
}

/**
 * Objects for the figures that are actually published. A slot with neither
 * side published is left out. A city pair with one side published keeps that
 * side and leaves the other out.
 */
export function resolveHotspots(
  category: CategoryId,
  statistics: readonly ExplorerStatistic[],
  facts: readonly CacFact[],
): readonly ResolvedHotspot[] {
  const byKey = new Map(
    statistics.map((statistic) => [statistic.key, statistic]),
  )
  const specs = CAC_FACT_SPECS[category]
  const hotspots: ResolvedHotspot[] = []

  for (const slot of SCENE_SLOTS[category]) {
    if (slot.kind === 'cac') {
      const key = slot.keys[0]
      const spec = specs.find((item) => item.key === key)
      const fact = spec ? latestFact(facts, key) : undefined
      if (!spec || !fact) continue
      const source = sources.cacOutcomes
      hotspots.push({
        id: `${category}:${slot.id}`,
        slotId: slot.id,
        objectLabel: slot.objectLabel,
        kind: 'cac',
        x: slot.x,
        y: slot.y,
        title: slot.objectLabel,
        places: [
          {
            label: 'Community Assistance Center',
            value: formatCacValue(fact.value, fact.unit),
            detail: spec.label,
            sourceName: source.name,
            sourceTitle: source.title,
            sourceUrl: source.url,
          },
        ],
      })
      continue
    }

    const found: ExplorerStatistic[] = []
    for (const key of slot.keys) {
      const statistic = byKey.get(key)
      if (statistic) found.push(statistic)
      if (slot.pairCities) {
        const twinKey = dunwoodyTwin(key)
        const twin = twinKey ? byKey.get(twinKey) : undefined
        if (twin) found.push(twin)
      }
    }
    if (found.length === 0) continue
    const places = slot.columnLabels
      ? found.map((statistic) =>
          communityColumn(statistic, slot.columnLabels?.[statistic.key]),
        )
      : found
          .map((statistic) => communityColumn(statistic))
          .sort((a, b) => placeRank(a.label) - placeRank(b.label))
    hotspots.push({
      id: `${category}:${slot.id}`,
      slotId: slot.id,
      objectLabel: slot.objectLabel,
      kind: 'community',
      x: slot.x,
      y: slot.y,
      title: slot.title ?? measureTitle(found),
      caption: slot.id === 'pay-gap' ? payGapCaption(found) : undefined,
      places,
    })
  }

  return hotspots
}

/** How many of the objects currently on screen have been opened. */
export function openedCount(
  hotspots: readonly ResolvedHotspot[],
  reviewed: ReadonlySet<string>,
): number {
  return hotspots.filter((hotspot) => reviewed.has(hotspot.id)).length
}
