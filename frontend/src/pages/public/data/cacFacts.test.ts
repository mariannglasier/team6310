import { describe, expect, test } from 'vitest'
import {
  CAC_FACT_SPECS,
  buildCacFacts,
  cacFactsFor,
  cacFigure,
  formatCacValue,
} from './cacFacts'
import { cacFact, publishedCacFacts } from './cacFactsFixture'
import { categories, sources, type CategoryId } from './dataExplorerContent'

const ids = Object.keys(CAC_FACT_SPECS) as CategoryId[]
const allKeys = ids.flatMap((id) => CAC_FACT_SPECS[id].map((spec) => spec.key))

describe('CAC fact definitions', () => {
  test('every topic has facts and every referenced statistic is published', () => {
    const published = new Set(
      publishedCacFacts.map((fact) => `${fact.serviceKey}/${fact.factKey}`),
    )
    expect([...ids].sort()).toEqual(categories.map((c) => c.id).sort())
    for (const id of ids) {
      expect(CAC_FACT_SPECS[id].length).toBeGreaterThan(0)
      for (const spec of CAC_FACT_SPECS[id]) {
        expect(published.has(spec.key), `${id}: ${spec.key}`).toBe(true)
        expect(spec.label.length).toBeGreaterThan(0)
      }
    }
  })

  test('no statistic is shown twice on the page', () => {
    expect(new Set(allKeys).size).toBe(allKeys.length)
  })

  test('statistics whose meaning is unclear in the workbook are not used', () => {
    expect(allKeys).not.toContain(
      'canopy_thrift/money_from_cac_canopy_thrift_sales_including_taxes',
    )
    expect(allKeys).not.toContain('vita/tax_returns_through_the_vita_program')
    expect(allKeys.some((key) => key.startsWith('coats_for_kids/'))).toBe(false)
    expect(allKeys.some((key) => key.startsWith('volunteering/'))).toBe(false)
    expect(allKeys.some((key) => key.includes('volunteer'))).toBe(false)
  })
})

describe('buildCacFacts', () => {
  const specs = [
    {
      key: 'mini_market/households_served_by_the_cac_mini_market',
      label: 'households were served.',
    },
    { key: 'mini_market/absent', label: 'never shown.' },
  ]

  test('uses the newest year and leaves out a statistic that is not published', () => {
    const facts = buildCacFacts(
      [
        cacFact('mini_market/households_served_by_the_cac_mini_market', 2995),
        cacFact(
          'mini_market/households_served_by_the_cac_mini_market',
          3100,
          'Number',
          2026,
        ),
      ],
      specs,
    )
    expect(facts).toEqual([
      {
        id: 'cac-mini-market-households-served-by-the-cac-mini-market',
        value: '3,100',
        label: 'households were served.',
        geography: 'CAC clients',
        period: '2026',
        sourceId: 'cacOutcomes',
      },
    ])
  })

  test('shows nothing when nothing is published', () => {
    expect(buildCacFacts([], specs)).toEqual([])
  })
})

describe('the published facts', () => {
  test('carry the published values, formatted, with unique ids and a CAC source', () => {
    expect(
      cacFactsFor(publishedCacFacts, 'housing').map((fact) => fact.value),
    ).toEqual(['1,108', '2,345', '$796,417'])
    const all = ids.flatMap((id) => cacFactsFor(publishedCacFacts, id))
    expect(all).toHaveLength(allKeys.length)
    expect(new Set(all.map((fact) => fact.id)).size).toBe(all.length)
    for (const fact of all) {
      expect(fact.period).toBe('2025')
      expect(sources[fact.sourceId].url).toMatch(/^https:\/\//)
    }
  })

  test('cacFigure returns a published figure and nothing otherwise', () => {
    expect(
      cacFigure(
        publishedCacFacts,
        'meals_for_kids/children_served_by_meals_for_kids',
      ),
    ).toEqual({ value: '1,097', year: 2025 })
    expect(cacFigure(publishedCacFacts, 'meals_for_kids/nothing')).toBe(
      undefined,
    )
  })

  test('values are whole numbers with their unit', () => {
    expect(formatCacValue(1096486.4, 'Pounds')).toBe('1,096,486 pounds')
    expect(formatCacValue(206768.67, 'Dollars')).toBe('$206,769')
    expect(formatCacValue(913738.666667, 'Number')).toBe('913,739')
  })
})
