import { render, screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter } from 'react-router'
import { beforeEach, expect, test, vi } from 'vitest'
import type {
  ExplorerCategorySummary,
  ExplorerStatistic,
} from '../../../services/explorerService'
import { publishedCacFacts } from './cacFactsFixture'
import { DataExplorerPage } from './DataExplorerPage'

const { loadCategories, loadStatistics, loadCacFacts } = vi.hoisted(() => ({
  loadCategories: vi.fn(),
  loadStatistics: vi.fn(),
  loadCacFacts: vi.fn(),
}))
vi.mock('../../../services/explorerService', async (importOriginal) => ({
  ...(await importOriginal<
    typeof import('../../../services/explorerService')
  >()),
  loadExplorerCategories: loadCategories,
  loadExplorerStatistics: loadStatistics,
  loadPublishedCacFacts: loadCacFacts,
}))

beforeEach(() => {
  loadCategories.mockReset().mockResolvedValue([])
  loadStatistics.mockReset().mockResolvedValue([])
  loadCacFacts.mockReset().mockResolvedValue(publishedCacFacts)
})

const foodStatistic: ExplorerStatistic = {
  key: 'atl_food_beverage_cpi_change',
  title: 'Food and beverage prices, year over year',
  description: 'How much more food costs than it did a year earlier.',
  contextNote: null,
  value: 3.6307,
  valueHigh: null,
  unit: 'percent_change',
  geography: 'Atlanta-Sandy Springs-Roswell, GA (metro area)',
  geographyCode: null,
  periodLabel: 'August 2026 compared with August 2025',
  sourceName: 'Federal Reserve Bank of St. Louis',
  sourceTitle: 'FRED Economic Data',
  sourceUrl: 'https://fred.stlouisfed.org/',
  lastCheckedAt: null,
  visualization: 'figure',
  visualizationConfig: {},
  isDerived: true,
  derivationNote: 'Latest divided by the prior year.',
  displayOrder: 1,
}

const withKey = (
  key: string,
  overrides: Partial<ExplorerStatistic> = {},
): ExplorerStatistic => ({
  ...foodStatistic,
  key,
  title: `Live ${key}`,
  description: `Description of ${key}.`,
  unit: 'percent',
  visualization: 'meter',
  isDerived: false,
  derivationNote: null,
  ...overrides,
})

function renderPage() {
  return render(
    <MemoryRouter>
      <DataExplorerPage />
    </MemoryRouter>,
  )
}

const topics = [
  'Housing',
  'Food',
  'Employment',
  'Clothing',
  'Youth',
  'Finances',
]

test('shows the six topics as tabs with Housing selected first', () => {
  renderPage()
  expect(
    screen.getByRole('heading', { level: 1, name: 'Explore our community' }),
  ).toBeInTheDocument()
  const tabs = screen.getAllByRole('tab')
  expect(tabs.map((tab) => tab.textContent)).toEqual(topics)
  expect(screen.getByRole('tab', { name: 'Housing' })).toHaveAttribute(
    'aria-selected',
    'true',
  )
  expect(
    screen.getByRole('heading', {
      level: 2,
      name: 'Pull into the neighborhood.',
    }),
  ).toBeInTheDocument()
  expect(screen.getByRole('tablist', { name: 'Topics' })).toBeInTheDocument()
  expect(document.querySelector('.topic-path__track span')).toBeNull()
  expect(screen.queryByRole('heading', { name: /Zoom out/ })).toBeNull()
})

test('arrow, Home and End keys move between tabs and focus follows', async () => {
  const user = userEvent.setup()
  renderPage()
  screen.getByRole('tab', { name: 'Housing' }).focus()
  await user.keyboard('{ArrowRight}')
  expect(screen.getByRole('tab', { name: 'Food' })).toHaveFocus()
  expect(screen.getByRole('tab', { name: 'Food' })).toHaveAttribute(
    'aria-selected',
    'true',
  )
  await user.keyboard('{End}')
  expect(screen.getByRole('tab', { name: 'Finances' })).toHaveFocus()
  await user.keyboard('{ArrowRight}')
  expect(screen.getByRole('tab', { name: 'Housing' })).toHaveFocus()
  await user.keyboard('{ArrowLeft}')
  expect(screen.getByRole('tab', { name: 'Finances' })).toHaveFocus()
})

test('Next moves to the following topic without marking a topic complete', async () => {
  const user = userEvent.setup()
  renderPage()
  const housing = screen.getByRole('tab', { name: 'Housing' })
  expect(housing).not.toHaveAttribute('data-visited')

  await user.click(screen.getByRole('button', { name: 'Next: Food' }))
  expect(screen.getByRole('tab', { name: 'Food' })).toHaveAttribute(
    'aria-selected',
    'true',
  )
  expect(screen.getByRole('tab', { name: 'Food' })).toHaveFocus()
  expect(housing).not.toHaveAttribute('data-visited')
  expect(housing).toHaveAttribute('aria-selected', 'false')

  await user.click(screen.getByRole('tab', { name: 'Finances' }))
  await user.click(screen.getByRole('button', { name: 'Back to Housing' }))
  expect(screen.getByRole('tab', { name: 'Housing' })).toHaveAttribute(
    'aria-selected',
    'true',
  )
})

test('each topic shows its scene headline and short description', async () => {
  const user = userEvent.setup()
  renderPage()
  expect(
    screen.getByRole('heading', { name: 'Pull into the neighborhood.' }),
  ).toBeInTheDocument()
  expect(
    screen.getByText(
      'Rent and utility bills arrive whether or not the money does.',
    ),
  ).toBeInTheDocument()
  await user.click(screen.getByRole('tab', { name: 'Finances' }))
  expect(
    screen.getByRole('heading', { name: 'Fill the jar.' }),
  ).toBeInTheDocument()
  expect(
    screen.getByText('Saving and borrowing show how tight household money is.'),
  ).toBeInTheDocument()
  expect(screen.getByRole('tabpanel')).toHaveAccessibleDescription(
    'Saving and borrowing show how tight household money is.',
  )
})

test('category wording from the database replaces the built-in copy', async () => {
  const published: ExplorerCategorySummary[] = [
    {
      key: 'housing',
      name: 'Housing and Utilities (staff wording)',
      shortLabel: 'Housing',
      description: 'Staff-approved housing description.',
      iconKey: 'house',
      displayOrder: 1,
      visualizationType: 'housing_windows',
      statisticCount: 0,
    },
  ]
  loadCategories.mockResolvedValue(published)
  renderPage()
  expect(
    await screen.findByText('Staff-approved housing description.'),
  ).toBeInTheDocument()
  expect(
    screen.queryByText('Housing and Utilities (staff wording)'),
  ).not.toBeInTheDocument()
  expect(screen.getAllByRole('tab')).toHaveLength(6)
})

test('the page still works when the database cannot be reached', async () => {
  loadCategories.mockRejectedValue(new Error('offline'))
  renderPage()
  expect(
    await screen.findByText(
      'Rent and utility bills arrive whether or not the money does.',
    ),
  ).toBeInTheDocument()
  expect(screen.getAllByRole('tab')).toHaveLength(6)
})

test('selecting a topic requests only that topic', async () => {
  const user = userEvent.setup()
  renderPage()
  screen.getByRole('tab', { name: 'Housing' }).focus()
  await user.keyboard('{ArrowRight}')
  await user.keyboard('{ArrowLeft}')
  expect(screen.getByRole('tab', { name: 'Housing' })).toHaveAttribute(
    'aria-selected',
    'true',
  )
  const requested = loadStatistics.mock.calls.map((call) => call[0])
  expect(requested).toContain('food')
  expect(requested.filter((key) => key === 'clothing')).toHaveLength(0)
})

test('a community statistic is blue and a CAC outcome is red until it is opened', async () => {
  const user = userEvent.setup()
  loadStatistics.mockImplementation(async (key: string) =>
    key === 'food' ? [foodStatistic] : [],
  )
  renderPage()
  await user.click(screen.getByRole('tab', { name: 'Food' }))
  const eggs = await screen.findByRole('button', { name: /Egg carton/ })
  const cereal = await screen.findByRole('button', { name: /Cereal/ })
  expect(eggs).toHaveAttribute('data-kind', 'community')
  expect(eggs).toHaveAttribute('data-reviewed', 'false')
  expect(cereal).toHaveAttribute('data-kind', 'cac')
  expect(cereal).toHaveTextContent('CAC')
  expect(document.querySelector('.scene-key__mark--community')).not.toBeNull()
  expect(document.querySelector('.scene-key__mark--cac')).not.toBeNull()
  expect(screen.getByText(/CAC impact/)).toBeInTheDocument()
  expect(screen.getByText(/^Community$/)).toBeInTheDocument()
  expect(screen.queryByText(/green check/i)).toBeNull()
})

test('closing a food statistic leaves it unchecked until it is added to the cart', async () => {
  const user = userEvent.setup()
  loadStatistics.mockImplementation(async (key: string) =>
    key === 'food' ? [foodStatistic] : [],
  )
  renderPage()
  await user.click(screen.getByRole('tab', { name: 'Food' }))
  const eggs = await screen.findByRole('button', { name: /Egg carton/ })
  await user.click(eggs)
  const dialog = screen.getByRole('dialog')
  expect(within(dialog).getByText('+3.6%')).toBeInTheDocument()
  expect(within(dialog).queryByText(/How it is calculated/)).toBeNull()
  expect(
    within(dialog).getByText('August 2026 compared with August 2025'),
  ).toBeInTheDocument()
  expect(
    within(dialog).getByRole('link', {
      name: /Federal Reserve Bank of St\. Louis/,
    }),
  ).toHaveAttribute('href', 'https://fred.stlouisfed.org/')
  await user.click(within(dialog).getByRole('button', { name: 'Close' }))
  expect(screen.queryByRole('dialog')).toBeNull()
  expect(eggs).toHaveAttribute('data-reviewed', 'false')
  expect(document.querySelector('.food-flyer')).toBeNull()

  await user.click(eggs)
  await user.click(screen.getByRole('button', { name: 'Add to cart' }))
  expect(eggs).toHaveAttribute('data-reviewed', 'true')
  expect(eggs).toHaveTextContent('✓')
  expect(screen.queryByRole('dialog')).toBeNull()
  const flyer = document.querySelector('.food-flyer[data-slot="atl-food"]')
  expect(flyer).toHaveClass('is-flying')
  expect(eggs).toBeInTheDocument()
  expect(document.querySelector('.food-shopper')).toHaveAttribute(
    'data-leaving',
    'false',
  )
})

test('Sandy Springs and Dunwoody share one popup and a missing side is left out', async () => {
  const user = userEvent.setup()
  loadStatistics.mockImplementation(async (key: string) =>
    key === 'housing'
      ? [
          withKey('sandy_springs_renter_cost_burden', {
            value: 44.7,
            geography: 'Sandy Springs, GA (city)',
          }),
          withKey('dunwoody_renter_cost_burden', {
            value: 51.8,
            geography: 'Dunwoody, GA (city)',
          }),
        ]
      : [],
  )
  renderPage()
  const house = await screen.findByRole('button', { name: /Yellow house/ })
  expect(
    screen.queryByRole('button', { name: /Peach house/ }),
  ).not.toBeInTheDocument()
  await user.click(house)
  const dialog = screen.getByRole('dialog')
  expect(
    within(dialog).getByRole('heading', { name: 'Sandy Springs' }),
  ).toBeInTheDocument()
  expect(
    within(dialog).getByRole('heading', { name: 'Dunwoody' }),
  ).toBeInTheDocument()
  expect(within(dialog).getByText('44.7%')).toBeInTheDocument()
  expect(within(dialog).getByText('51.8%')).toBeInTheDocument()
})

test('employment documents are checked off on the monitor to-do list', async () => {
  const user = userEvent.setup()
  loadStatistics.mockImplementation(async (key: string) =>
    key === 'employment'
      ? [
          withKey('us_poverty_rate', { value: 11.8 }),
          withKey('atl_unemployment_rate', { value: 3.9 }),
        ]
      : [],
  )
  renderPage()
  await user.click(screen.getByRole('tab', { name: 'Employment' }))
  const todo = await screen.findByRole('list', { name: 'To-do list' })
  const national = within(todo).getByRole('button', { name: /U\.S\. poverty/ })
  expect(national).toHaveAttribute('data-kind', 'community')
  expect(
    within(todo).getByRole('button', { name: /Job placements/ }),
  ).toHaveAttribute('data-kind', 'cac')
  const total = within(todo).getAllByRole('button').length
  expect(screen.getByText(`0 of ${total} done`)).toBeInTheDocument()

  await user.click(national)
  await user.click(screen.getByRole('button', { name: 'Done' }))
  expect(national).toHaveAttribute('data-reviewed', 'true')
  expect(national).toHaveAccessibleName(/reviewed/)
  expect(national).toHaveFocus()
  expect(screen.getByText(`1 of ${total} done`)).toBeInTheDocument()
})

test('poverty figures from the former zoom-out section open in their topics', async () => {
  const user = userEvent.setup()
  loadStatistics.mockImplementation(async (key: string) => {
    if (key === 'employment') {
      return [
        withKey('sandy_springs_poverty_rate', { value: 8.5 }),
        withKey('dunwoody_poverty_rate', { value: 6.1 }),
        withKey('us_poverty_rate', { value: 11.8 }),
      ]
    }
    if (key === 'youth') {
      return [
        withKey('sandy_springs_child_poverty_rate', { value: 10.1 }),
        withKey('fulton_child_poverty_rate', {
          value: 12.8,
          geography: 'Fulton County, GA',
        }),
      ]
    }
    return []
  })
  renderPage()
  expect(screen.queryByRole('heading', { name: /Zoom out/ })).toBeNull()
  await user.click(screen.getByRole('tab', { name: 'Employment' }))
  await user.click(await screen.findByRole('button', { name: /Local poverty/ }))
  const poverty = screen.getByRole('dialog')
  expect(
    within(poverty).getByRole('heading', { name: 'Sandy Springs' }),
  ).toBeInTheDocument()
  expect(
    within(poverty).getByRole('heading', { name: 'Dunwoody' }),
  ).toBeInTheDocument()
  await user.click(within(poverty).getByRole('button', { name: 'Close' }))
  await user.click(screen.getByRole('button', { name: /U\.S\. poverty/ }))
  const national = screen.getByRole('dialog')
  expect(
    within(national).getByRole('heading', { name: 'United States' }),
  ).toBeInTheDocument()
  expect(
    within(national).queryByRole('heading', { name: 'Dunwoody' }),
  ).toBeNull()

  await user.click(screen.getByRole('tab', { name: 'Youth' }))
  expect(
    await screen.findByRole('button', { name: /Building blocks/ }),
  ).toBeInTheDocument()
  expect(screen.getByRole('button', { name: /Ball/ })).toBeInTheDocument()
  expect(
    screen.queryByRole('button', { name: /Crayons/ }),
  ).not.toBeInTheDocument()
})

test('a car arrives only after every house on screen has been opened', async () => {
  const user = userEvent.setup()
  loadStatistics.mockImplementation(async (key: string) =>
    key === 'housing'
      ? [withKey('sandy_springs_renter_cost_burden', { value: 44.7 })]
      : [],
  )
  renderPage()
  const scene = screen.getByRole('img', {
    name: 'A neighborhood street lined with houses',
  })
  expect(scene.querySelector('.housing-car')).toHaveAttribute(
    'data-arrived',
    'false',
  )
  const houses = [/Yellow house/, /White house/, /Brown house/, /Gray house/]
  for (const name of houses) {
    await user.click(await screen.findByRole('button', { name }))
    await user.click(screen.getByRole('button', { name: 'Done' }))
  }
  expect(scene.querySelector('.housing-car')).toHaveAttribute(
    'data-arrived',
    'true',
  )
})

test('the money jar fills as each bill is opened and is full at the end', async () => {
  const user = userEvent.setup()
  loadStatistics.mockImplementation(async (key: string) =>
    key === 'finances'
      ? [
          withKey('us_personal_saving_rate', { value: 3.8 }),
          withKey('us_consumer_loan_delinquency_rate', { value: 2.6 }),
        ]
      : [],
  )
  renderPage()
  await user.click(screen.getByRole('tab', { name: 'Finances' }))
  const meter = await screen.findByRole('meter', { name: 'Money jar' })
  await waitFor(() => expect(meter).toHaveAttribute('aria-valuemax', '6'))
  expect(meter).toHaveAttribute('aria-valuenow', '0')
  expect(meter).toHaveAttribute('data-full', 'false')

  await user.click(screen.getByRole('button', { name: /One-dollar bill/ }))
  await user.click(screen.getByRole('button', { name: 'Done' }))
  expect(meter).toHaveAttribute('aria-valuenow', '1')

  for (const name of [
    /Five-dollar bill/,
    /Ten-dollar bill/,
    /Twenty-dollar bill/,
    /Fifty-dollar bill/,
    /Hundred-dollar bill/,
  ]) {
    await user.click(screen.getByRole('button', { name }))
    await user.click(screen.getByRole('button', { name: 'Done' }))
  }
  expect(meter).toHaveAttribute('aria-valuenow', '6')
  expect(meter).toHaveAttribute('data-full', 'true')
  expect(document.querySelectorAll('.scene-cash').length).toBeGreaterThan(0)
})

async function openEveryObject(
  user: ReturnType<typeof userEvent.setup>,
  confirm: string,
) {
  const objects = await screen.findAllByRole('button', {
    name: /community statistic|CAC outcome/,
  })
  for (const object of objects) {
    await user.click(object)
    await user.click(screen.getByRole('button', { name: confirm }))
  }
}

test('finishing a topic plays its finale', async () => {
  const user = userEvent.setup()
  loadStatistics.mockImplementation(async (key: string) =>
    key === 'food'
      ? [foodStatistic]
      : key === 'employment'
        ? [withKey('us_poverty_rate', { value: 11.8 })]
        : [],
  )
  renderPage()

  await user.click(screen.getByRole('tab', { name: 'Food' }))
  const shopper = document.querySelector('.food-shopper')
  expect(shopper).toHaveAttribute('data-leaving', 'false')
  await openEveryObject(user, 'Add to cart')
  expect(shopper).toHaveAttribute('data-leaving', 'true')

  await user.click(screen.getByRole('tab', { name: 'Employment' }))
  await openEveryObject(user, 'Done')
  expect(screen.getByText(/^All \d+ done!$/)).toBeInTheDocument()
  expect(
    screen.getByRole('img', { name: /closed her laptop/ }),
  ).toHaveAttribute('data-complete', 'true')

  await user.click(screen.getByRole('tab', { name: 'Clothing' }))
  expect(
    screen.getByRole('img', { name: /deciding what to wear/ }),
  ).toBeInTheDocument()
  await openEveryObject(user, 'Done')
  expect(
    screen.getByRole('img', { name: /celebrates in her new shirt/ }),
  ).toHaveAttribute('data-complete', 'true')

  await user.click(screen.getByRole('tab', { name: 'Youth' }))
  await openEveryObject(user, 'Done')
  expect(
    screen.getByRole('img', { name: /child cheers with balloons/ }),
  ).toHaveAttribute('data-complete', 'true')
  expect(document.querySelectorAll('.scene-confetti').length).toBeGreaterThan(0)
})

test('an opened statistic stays checked when the visitor changes topics', async () => {
  const user = userEvent.setup()
  loadStatistics.mockImplementation(async (key: string) =>
    key === 'food' ? [foodStatistic] : [],
  )
  renderPage()
  await user.click(screen.getByRole('tab', { name: 'Food' }))
  await user.click(await screen.findByRole('button', { name: /Egg carton/ }))
  await user.click(screen.getByRole('button', { name: 'Add to cart' }))
  await user.click(screen.getByRole('tab', { name: 'Housing' }))
  await user.click(screen.getByRole('tab', { name: 'Food' }))
  expect(
    await screen.findByRole('button', { name: /Egg carton/ }),
  ).toHaveAttribute('data-reviewed', 'true')
})

test('a topic with nothing published says so and draws no objects', async () => {
  loadCacFacts.mockResolvedValue([])
  renderPage()
  expect(
    await screen.findByText(
      'No published figures are available for this topic yet.',
    ),
  ).toBeInTheDocument()
  expect(
    screen.queryByRole('button', { name: /Yellow house/ }),
  ).not.toBeInTheDocument()
  expect(screen.queryByRole('heading', { name: /Zoom out/ })).toBeNull()
})

test('a statistics failure offers Retry and still shows published CAC outcomes', async () => {
  const user = userEvent.setup()
  let foodCalls = 0
  loadStatistics.mockImplementation(async (key: string) => {
    if (key !== 'food') return []
    foodCalls += 1
    if (foodCalls === 1) throw new Error('down')
    return [foodStatistic]
  })
  renderPage()
  await user.click(screen.getByRole('tab', { name: 'Food' }))
  const alert = await screen.findByRole('alert')
  expect(alert).toHaveTextContent(
    'Live statistics could not be loaded right now.',
  )
  expect(
    await screen.findByRole('button', { name: /Cereal/ }),
  ).toBeInTheDocument()
  expect(screen.queryByRole('button', { name: /Egg carton/ })).toBeNull()
  await user.click(within(alert).getByRole('button', { name: 'Retry' }))
  expect(
    await screen.findByRole('button', { name: /Egg carton/ }),
  ).toBeInTheDocument()
})

test('a CAC outcomes failure offers Retry and leaves community statistics usable', async () => {
  const user = userEvent.setup()
  let calls = 0
  loadCacFacts.mockImplementation(async () => {
    calls += 1
    if (calls === 1) throw new Error('down')
    return publishedCacFacts
  })
  loadStatistics.mockImplementation(async (key: string) =>
    key === 'housing'
      ? [withKey('sandy_springs_renter_cost_burden', { value: 44.7 })]
      : [],
  )
  renderPage()
  const alert = await screen.findByRole('alert')
  expect(alert).toHaveTextContent('CAC outcomes could not be loaded right now.')
  expect(
    await screen.findByRole('button', { name: /Yellow house/ }),
  ).toBeInTheDocument()
  expect(screen.queryByRole('button', { name: /White house/ })).toBeNull()
  await user.click(within(alert).getByRole('button', { name: 'Retry' }))
  expect(
    await screen.findByRole('button', { name: /White house/ }),
  ).toBeInTheDocument()
})
