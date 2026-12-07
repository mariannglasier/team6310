import type { CacFact, CacUnit } from '../../../services/explorerService'

// Test rows shaped like get_published_cac_facts, with the 2025 values the
// hosted edition published on December 6, 2026. The last rows are statistics
// the page deliberately does not show.
const rows: readonly [string, number, CacUnit][] = [
  ['eviction_prevention/evictions_prevented', 1108, 'Number'],
  ['homelessness_prevention/individuals_who_remained_housed', 2345, 'Number'],
  [
    'financial_assistance/amount_paid_through_financial_assistance',
    796416.64,
    'Dollars',
  ],
  ['mini_market/households_served_by_the_cac_mini_market', 2995, 'Number'],
  ['mini_market/visits_to_the_cac_mini_market', 36521, 'Number'],
  [
    'mini_market/pounds_of_food_provided_to_clients_by_the_cac_mini_market',
    1096486.4,
    'Pounds',
  ],
  [
    'mini_market/meals_provided_by_the_cac_mini_market',
    913738.666667,
    'Number',
  ],
  ['adult_education/total_students_in_adult_education_programs', 610, 'Number'],
  ['esol/students_enrolled_in_esol_classes', 521, 'Number'],
  ['computer_classes/students_in_computer_classes', 42, 'Number'],
  ['career_services/job_placements', 80, 'Number'],
  ['career_services/people_helped_by_career_services', 229, 'Number'],
  [
    'empowerment_center/event_participants_at_the_empowerment_center',
    432,
    'Number',
  ],
  ['canopy_thrift/households_served_by_cac_canopy_thrift', 2152, 'Number'],
  ['canopy_thrift/individuals_served_by_cac_canopy_thrift', 5501, 'Number'],
  [
    'canopy_thrift/dollar_amount_of_client_credits_used_at_cac_canopy_thrift',
    206768.67,
    'Dollars',
  ],
  ['meals_for_kids/children_served_by_meals_for_kids', 1097, 'Number'],
  ['tools_for_school/children_served_by_tools_for_school', 1090, 'Number'],
  ['teachers_closet/children_served_by_teachers_closet', 8660, 'Number'],
  [
    'hope_for_the_holidays/individuals_served_by_hope_for_the_holidays',
    1450,
    'Number',
  ],
  ['vita/federal_returns_prepared_through_the_vita_program', 590, 'Number'],
  ['vita/federal_refunds_through_the_vita_program', 582083, 'Dollars'],
  ['vita/total_tax_credits_earned_through_the_vita_program', 456469, 'Dollars'],
  ['vita/earned_income_credits_through_the_vita_program', 196721, 'Dollars'],
  [
    'canopy_thrift/money_from_cac_canopy_thrift_sales_including_taxes',
    386946.75,
    'Dollars',
  ],
  ['vita/tax_returns_through_the_vita_program', 503, 'Number'],
  ['coats_for_kids/children_served_by_coats_for_kids', 623, 'Number'],
  ['volunteering/total_number_of_volunteers', 526.333333, 'Number'],
]

export function cacFact(
  key: string,
  value: number,
  unit: CacUnit = 'Number',
  year = 2025,
): CacFact {
  const [serviceKey, factKey] = key.split('/')
  return { serviceKey, factKey, title: factKey, year, value, unit }
}

export const publishedCacFacts: readonly CacFact[] = rows.map(
  ([key, value, unit]) => cacFact(key, value, unit),
)
