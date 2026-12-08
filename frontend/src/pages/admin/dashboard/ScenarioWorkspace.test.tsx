import { uploadScenarioImage } from '../../../services/scenarioImages'
import { render, screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { beforeEach, expect, test, vi } from 'vitest'
import { ScenarioWorkspace } from './ScenarioWorkspace'
import * as cms from '../../../services/cms'
vi.mock('../../../services/cms')
vi.mock('../../../services/scenarioImages', () => ({
  uploadScenarioImage: vi.fn(),
  scenarioImageUrl: vi.fn(async () => 'https://example.test/scenario.png'),
}))
const edition = {
  versionId: 'source',
  versionNumber: 3,
  status: 'published',
  createdAt: null,
  publishedAt: null,
  changeSummary: null,
}
const content: cms.CmsContent = {
  workspace: {
    version_id: 'draft',
    source_version: 'source',
    name: 'Workshop',
    revision: 0,
    updated_at: '',
  },
  scenarios: [
    {
      scenario_id: 'scenario',
      title: 'Rent',
      description: 'Rent decision',
      category_id: 'housing',
      persona_intent: 'alex',
      schedule_type: 'scheduled',
      default_day: 4,
    },
  ],
  personas: [
    {
      persona_id: 'alex',
      version_id: 'draft',
      name: 'Alex',
      description: null,
      general_starting_balance: null,
      weekly_income: 0,
      starting_job_id: null,
      has_english_skills: null,
      has_computer_skills: null,
    },
  ],
  expenses: [],
  categories: [{ category_id: 'housing', name: 'Housing' }],
}
beforeEach(() => {
  vi.resetAllMocks()
  vi.mocked(cms.readNumericalOverview).mockResolvedValue([])
  HTMLDialogElement.prototype.showModal = function () {
    this.setAttribute('open', '')
  }
  HTMLDialogElement.prototype.close = function () {
    this.removeAttribute('open')
  }
  vi.mocked(cms.listCmsDrafts).mockResolvedValue([content.workspace])
  vi.mocked(cms.readCmsDraft).mockResolvedValue(content)
})
async function open() {
  const user = userEvent.setup()
  render(<ScenarioWorkspace editions={[edition]} />)
  await screen.findByRole('button', { name: 'Workshop' })
  await user.click(screen.getByRole('button', { name: 'Workshop' }))
  await screen.findByRole('button', { name: /^Rent/ })
  return user
}
test('saves the six shared bill days from edition settings', async () => {
  const user = await open()
  await user.click(screen.getByRole('tab', { name: 'Edition settings' }))
  const days = [1, 3, 8, 12, 22, 30]
  for (const [index, day] of days.entries()) {
    await user.type(
      screen.getByRole('spinbutton', {
        name: new RegExp('Bill day ' + (index + 1)),
      }),
      String(day),
    )
  }
  vi.mocked(cms.setCmsBillCalendar).mockResolvedValue(1)
  vi.mocked(cms.readCmsDraft).mockResolvedValue({
    ...content,
    bill_days: days,
    workspace: { ...content.workspace, revision: 1 },
  })
  await user.click(screen.getByRole('button', { name: 'Save bill days' }))
  await screen.findByText('Bill calendar saved.')
  expect(cms.setCmsBillCalendar).toHaveBeenCalledWith('draft', 0, days)
})

test('linked recaps display the expense schedule and open the corresponding expense', async () => {
  vi.mocked(cms.readCmsDraft).mockResolvedValue({
    ...content,
    bill_days: [1, 3, 8, 12, 22, 30],
    bill_links: [
      { scenario_id: 'scenario', expense_id: 'expense', version_id: 'draft' },
    ],
    expenses: [
      {
        expense_id: 'expense',
        persona_id: 'alex',
        version_id: 'draft',
        name: 'Rent bill',
        amount: 50,
        late_fee_amount: 5,
        first_due_day: 4,
        repeat_interval_days: null,
        scheduled_bill_day: 12,
      },
    ],
  })
  const user = await open()
  await user.click(
    screen.getByRole('button', { name: /^Rent.*Scheduled for Day 12/ }),
  )
  expect(screen.queryByLabelText(/^Schedule type/)).toBeNull()
  expect(screen.getByLabelText(/^Scenario description/)).toBeEnabled()
  await user.click(
    screen.getByRole('button', { name: 'Edit bill in persona expenses' }),
  )
  expect(screen.getByRole('combobox', { name: 'Bill schedule' })).toHaveValue(
    '12',
  )
  expect(screen.queryByLabelText(/^First due day/)).toBeNull()
  expect(screen.queryByLabelText(/^Scenario description/)).toBeNull()
  expect(
    screen.getAllByText('Scheduled for Day 12', { exact: true }),
  ).toHaveLength(1)
  await user.click(
    screen.getByRole('button', { name: 'Go to linked scenario' }),
  )
  expect(screen.getByRole('heading', { name: 'Bill recap' })).toHaveFocus()
})
test('starts a recap from a saved expense and links it only when saved', async () => {
  const expense = {
    expense_id: 'expense',
    persona_id: 'alex',
    version_id: 'draft',
    name: 'Rent bill',
    amount: 50,
    late_fee_amount: 5,
    first_due_day: 4,
    repeat_interval_days: null,
  }
  vi.mocked(cms.readCmsDraft).mockResolvedValue({
    ...content,
    expenses: [expense],
    bill_links: [],
  })
  const user = await open()
  await user.click(screen.getByRole('tab', { name: /Personas/ }))
  await user.click(screen.getByRole('button', { name: /^Alex Starting/ }))
  const billName = screen.getByText('Rent bill', { exact: true })
  expect(billName.closest('details')).not.toHaveAttribute('open')
  await user.click(billName)
  const create = screen.getByRole('button', { name: 'Create linked scenario' })
  expect(create.closest('details')).toHaveAttribute('open')
  const expenseName = screen.getByLabelText(/^Expense name/)
  await user.type(expenseName, ' changed')
  expect(create).toBeDisabled()
  expect(create).toHaveAccessibleDescription(
    'Save pending persona changes before creating a linked scenario.',
  )
  await user.clear(expenseName)
  await user.type(expenseName, 'Rent bill')
  expect(create).toBeEnabled()
  await user.click(
    screen.getByRole('button', { name: 'About Create linked scenario' }),
  )
  expect(screen.getByRole('note')).toHaveTextContent(
    'Saving creates a bill recap',
  )
  await user.click(
    screen.getByRole('button', { name: 'Create linked scenario' }),
  )
  expect(screen.getByRole('heading', { name: 'Bill recap' })).toHaveFocus()
  expect(screen.queryByLabelText(/^Schedule type/)).toBeNull()
  expect(cms.saveCmsScenario).not.toHaveBeenCalled()

  await user.selectOptions(screen.getByLabelText(/^Category/), 'housing')
  await user.type(screen.getByLabelText(/^Scenario description/), 'Rent recap')
  vi.mocked(cms.saveCmsScenario).mockResolvedValue({
    scenario_id: 'recap',
    revision: 1,
  })
  vi.mocked(cms.readCmsDraft).mockResolvedValue({
    ...content,
    workspace: { ...content.workspace, revision: 1 },
    scenarios: [
      { ...content.scenarios[0], scenario_id: 'recap', title: 'Rent bill' },
    ],
    expenses: [expense],
    bill_links: [
      { scenario_id: 'recap', expense_id: 'expense', version_id: 'draft' },
    ],
  })
  await user.click(screen.getByRole('button', { name: 'Save bill recap' }))
  await screen.findByText('Saved and reloaded from the database.')
  expect(cms.saveCmsScenario).toHaveBeenCalledWith(
    'draft',
    0,
    expect.any(String),
    null,
    expect.objectContaining({ title: 'Rent bill', description: 'Rent recap' }),
    'expense',
  )
})

test('reopens without creating, filters personas, and preserves unsaved edits on cancelled navigation', async () => {
  const user = await open()
  expect(cms.createCmsDraft).not.toHaveBeenCalled()
  await user.click(
    screen.getByText('Advanced scenario filters', { exact: true }),
  )
  await user.selectOptions(
    screen.getByLabelText(/^Filter by persona/),
    'general',
  )
  expect(screen.queryByRole('button', { name: /^Rent/ })).toBeNull()
  await user.selectOptions(screen.getByLabelText(/^Filter by persona/), 'alex')
  await user.click(screen.getByRole('button', { name: /^Rent/ }))
  await user.type(screen.getByLabelText(/^Scenario title/), ' changed')
  await user.click(screen.getByRole('button', { name: 'New scenario' }))
  await user.click(screen.getByRole('button', { name: 'Keep editing' }))
  expect(screen.getByLabelText(/^Scenario title/)).toHaveValue('Rent changed')
})
test('saves selected edition/revision and confirms persisted reload', async () => {
  const user = await open()
  await user.click(screen.getByRole('button', { name: /^Rent/ }))
  await user.type(screen.getByLabelText(/^Scenario title/), ' updated')
  vi.mocked(cms.saveCmsScenario).mockResolvedValue({
    scenario_id: 'scenario',
    revision: 1,
  })
  vi.mocked(cms.readCmsDraft).mockResolvedValue({
    ...content,
    workspace: { ...content.workspace, revision: 1 },
    scenarios: [{ ...content.scenarios[0], title: 'Rent updated' }],
  })
  await user.click(screen.getByRole('button', { name: 'Save Changes' }))
  await screen.findByText('Saved and reloaded from the database.')
  expect(cms.saveCmsScenario).toHaveBeenCalledWith(
    'draft',
    0,
    expect.any(String),
    'scenario',
    expect.objectContaining({ title: 'Rent updated' }),
  )
  expect(screen.getByLabelText(/^Scenario title/)).toHaveValue('Rent updated')
})
test('failed save keeps entered content and offers no publication controls', async () => {
  const user = await open()
  await user.click(screen.getByRole('button', { name: 'New scenario' }))
  await user.type(screen.getByLabelText(/^Scenario title/), 'New')
  await user.type(screen.getByLabelText(/^Scenario description/), 'Decision')
  await user.selectOptions(screen.getByLabelText(/^Category/), 'housing')
  vi.mocked(cms.saveCmsScenario).mockRejectedValue(new Error('Draft changed.'))
  await user.click(screen.getByRole('button', { name: 'Save Changes' }))
  const errorDialog = await screen.findByRole('dialog', {
    name: 'CMS action failed',
  })
  expect(errorDialog).toHaveAccessibleDescription('Draft changed.')
  await user.click(within(errorDialog).getByRole('button', { name: 'Close' }))
  expect(screen.getByLabelText(/^Scenario title/)).toHaveValue('New')
  expect(screen.queryByRole('button', { name: /publish/i })).toBeNull()
})

test('creation fields only appear in dialog; scheduling toggles its day', async () => {
  const user = await open()
  expect(screen.getByLabelText(/^Draft name/)).not.toBeVisible()
  await user.click(screen.getByRole('button', { name: 'Create new draft' }))
  expect(screen.getByRole('dialog', { name: 'Create draft' })).toBeVisible()
  await user.click(screen.getByRole('button', { name: 'Cancel' }))
  await user.click(screen.getByRole('button', { name: 'New scenario' }))
  expect(screen.getByLabelText(/^Default day/)).toBeDisabled()
  await user.selectOptions(screen.getByLabelText(/^Schedule type/), 'scheduled')
  expect(screen.getByLabelText(/^Default day/)).toBeEnabled()
  await user.click(screen.getByRole('button', { name: 'Add choice' }))
  await user.click(screen.getByText('New choice', { exact: true }))
  await user.type(screen.getByLabelText(/^Choice 1 text/), 'Pay')
  await user.click(screen.getByRole('button', { name: 'Add choice' }))
  expect(screen.queryByRole('button', { name: /Move choice/ })).toBeNull()
  await user.click(screen.getByRole('button', { name: 'Remove choice 1' }))
  expect(screen.queryByText('Pay', { exact: true })).toBeNull()
})

test('draft deletion requires named confirmation and clears the active workspace', async () => {
  const user = await open()
  vi.mocked(cms.deleteCmsDraft).mockResolvedValue()
  await user.click(screen.getByRole('button', { name: 'Delete Workshop' }))
  expect(
    screen.getByRole('dialog', { name: 'Delete draft?' }),
  ).toHaveTextContent('Workshop')
  expect(cms.deleteCmsDraft).not.toHaveBeenCalled()
  await user.click(screen.getByRole('button', { name: 'Cancel' }))
  expect(cms.deleteCmsDraft).not.toHaveBeenCalled()
  await user.click(screen.getByRole('button', { name: 'Delete Workshop' }))
  vi.mocked(cms.listCmsDrafts).mockResolvedValue([])
  await user.click(screen.getByRole('button', { name: 'Delete draft' }))
  await screen.findByText('Draft deleted.')
  expect(cms.deleteCmsDraft).toHaveBeenCalledWith('draft', 0)
  expect(screen.queryByRole('region', { name: 'Scenario library' })).toBeNull()
})

test('scenario X confirms without changing selection and deletes through protected service', async () => {
  const user = await open()
  vi.mocked(cms.deleteCmsScenario).mockResolvedValue({ revision: 1 })
  await user.click(screen.getByRole('button', { name: 'Delete scenario Rent' }))
  expect(
    screen.getByRole('dialog', { name: 'Delete scenario?' }),
  ).toHaveTextContent('Rent')
  expect(screen.queryByLabelText(/Scenario title/)).toBeNull()
  await user.click(screen.getByRole('button', { name: 'Cancel' }))
  expect(cms.deleteCmsScenario).not.toHaveBeenCalled()
  await user.click(screen.getByRole('button', { name: 'Delete scenario Rent' }))
  vi.mocked(cms.readCmsDraft).mockResolvedValue({ ...content, scenarios: [] })
  await user.click(screen.getByRole('button', { name: 'Delete scenario' }))
  await screen.findByText('Scenario deleted.')
  expect(cms.deleteCmsScenario).toHaveBeenCalledWith(
    'draft',
    0,
    expect.any(String),
    'scenario',
  )
})

test('scenario help and asterisk legend use shared controls without changing required fields', async () => {
  const user = await open()
  await user.click(screen.getByRole('button', { name: 'New scenario' }))
  expect(
    screen.getByLabelText(/^Scenario title/, { exact: true }),
  ).toBeRequired()
  expect(
    document.querySelector('.cms-save-status')!.lastElementChild,
  ).toHaveTextContent('* is a required field')
  expect(screen.queryByText(/Order is saved for the CMS/)).toBeNull()
  await user.click(screen.getByRole('button', { name: 'About Scenario facts' }))
  expect(screen.getByRole('note')).toHaveTextContent(
    'separate from the CAC service facts registry',
  )
  await user.keyboard('{Escape}')
  await user.click(screen.getByRole('button', { name: 'Add general fact' }))
  await user.click(screen.getByText('General supporting copy', { exact: true }))
  await user.click(
    screen.getByRole('button', { name: 'About general fact text' }),
  )
  expect(screen.getByRole('note')).toHaveTextContent(
    'without unresolved {placeholders}',
  )
  expect(screen.getByRole('note')).toHaveTextContent('Community fact')
  await user.keyboard('{Escape}')
  await user.click(screen.getByRole('button', { name: 'Add cac fact' }))
  await user.click(
    screen.getByText('CAC impact supporting copy', { exact: true }),
  )
  await user.click(screen.getByRole('button', { name: 'About cac fact text' }))
  expect(screen.getByRole('note')).toHaveTextContent('CAC impact')
  expect(screen.getByRole('note')).toHaveTextContent(
    'without unresolved {placeholders}',
  )
  expect(
    document.querySelector('form[aria-label="Scenario editor"]')!.textContent,
  ).not.toContain('(required)')
})

test('published maintenance editions show their separate audit identity', async () => {
  vi.mocked(cms.readCmsDraft).mockResolvedValue({
    ...content,
    edition: {
      version_id: 'draft',
      version_number: 4,
      status: 'published',
      published_at: '2026-11-26T12:00:00Z',
    },
    publication: {
      version_id: 'draft',
      version_number: 4,
      revision: 1,
      published_at: '2026-11-26T12:00:00Z',
      published_by: null,
      principal: 'maintenance',
      validator: 'cms-shared-publication-v1',
    },
  })
  const user = userEvent.setup()
  render(<ScenarioWorkspace editions={[edition]} />)
  await user.click(await screen.findByRole('button', { name: 'Workshop' }))
  expect(await screen.findByText(/Automatic refresh/)).toBeInTheDocument()
  expect(screen.queryByText(/· Staff/)).not.toBeInTheDocument()
})
test('CAC facts live in the draft workspace, guard unsaved entries and save through the protected service', async () => {
  vi.mocked(cms.readCmsDraft).mockResolvedValue({
    ...content,
    cac_facts_baseline: true,
    cac_services: [{ service_key: 'thrift', service_name: 'Canopy Thrift' }],
    cac_facts: [
      {
        service_key: 'thrift',
        fact_key: 'credits',
        fact_title: 'Client credits used',
        reporting_year: 2025,
        value: 1000,
        unit: 'Dollars',
        last_updated_at: null,
      },
    ],
  })
  const user = await open()
  await user.click(screen.getByRole('tab', { name: /CAC facts/ }))
  const value = screen.getByRole('textbox', {
    name: /Canopy Thrift, Client credits used, 2025/,
  })
  await user.clear(value)
  await user.type(value, '1100')
  await user.click(screen.getByRole('tab', { name: /Scenarios/ }))
  await user.click(screen.getByRole('button', { name: 'Keep editing' }))
  expect(value).toHaveValue('1100')

  vi.mocked(cms.saveCmsCacFacts).mockResolvedValue({
    changed: 1,
    added: 0,
    updated: 1,
    revision: 1,
  })
  await user.click(screen.getByRole('button', { name: 'Review changes' }))
  await user.click(screen.getByRole('button', { name: 'Save CAC facts' }))
  await screen.findByText('CAC facts saved and reloaded from the database.')
  expect(cms.saveCmsCacFacts).toHaveBeenCalledWith(
    'draft',
    0,
    expect.any(String),
    2025,
    [{ service_key: 'thrift', fact_key: 'credits', value: '1100' }],
  )
})

test('saves an optional scenario upload and can clear it from the draft', async () => {
  const create = vi
    .spyOn(URL, 'createObjectURL')
    .mockReturnValue('blob:scenario-preview')
  const revoke = vi.spyOn(URL, 'revokeObjectURL').mockImplementation(() => {})
  try {
    const user = await open()
    await user.click(screen.getByRole('button', { name: /^Rent/ }))
    const file = new File(['image'], 'photo.png', { type: 'image/png' })
    const path = '29c06747-2ceb-4f38-a351-f00d83adf871.png'
    vi.mocked(uploadScenarioImage).mockResolvedValue(path)
    await user.upload(screen.getByLabelText(/Scenario image/), file)
    expect(
      await screen.findByAltText('Scenario image preview'),
    ).toHaveAttribute('src', 'blob:scenario-preview')
    const loaded = {
      ...content,
      workspace: { ...content.workspace, revision: 1 },
      scenarios: [{ ...content.scenarios[0], image_path: path }],
    }
    vi.mocked(cms.saveCmsScenario).mockResolvedValue({
      scenario_id: 'scenario',
      revision: 1,
    })
    vi.mocked(cms.readCmsDraft).mockResolvedValue(loaded)
    await user.click(screen.getByRole('button', { name: 'Save Changes' }))
    await screen.findByText('Saved and reloaded from the database.')
    expect(uploadScenarioImage).toHaveBeenCalledWith(file)
    expect(cms.saveCmsScenario).toHaveBeenLastCalledWith(
      'draft',
      0,
      expect.any(String),
      'scenario',
      expect.objectContaining({ image_path: path }),
    )
    await user.click(
      screen.getByRole('button', { name: 'Remove scenario image' }),
    )
    vi.mocked(cms.saveCmsScenario).mockResolvedValue({
      scenario_id: 'scenario',
      revision: 2,
    })
    vi.mocked(cms.readCmsDraft).mockResolvedValue({
      ...loaded,
      workspace: { ...loaded.workspace, revision: 2 },
      scenarios: [{ ...content.scenarios[0], image_path: null }],
    })
    await user.click(screen.getByRole('button', { name: 'Save Changes' }))
    await screen.findByText('Saved and reloaded from the database.')
    expect(cms.saveCmsScenario).toHaveBeenLastCalledWith(
      'draft',
      1,
      expect.any(String),
      'scenario',
      expect.objectContaining({ image_path: null }),
    )
  } finally {
    create.mockRestore()
    revoke.mockRestore()
  }
})

test('advanced filters combine category and day without duplicating the schedule label', async () => {
  const user = await open()
  const row = screen.getByRole('button', { name: /^Rent/ })
  expect(row).toHaveTextContent('Day 4 · Housing · Alex')
  expect(row).not.toHaveTextContent('Scheduled')
  await user.click(
    screen.getByText('Advanced scenario filters', { exact: true }),
  )
  await user.selectOptions(
    screen.getByLabelText('Filter by category'),
    'housing',
  )
  const day = screen.getByRole('spinbutton', {
    name: 'Filter by scheduled day',
  })
  await user.type(day, '5')
  expect(screen.queryByRole('button', { name: /^Rent/ })).toBeNull()
  await user.clear(day)
  expect(screen.getByRole('button', { name: /^Rent/ })).toBeVisible()
  await user.type(day, '4')
  expect(screen.getByRole('button', { name: /^Rent/ })).toBeVisible()
})

test('published choices allow help, calculation inspection and selecting a linked popup', async () => {
  const first = {
    popup_event_id: 'popup-1',
    cause_choice_id: 'choice',
    cause_bill_expense_id: null,
    visible: true,
    description: 'First event',
    delay_in_days: 2,
    missed_work_days: 0,
    weekly_pay_effect: 'unchanged' as const,
    weekly_pay_change: 0,
    balance_change: 0,
  }
  vi.mocked(cms.readCmsDraft).mockResolvedValue({
    ...content,
    edition: {
      version_id: 'draft',
      version_number: 3,
      status: 'published',
      published_at: '2026-12-06',
    },
    choices: [
      {
        choice_id: 'choice',
        scenario_id: 'scenario',
        choice_text: 'Pay rent',
        response_text: 'Paid',
        balance_change: '-20',
        upfront_cost: '20',
        requires_cac: false,
        next_scenario_id: null,
      },
    ],
    popup_events: [
      first,
      {
        ...first,
        popup_event_id: 'popup-2',
        description: 'Second event with a longer description',
        delay_in_days: 3,
      },
    ],
  })
  const user = await open()
  await user.click(screen.getByRole('button', { name: /^Rent/ }))
  expect(screen.getByLabelText(/^Scenario title/)).toBeDisabled()
  await user.click(screen.getByText('Pay rent', { exact: true }))
  await user.click(screen.getByRole('button', { name: 'About upfront_cost' }))
  expect(screen.getByRole('note', { name: 'About upfront_cost' })).toBeVisible()
  expect(
    screen.getByRole('button', { name: /^Balance change connection/ }),
  ).toBeEnabled()
  expect(screen.getByLabelText(/^Choice 1 text/)).toBeDisabled()
  await user.click(screen.getByLabelText('2 connected popups'))
  await user.click(
    screen.getByRole('button', { name: 'Second event with a...' }),
  )
  expect(screen.getByLabelText(/^Description/)).toHaveValue(
    'Second event with a longer description',
  )
  await user.click(screen.getByRole('button', { name: 'About Cause choice' }))
  expect(
    screen.getByRole('note', { name: 'About Cause choice' }),
  ).toHaveTextContent('Ignore the bill for now')
})

test('opens a published expense popup and linked recap from the expense card', async () => {
  vi.mocked(cms.readCmsDraft).mockResolvedValue({
    ...content,
    edition: {
      ...edition,
      version_id: 'draft',
      status: 'published',
      version_number: 3,
      published_at: '2026-12-06',
    },
    expenses: [
      {
        expense_id: 'expense',
        persona_id: 'alex',
        version_id: 'draft',
        name: 'Rent bill',
        amount: 50,
        late_fee_amount: 5,
        first_due_day: 4,
        repeat_interval_days: null,
      },
    ],
    bill_links: [
      { scenario_id: 'scenario', expense_id: 'expense', version_id: 'draft' },
    ],
    popup_events: [
      {
        popup_event_id: 'rent-popup',
        cause_choice_id: null,
        cause_bill_expense_id: 'expense',
        visible: true,
        description: 'Rent popup',
        delay_in_days: 2,
        missed_work_days: 0,
        weekly_pay_effect: 'unchanged',
        weekly_pay_change: 0,
        balance_change: 0,
      },
    ],
  })
  const user = await open()
  await user.click(screen.getByRole('button', { name: /^Rent.*Due Day/ }))
  await user.click(
    screen.getByRole('button', { name: 'View bill in persona expenses' }),
  )
  await user.click(
    screen.getByRole('button', { name: 'Go to linked scenario' }),
  )
  expect(screen.getByRole('heading', { name: 'Bill recap' })).toHaveFocus()
  expect(screen.getByLabelText(/^Scenario title/)).toBeDisabled()
  await user.click(
    screen.getByRole('button', { name: 'View bill in persona expenses' }),
  )
  await user.click(screen.getByRole('button', { name: /Open popup event/ }))
  expect(screen.getByLabelText(/^Description/)).toHaveValue('Rent popup')
})

test('creates a draft without a source edition and keeps Cancel beside Create draft', async () => {
  vi.mocked(cms.listCmsDrafts).mockResolvedValue([])
  vi.mocked(cms.listCmsPublications).mockResolvedValue([])
  vi.mocked(cms.createCmsDraft).mockResolvedValue('draft')
  const user = userEvent.setup()
  render(<ScenarioWorkspace editions={[]} />)
  await user.click(screen.getByRole('button', { name: 'Create new draft' }))
  const cancel = screen.getByRole('button', { name: 'Cancel' })
  const create = screen.getByRole('button', {
    name: 'Create draft',
  })
  expect(cancel.parentElement).toBe(create.parentElement)
  expect(screen.getByLabelText('Published source edition')).toHaveValue('')
  await user.type(screen.getByLabelText(/^Draft name/), 'Empty setup')
  await user.click(create)
  expect(cms.createCmsDraft).toHaveBeenCalledWith(
    null,
    'Empty setup',
    expect.any(String),
  )
})
