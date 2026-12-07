import { expect, test } from 'vitest'
import type { ExplorerStatistic } from '../../../services/explorerService'
import { categories, sources } from './dataExplorerContent'
import { cacFact } from './cacFactsFixture'
import {
  SCENE_SLOTS,
  dunwoodyTwin,
  openedCount,
  resolveHotspots,
} from './sceneHotspots'

function statistic(
  key: string,
  overrides: Partial<ExplorerStatistic> = {},
): ExplorerStatistic {
  return {
    key,
    title: `Live ${key}`,
    description: `Description of ${key}.`,
    contextNote: null,
    value: 10,
    valueHigh: null,
    unit: 'percent',
    geography: 'Test place',
    geographyCode: null,
    periodLabel: '2024',
    sourceName: 'Test Source',
    sourceTitle: 'Test Survey',
    sourceUrl: 'https://example.org/survey',
    lastCheckedAt: null,
    visualization: 'meter',
    visualizationConfig: {},
    isDerived: false,
    derivationNote: null,
    displayOrder: 1,
    ...overrides,
  }
}

test('the six topics stay in order and the CAC source is HTTPS', () => {
  expect(categories.map((category) => category.id)).toEqual([
    'housing',
    'food',
    'employment',
    'clothing',
    'youth',
    'finances',
  ])
  expect(sources.cacOutcomes.url).toMatch(/^https:\/\//)
})

test('overall poverty stays on Employment and child poverty stays on Youth', () => {
  const employment = SCENE_SLOTS.employment.flatMap((slot) => slot.keys)
  const youth = SCENE_SLOTS.youth.flatMap((slot) => slot.keys)
  expect(employment).toContain('sandy_springs_poverty_rate')
  expect(employment).toContain('us_poverty_rate')
  expect(employment).toContain('us_unemployment_rate')
  expect(employment).toContain(
    'career_services/people_helped_by_career_services',
  )
  expect(employment).toContain(
    'empowerment_center/event_participants_at_the_empowerment_center',
  )
  expect(employment).not.toContain('sandy_springs_language_other_than_english')
  expect(employment).not.toContain('sandy_springs_high_school_graduates')
  expect(employment).not.toContain('us_unemployment_less_than_high_school')
  expect(employment).not.toContain('us_unemployment_high_school_graduates')
  expect(employment).not.toContain('us_unemployment_bachelors_degree')
  expect(employment).not.toContain(
    'workforce_development/thrive_participants_in_workforce_development',
  )
  expect(youth).toContain('sandy_springs_child_poverty_rate')
  expect(youth).toContain('fulton_child_poverty_rate')
  expect(youth).toContain('dekalb_child_poverty_rate')
  expect(youth).toContain('us_child_poverty_rate')
  expect(employment).not.toContain('dunwoody_poverty_rate')
  expect(youth).not.toContain('dunwoody_child_poverty_rate')
})

test('weekly earnings share one object whose caption highlights the pay gap', () => {
  const hotspots = resolveHotspots(
    'employment',
    [
      statistic('us_weekly_earnings_less_than_high_school', {
        value: 819,
        unit: 'usd',
        periodLabel: 'Third quarter 2026',
      }),
      statistic('us_weekly_earnings_high_school_graduates', {
        value: 993,
        unit: 'usd',
        periodLabel: 'Third quarter 2026',
      }),
      statistic('us_weekly_earnings_bachelors_degree', {
        value: 1752,
        unit: 'usd',
        periodLabel: 'Third quarter 2026',
      }),
    ],
    [],
  )
  expect(hotspots).toHaveLength(1)
  expect(hotspots[0]).toMatchObject({
    slotId: 'pay-gap',
    title: 'Weekly pay by education',
    caption:
      "Workers with a bachelor's degree earn about $933 more per week than workers without a diploma.",
  })
  expect(hotspots[0]?.places.map((place) => place.label)).toEqual([
    'No diploma',
    'High school diploma',
    "Bachelor's or higher",
  ])
  expect(hotspots[0]?.places.map((place) => place.value)).toEqual([
    '$819',
    '$993',
    '$1,752',
  ])
})

test('a Sandy Springs figure and its Dunwoody twin share one object', () => {
  expect(dunwoodyTwin('sandy_springs_poverty_rate')).toBe(
    'dunwoody_poverty_rate',
  )
  const hotspots = resolveHotspots(
    'employment',
    [
      statistic('sandy_springs_poverty_rate', { value: 8.5 }),
      statistic('dunwoody_poverty_rate', {
        value: 6.1,
        title: 'Live dunwoody_poverty_rate, Dunwoody',
      }),
      statistic('us_poverty_rate', { value: 11.8 }),
    ],
    [],
  )
  const poverty = hotspots.find((hotspot) => hotspot.slotId === 'poverty')
  const national = hotspots.find((hotspot) => hotspot.slotId === 'us-poverty')
  expect(poverty?.places.map((place) => place.label)).toEqual([
    'Sandy Springs',
    'Dunwoody',
  ])
  expect(poverty?.places.map((place) => place.value)).toEqual(['8.5%', '6.1%'])
  expect(national?.places.map((place) => place.label)).toEqual([
    'United States',
  ])
  expect(hotspots.some((hotspot) => hotspot.slotId === 'language')).toBe(false)
})

test('a city pair with one published side leaves the other side out', () => {
  const hotspots = resolveHotspots(
    'housing',
    [statistic('sandy_springs_renter_cost_burden', { value: 44.7 })],
    [],
  )
  expect(hotspots).toHaveLength(1)
  expect(hotspots[0]?.places.map((place) => place.label)).toEqual([
    'Sandy Springs',
  ])
})

test('an unpublished CAC outcome is left out and a published one is kept', () => {
  const hotspots = resolveHotspots(
    'clothing',
    [],
    [cacFact('canopy_thrift/households_served_by_cac_canopy_thrift', 2152)],
  )
  expect(hotspots.map((hotspot) => hotspot.slotId)).toEqual(['cac-households'])
  expect(hotspots[0]).toMatchObject({
    kind: 'cac',
    places: [{ value: '2,152' }],
  })
})

test('the apparel price figures sit on the bottom shelf as their own objects', () => {
  const hotspots = resolveHotspots(
    'clothing',
    [
      statistic('us_apparel_price_change', {
        value: 3.4,
        unit: 'percent_change',
        periodLabel: 'September 2026 compared with September 2025',
      }),
      statistic('atl_apparel_price_change', {
        value: 3.2,
        unit: 'percent_change',
        periodLabel: 'September 2026 compared with September 2025',
      }),
    ],
    [],
  )
  expect(hotspots.map((hotspot) => hotspot.slotId)).toEqual([
    'us-apparel',
    'atl-apparel',
  ])
  expect(hotspots[0]).toMatchObject({
    kind: 'community',
    objectLabel: 'Folded clothes',
    places: [
      {
        label: 'United States',
        period: 'September 2026 compared with September 2025',
      },
    ],
  })
  expect(hotspots[1]).toMatchObject({
    kind: 'community',
    objectLabel: 'Shopping bag',
    places: [
      {
        label: 'Atlanta area',
        period: 'September 2026 compared with September 2025',
      },
    ],
  })
})

test('opened count follows the objects on screen', () => {
  const hotspots = resolveHotspots(
    'finances',
    [statistic('us_personal_saving_rate', { value: 3.8 })],
    [],
  )
  expect(openedCount(hotspots, new Set())).toBe(0)
  expect(openedCount(hotspots, new Set([hotspots[0].id]))).toBe(1)
  expect(openedCount(hotspots, new Set(['finances:missing']))).toBe(0)
})
