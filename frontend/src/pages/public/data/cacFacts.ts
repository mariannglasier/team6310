// CAC outcome facts for the Explore Data topics.
//
// Each topic lists which published CAC statistics it shows, by
// `service_key/fact_key`, and the sentence that follows the figure. The values
// always come from the newest published content edition (see
// `loadPublishedCacFacts`); the wording here only describes the statistic.
//
// Statistics whose meaning is unclear in CAC's workbook are deliberately not
// used: Coats for Kids (a goal or a count?), Canopy Thrift sales (+taxes), the
// volunteer figures, and VITA "tax returns" versus the federal and state
// return counts.
import type { CacFact, CacUnit } from '../../../services/explorerService'
import type { CategoryId, ExplorerFact } from './dataExplorerContent'

interface CacFactSpec {
  /** `service_key/fact_key` of a published CAC statistic. */
  readonly key: string
  /** Continues the sentence that starts with the figure. */
  readonly label: string
}

export const CAC_FACT_SPECS: Readonly<
  Record<CategoryId, readonly CacFactSpec[]>
> = {
  housing: [
    {
      key: 'eviction_prevention/evictions_prevented',
      label:
        'households had an eviction prevented through CAC financial assistance.',
    },
    {
      key: 'homelessness_prevention/individuals_who_remained_housed',
      label:
        'individuals kept a roof to live under through CAC financial assistance.',
    },
    {
      key: 'financial_assistance/amount_paid_through_financial_assistance',
      label: 'was paid out through CAC financial assistance.',
    },
  ],
  food: [
    {
      key: 'mini_market/households_served_by_the_cac_mini_market',
      label: 'households were served by CAC food assistance.',
    },
    {
      key: 'mini_market/visits_to_the_cac_mini_market',
      label: 'visits were made to the CAC Mini-Market.',
    },
    {
      key: 'mini_market/pounds_of_food_provided_to_clients_by_the_cac_mini_market',
      label: 'of food was provided to CAC clients.',
    },
    {
      key: 'mini_market/meals_provided_by_the_cac_mini_market',
      label: 'meals were provided through CAC food assistance.',
    },
  ],
  employment: [
    {
      key: 'adult_education/total_students_in_adult_education_programs',
      label: 'students (unduplicated) took part in CAC adult education.',
    },
    {
      key: 'esol/students_enrolled_in_esol_classes',
      label:
        'students were in CAC English as a Second or Other Language (ESOL) classes.',
    },
    {
      key: 'computer_classes/students_in_computer_classes',
      label: 'students were in CAC computer classes.',
    },
    {
      key: 'career_services/job_placements',
      label: 'job placements were recorded by the CAC Empowerment Center.',
    },
    {
      key: 'career_services/people_helped_by_career_services',
      label: 'people were helped by CAC Career Services.',
    },
    {
      key: 'empowerment_center/event_participants_at_the_empowerment_center',
      label: 'people took part in events through the CAC Empowerment Center.',
    },
  ],
  clothing: [
    {
      key: 'canopy_thrift/households_served_by_cac_canopy_thrift',
      label: 'households (unduplicated) were served through CAC clothing.',
    },
    {
      key: 'canopy_thrift/individuals_served_by_cac_canopy_thrift',
      label: 'individuals were served through CAC clothing.',
    },
    {
      key: 'canopy_thrift/dollar_amount_of_client_credits_used_at_cac_canopy_thrift',
      label: 'in thrift credit for CAC clients.',
    },
  ],
  youth: [
    {
      key: 'meals_for_kids/children_served_by_meals_for_kids',
      label: 'children were served by CAC Meals for Kids.',
    },
    {
      key: 'tools_for_school/children_served_by_tools_for_school',
      label: 'children were served by CAC School Supply.',
    },
    {
      key: 'teachers_closet/children_served_by_teachers_closet',
      label: 'children were counted through CAC’s Teacher’s Closet.',
    },
    {
      key: 'hope_for_the_holidays/individuals_served_by_hope_for_the_holidays',
      label: 'individuals were served by CAC Hope for the Holidays.',
    },
  ],
  finances: [
    {
      key: 'vita/federal_returns_prepared_through_the_vita_program',
      label:
        'federal tax returns were prepared through CAC’s Volunteer Income Tax Assistance (VITA) program.',
    },
    {
      key: 'vita/federal_refunds_through_the_vita_program',
      label: 'in federal refunds came through CAC’s VITA program.',
    },
    {
      key: 'vita/total_tax_credits_earned_through_the_vita_program',
      label:
        'in earned income, child and education credits (combined) came through CAC’s VITA program.',
    },
    {
      key: 'vita/earned_income_credits_through_the_vita_program',
      label: 'in Earned Income Credit came through CAC’s VITA program.',
    },
  ],
}

const whole = new Intl.NumberFormat('en-US', { maximumFractionDigits: 0 })

/** Whole-number display with its unit; the database keeps the exact value. */
export function formatCacValue(value: number, unit: CacUnit): string {
  switch (unit) {
    case 'Dollars':
      return `$${whole.format(value)}`
    case 'Pounds':
      return `${whole.format(value)} pounds`
    case 'Number':
      return whole.format(value)
  }
}

/** The most recent year's row for a statistic, or undefined when it has none. */
export function latestFact(
  facts: readonly CacFact[],
  key: string,
): CacFact | undefined {
  let latest: CacFact | undefined
  for (const fact of facts) {
    if (
      `${fact.serviceKey}/${fact.factKey}` === key &&
      (!latest || fact.year > latest.year)
    ) {
      latest = fact
    }
  }
  return latest
}

function toFact(fact: CacFact, label: string): ExplorerFact {
  return {
    id: `cac-${fact.serviceKey}-${fact.factKey}`.replaceAll('_', '-'),
    value: formatCacValue(fact.value, fact.unit),
    label,
    geography: 'CAC clients',
    period: String(fact.year),
    sourceId: 'cacOutcomes',
  }
}

/** Facts for the statistics that are published; a missing one is left out, never invented. */
export function buildCacFacts(
  facts: readonly CacFact[],
  specs: readonly CacFactSpec[],
): readonly ExplorerFact[] {
  return specs.flatMap((spec) => {
    const fact = latestFact(facts, spec.key)
    return fact ? [toFact(fact, spec.label)] : []
  })
}

export function cacFactsFor(
  facts: readonly CacFact[],
  category: CategoryId,
): readonly ExplorerFact[] {
  return buildCacFacts(facts, CAC_FACT_SPECS[category])
}

/** "1,097" for a published statistic, or undefined when none is published. */
export function cacFigure(
  facts: readonly CacFact[],
  key: string,
): { value: string; year: number } | undefined {
  const fact = latestFact(facts, key)
  return fact
    ? { value: formatCacValue(fact.value, fact.unit), year: fact.year }
    : undefined
}
