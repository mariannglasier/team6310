// Content for the Explore Data page (`/data`).
//
// Facts on this page come from only two places:
//   * CAC's own outcome totals from the newest published content edition,
//     the CAC facts staff publish through the CMS (see `cacFacts.ts`), and
//   * published statistics from official APIs, read from the database.
// Nothing is hand-entered here. A scene object appears only when the figure
// it opens is published.

export type CategoryId =
  'housing' | 'food' | 'employment' | 'clothing' | 'youth' | 'finances'

export type SourceId = 'cacOutcomes'

export interface SourceRef {
  readonly name: string
  readonly title: string
  readonly url: string
}

export const sources: Readonly<Record<SourceId, SourceRef>> = {
  cacOutcomes: {
    name: 'Community Assistance Center',
    title: 'Program outcomes (CAC records)',
    url: 'https://ourcac.org/',
  },
}

/** A CAC outcome figure shown in a statistic popup. */
export interface ExplorerFact {
  readonly id: string
  /** Display value, including its unit when it has one. */
  readonly value: string
  /** What the value measures. */
  readonly label: string
  readonly geography: string
  readonly period: string
  readonly sourceId: SourceId
}

export interface CategoryContent {
  readonly id: CategoryId
  /** Short tab label. */
  readonly label: string
  /** Full topic name used for the panel's accessible name. */
  readonly topic: string
  /** Approved category name (design/ui-spec.md 9A). */
  readonly name: string
  /** One-sentence description shown under the topic heading. */
  readonly description: string
  /** Scene headline shown above the illustration. */
  readonly heading: string
  /** Accessible name for the illustrated scene. */
  readonly sceneLabel: string
}

export const categories: readonly CategoryContent[] = [
  {
    id: 'housing',
    label: 'Housing',
    topic: 'Housing and utilities',
    name: 'Housing & Utility Security',
    description: 'Rent and utility bills arrive whether or not the money does.',
    heading: 'Pull into the neighborhood.',
    sceneLabel: 'A neighborhood of houses',
  },
  {
    id: 'food',
    label: 'Food',
    topic: 'Food and nutrition',
    name: 'Food & Nutrition',
    description: 'Prices move while a budget stays put.',
    heading: "It's Grocery Day!",
    sceneLabel: 'Grocery shelves and a shopping cart',
  },
  {
    id: 'employment',
    label: 'Employment',
    topic: 'Employment and adult education',
    name: 'Employment & Adult Education',
    description: 'Education shapes who finds work and what it pays.',
    heading: 'Another day in the office.',
    sceneLabel: 'An office with a desk and chair',
  },
  {
    id: 'clothing',
    label: 'Clothing',
    topic: 'Essential goods and clothing',
    name: 'Essential Goods & Clothing',
    description:
      'Clothes carry people into interviews, classrooms, and cold mornings.',
    heading: 'Choose what to wear.',
    sceneLabel: 'A closet of clothes',
  },
  {
    id: 'youth',
    label: 'Youth',
    topic: 'Childcare and youth',
    name: 'Childcare & Youth Needs',
    description: 'Every child needs the same basics, all year round.',
    heading: 'The playroom is open.',
    sceneLabel: 'A daycare playroom',
  },
  {
    id: 'finances',
    label: 'Finances',
    topic: 'Financial literacy and taxes',
    name: 'Financial Literacy & Tax Credits',
    description: 'Saving and borrowing show how tight household money is.',
    heading: 'Fill the jar.',
    sceneLabel: 'A money jar and cash',
  },
]
