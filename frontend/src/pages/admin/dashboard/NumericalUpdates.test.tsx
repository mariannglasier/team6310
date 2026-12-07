import { render, screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { beforeEach, expect, test, vi } from 'vitest'
import * as cms from '../../../services/cms'
import { ChoiceEditor } from './ChoiceEditor'
import { NumericalFieldPanel, NumericalUpdates } from './NumericalUpdates'

vi.mock('../../../services/cms')

const workspace: cms.CmsDraft = {
  version_id: 'draft',
  source_version: 'published',
  name: 'Workshop',
  revision: 4,
  updated_at: '',
}
const choice: cms.CmsChoice = {
  choice_id: 'choice',
  choice_text: 'Pay for transport',
  response_text: 'You made the trip.',
  balance_change: -25,
  upfront_cost: 40,
  requires_cac: false,
  next_scenario_id: null,
}
const calculation = {
  key: 'transport',
  label: 'Transport price',
  provider: 'BLS Consumer Price Index',
  baseline: 25,
  baseline_period: '2026-10',
}
const field: cms.NumericalField = {
  exists: true,
  value: -25,
  status: 'confirmed',
  overridden: false,
  issue: null,
  connected: calculation,
  calculations: [calculation],
  observation: null,
  latest: null,
  events: [],
  history: [],
}

beforeEach(() => {
  vi.resetAllMocks()
  HTMLDialogElement.prototype.showModal = function () {
    this.setAttribute('open', '')
  }
  HTMLDialogElement.prototype.close = function () {
    this.removeAttribute('open')
  }
})

test('pausing a choice field keeps its separate upfront connection and reloads the workspace revision', async () => {
  const user = userEvent.setup()
  const loaded: cms.CmsContent = {
    workspace: { ...workspace, revision: 5 },
    scenarios: [],
    personas: [],
    categories: [],
  }
  const onSaved = vi.fn(async () => {})
  vi.mocked(cms.readNumericalField).mockImplementation(
    async (_version, _row, destination) =>
      destination.column === 'balance_change'
        ? field
        : { ...field, value: 40, connected: null, status: null },
  )
  vi.mocked(cms.setNumericalConnection).mockResolvedValue(5)
  vi.mocked(cms.readCmsDraft).mockResolvedValue(loaded)
  render(
    <ChoiceEditor
      choices={[choice]}
      scenarios={[]}
      onChange={vi.fn()}
      numerical={{
        workspace,
        onSaved,
        perform: async (action) => action(),
      }}
    />,
  )
  await user.click(screen.getByText(choice.choice_text))
  await user.click(
    screen.getByRole('button', { name: /Balance change connection/ }),
  )
  await user.click(await screen.findByText('Pause', { selector: 'button' }))
  expect(cms.setNumericalConnection).not.toHaveBeenCalled()
  await user.click(screen.getByText('Confirm', { selector: 'button' }))
  expect(cms.setNumericalConnection).toHaveBeenCalledExactlyOnceWith(
    workspace,
    'choice',
    { table: 'choices', column: 'balance_change' },
    'pause',
    undefined,
  )
  expect(onSaved).toHaveBeenCalledWith(
    loaded,
    'Automatic updates paused in this draft.',
  )
  await user.click(
    screen.getByRole('button', { name: /Upfront cost connection/ }),
  )
  expect(await screen.findByText('Staff managed')).toBeInTheDocument()
  expect(cms.readNumericalField).toHaveBeenCalledWith('draft', 'choice', {
    table: 'choices',
    column: 'upfront_cost',
  })
})

test('groups a multi-field choice once and exposes each independent status', async () => {
  const user = userEvent.setup()
  vi.mocked(cms.readNumericalOverview).mockResolvedValue([
    {
      kind: 'choices',
      id: 'choice',
      parent: 'Food day',
      title: 'Replace groceries',
      persona: 'Alex',
      fields: [
        {
          column: 'balance_change',
          status: 'confirmed',
          overridden: false,
          available: true,
          needs_review: false,
        },
        {
          column: 'upfront_cost',
          status: 'paused',
          overridden: false,
          available: true,
          needs_review: false,
        },
      ],
    },
  ])
  vi.mocked(cms.readNumericalField).mockResolvedValue({
    ...field,
    status: 'paused',
    events: [
      {
        event_id: 1,
        action: 'Connection paused',
        actor: 'test@local.test',
        status: 'paused',
        overridden: false,
        recorded_at: '2026-11-27T17:40:44Z',
      },
    ],
  })
  render(
    <NumericalUpdates
      controls={{
        workspace,
        perform: async (action) => action(),
        onSaved: vi.fn(),
      }}
    />,
  )
  await user.click(await screen.findByText('Choices', { exact: true }))
  const object = screen.getByText('Food day : Replace groceries : Alex')
  const summary = object.closest('summary')!
  expect(
    within(summary).getByText('Balance change: Connected'),
  ).toBeInTheDocument()
  expect(within(summary).getByText('Upfront cost: Paused')).toBeInTheDocument()
  expect(summary.querySelectorAll('.cms-numerical-dot')).toHaveLength(2)
  await user.click(object)
  await user.click(screen.getByText('Upfront cost', { exact: true }))
  expect(await screen.findByRole('button', { name: 'Unpause' })).toBeVisible()
  expect(screen.queryByText(/Connection audit/)).toBeNull()
  expect(screen.queryByText('Last refresh', { exact: false })).toBeNull()
  expect(cms.readNumericalField).toHaveBeenCalledExactlyOnceWith(
    'draft',
    'choice',
    {
      table: 'choices',
      column: 'upfront_cost',
    },
  )
})

test('omits ineligible unconnected entries while retaining actual connection problems', async () => {
  const user = userEvent.setup()
  vi.mocked(cms.readNumericalOverview).mockResolvedValue([
    {
      kind: 'choices',
      id: 'blocked',
      title: 'Fixed copy',
      parent: 'Day 5',
      persona: null,
      fields: [
        {
          column: 'balance_change',
          status: null,
          overridden: false,
          available: false,
          needs_review: false,
        },
      ],
    },
    {
      kind: 'choices',
      id: 'review',
      title: 'Previously connected',
      parent: 'Day 5',
      persona: null,
      fields: [
        {
          column: 'balance_change',
          status: 'ambiguous',
          overridden: false,
          available: false,
          needs_review: true,
        },
      ],
    },
  ])
  render(
    <NumericalUpdates
      controls={{
        workspace,
        perform: async (action) => action(),
        onSaved: vi.fn(),
      }}
    />,
  )
  await user.click(await screen.findByText('Choices', { exact: true }))
  expect(screen.queryByText(/Fixed copy/)).toBeNull()
  expect(screen.getByText('Balance change: Needs review')).toBeInTheDocument()
})

test('shows changed wage lookup codes, requires explicit reconfirmation and separates the source input', async () => {
  const user = userEvent.setup()
  vi.mocked(cms.readNumericalField).mockResolvedValue({
    ...field,
    value: 18.5,
    status: 'ambiguous',
    calculations: [
      {
        key: 'wage',
        provider: 'BLS',
        label: 'Occupational median hourly wage',
      },
    ],
    connected: null,
    wage_context: {
      title: 'Office job',
      soc: '43-4051',
      area: '12060',
      area_name: 'Atlanta',
      geography: 'MSA',
      hours: 40,
      weekly_gross: 740,
      previous: {
        soc: '43-0000',
        area: '12000',
        area_name: 'Previous metro',
        geography: 'MSA',
      },
    },
  })
  const controls = {
    workspace,
    perform: async (action: () => Promise<void>) => action(),
    onSaved: vi.fn(),
  }
  const destination = { table: 'jobs', column: 'median_hourly_wage' } as const
  const { rerender } = render(
    <NumericalFieldPanel
      controls={controls}
      destination={destination}
      row="job"
      initiallyOpen
    />,
  )
  expect(await screen.findByText('Needs review')).toBeVisible()
  expect(screen.getByRole('button', { name: 'Reconfirm' })).toBeVisible()
  expect(
    screen.getByText(/No accepted BLS observation is recorded/),
  ).toBeVisible()
  expect(screen.getByText(/\$18.50/)).toBeVisible()
  expect(screen.queryByText('Saved job configuration')).toBeNull()
  vi.mocked(cms.setNumericalConnection).mockResolvedValue(5)
  vi.mocked(cms.readCmsDraft).mockResolvedValue({
    workspace: { ...workspace, revision: 5 },
    scenarios: [],
    personas: [],
    categories: [],
  })
  await user.click(screen.getByRole('button', { name: 'Reconfirm' }))
  expect(cms.setNumericalConnection).not.toHaveBeenCalled()
  await user.click(
    within(screen.getByRole('dialog')).getByRole('button', { name: 'Confirm' }),
  )
  expect(cms.setNumericalConnection).toHaveBeenCalledWith(
    workspace,
    'job',
    destination,
    'confirm',
    'wage',
  )

  vi.mocked(cms.readNumericalField).mockResolvedValue({
    ...field,
    value: 18.5,
    observation: {
      cents: 2000,
      period: '2026',
      recorded_at: '2026-11-27T17:40:44Z',
    },
    source_evidence: {
      provider: 'Bureau of Labor Statistics',
      period: '2026',
      accepted_at: '2026-11-27T17:40:44Z',
      simulated: false,
      input: 41600,
      unit: 'annual',
      series: 'OEUM001206000000043405113',
      citation: 'https://data.bls.gov/timeseries/OEUM001206000000043405113',
      baseline_index: null,
      baseline_period: null,
    },
  })
  rerender(
    <NumericalFieldPanel
      controls={{ ...controls, workspace: { ...workspace, revision: 5 } }}
      destination={destination}
      row="job"
      initiallyOpen
    />,
  )
  expect(
    await screen.findByText(/Reported annual median · \$41,600.00/),
  ).toBeVisible()
  expect(
    screen.getByText(/\$20.00 \/ hour · Differs from saved wage/),
  ).toBeVisible()
  expect(
    screen.getByRole('link', { name: 'View BLS source series' }),
  ).toBeVisible()
})

test('keeps the official source distinct from the simulated wage change', async () => {
  const user = userEvent.setup()
  const archive = 'https://www.bls.gov/oes/2023/may/oes_12060.htm'
  vi.mocked(cms.readNumericalField).mockResolvedValue({
    ...field,
    value: 12.96,
    observation: {
      cents: 1296,
      period: '2023',
      recorded_at: '2026-11-27T17:40:44Z',
      simulated: true,
    },
    source_evidence: {
      provider: 'Bureau of Labor Statistics',
      period: '2023',
      accepted_at: '2026-11-27T17:40:44Z',
      simulated: true,
      input: 12.96,
      unit: 'hourly',
      series: 'OEUM001206000000041201108',
      citation: null,
      archive_url: archive,
      archive_release: 'May 2023',
      baseline_index: null,
      baseline_period: null,
    },
    history: [
      {
        before_cents: 1200,
        after_cents: 1296,
        period: '2023',
        recorded_at: '2026-11-27T17:40:44Z',
        version_id: 'draft',
        simulated: true,
      },
    ],
  })
  render(
    <NumericalFieldPanel
      controls={{
        workspace,
        perform: async (action) => action(),
        onSaved: vi.fn(),
      }}
      destination={{ table: 'jobs', column: 'median_hourly_wage' }}
      row="job"
      initiallyOpen
    />,
  )
  expect(await screen.findByText('Source observation')).toBeVisible()
  expect(
    screen.getByRole('link', { name: 'View published BLS wage table' }),
  ).toHaveAttribute('href', archive)
  expect(screen.getByText(/Published hourly median · \$12.96/)).toBeVisible()
  expect(screen.getByText('Calculated hourly wage')).toBeVisible()
  expect(
    screen.getByText(/draft and its wage-change history are simulated/),
  ).toBeVisible()
  await user.click(screen.getByText('Source details'))
  expect(screen.getByText(/OEUM001206000000041201108/)).toBeVisible()
  expect(screen.queryByText('Simulated applied value $12.96')).toBeNull()
})

test('a configured wage without an accepted observation keeps its saved amount', async () => {
  const wage = {
    key: 'wage',
    label: 'Occupational median hourly wage',
    provider: 'Bureau of Labor Statistics',
  }
  vi.mocked(cms.readNumericalField).mockResolvedValue({
    ...field,
    value: 10,
    connected: wage,
    calculations: [wage],
  })
  render(
    <NumericalFieldPanel
      controls={{
        workspace,
        perform: async (action) => action(),
        onSaved: vi.fn(),
      }}
      destination={{ table: 'jobs', column: 'median_hourly_wage' }}
      row="job"
      initiallyOpen
    />,
  )
  expect(await screen.findByText('Connected')).toBeVisible()
  expect(
    screen.getByRole('link', { name: 'BLS occupational wage data' }),
  ).toBeVisible()
  expect(
    screen.getByText(
      /No accepted BLS observation is recorded.*connection is configured/,
    ),
  ).toBeVisible()
  expect(screen.getByText(/\$10.00/)).toBeVisible()
  expect(screen.queryByText('Calculated hourly wage')).toBeNull()
  expect(screen.queryByText(/Last applied/)).toBeNull()
})

test('distinguishes an unchanged accepted wage from an applied wage change', async () => {
  const recorded_at = '2026-11-27T17:40:44Z'
  vi.mocked(cms.readNumericalField).mockResolvedValue({
    ...field,
    value: 20,
    observation: { cents: 2000, period: '2025', recorded_at },
    latest: {
      recorded_at,
      outcome: 'unchanged',
      available: true,
      warning: null,
    },
  })
  render(
    <NumericalFieldPanel
      controls={{
        workspace,
        perform: async (action) => action(),
        onSaved: vi.fn(),
      }}
      destination={{ table: 'jobs', column: 'median_hourly_wage' }}
      row="job"
      initiallyOpen
    />,
  )
  expect(
    await screen.findByText(
      /accepted this observation without publishing a change/,
    ),
  ).toBeVisible()
  expect(screen.queryByText(/Last applied/)).toBeNull()
})

test('saves a catalog CPI selection and displays the saved calculation after reopening', async () => {
  const user = userEvent.setup()
  const loaded: cms.CmsContent = {
    workspace: { ...workspace, revision: 5 },
    scenarios: [],
    personas: [],
    categories: [],
  }
  const options = [
    calculation,
    { key: 'rent', label: 'Market rent', provider: 'RentCast' },
  ]
  vi.mocked(cms.readNumericalField).mockResolvedValue({
    ...field,
    status: null,
    connected: null,
    calculations: options,
    cached_results: {
      transport: {
        cents: 2875,
        period: '2026-11',
        recorded_at: '2026-12-01T00:00:00Z',
      },
    },
  })
  vi.mocked(cms.setNumericalConnection).mockResolvedValue(5)
  vi.mocked(cms.readCmsDraft).mockResolvedValue(loaded)
  const controls = {
    workspace,
    perform: async (action: () => Promise<void>) => action(),
    onSaved: vi.fn(),
  }
  const destination = { table: 'choices', column: 'upfront_cost' } as const
  const panel = render(
    <NumericalFieldPanel
      controls={controls}
      row="choice"
      destination={destination}
      initiallyOpen
    />,
  )
  const select = await screen.findByRole('combobox', { name: 'Calculation' })
  expect(
    screen.queryByRole('button', { name: 'Connect calculation' }),
  ).toBeNull()
  expect(
    within(
      screen.getByRole('group', { name: 'CPI price adjustments' }),
    ).getByRole('option'),
  ).toHaveValue('transport')
  await user.selectOptions(select, 'transport')
  expect(screen.getByText(/\$28\.75 · 2026-11/)).toBeVisible()
  expect(cms.setNumericalConnection).not.toHaveBeenCalled()
  expect(cms.readNumericalField).toHaveBeenCalledTimes(1)
  await user.click(screen.getByRole('button', { name: 'Connect calculation' }))
  await user.click(
    within(screen.getByRole('dialog')).getByRole('button', { name: 'Confirm' }),
  )
  expect(cms.setNumericalConnection).toHaveBeenCalledExactlyOnceWith(
    workspace,
    'choice',
    destination,
    'confirm',
    'transport',
  )
  expect(controls.onSaved).toHaveBeenCalledWith(
    loaded,
    'Calculation confirmed in this draft.',
  )
  panel.unmount()
  vi.mocked(cms.readNumericalField).mockResolvedValue({
    ...field,
    calculations: options,
  })
  render(
    <NumericalFieldPanel
      controls={{ ...controls, workspace: loaded.workspace }}
      row="choice"
      destination={destination}
      initiallyOpen
    />,
  )
  expect(
    await screen.findByRole('combobox', { name: 'Calculation' }),
  ).toBeVisible()
  expect(screen.getByRole('combobox', { name: 'Calculation' })).toHaveValue(
    'transport',
  )
})

test('clothing price saves independently from the current CPI connection', async () => {
  const user = userEvent.setup()
  const loaded: cms.CmsContent = {
    workspace: { ...workspace, revision: 5 },
    scenarios: [],
    personas: [],
    categories: [],
  }
  vi.mocked(cms.readNumericalField).mockResolvedValue({ ...field, value: 60 })
  vi.mocked(cms.saveCmsClothingPrice).mockResolvedValue(5)
  vi.mocked(cms.readCmsDraft).mockResolvedValue(loaded)
  const onSaved = vi.fn()
  render(
    <NumericalFieldPanel
      controls={{ workspace, perform: async (action) => action(), onSaved }}
      row="draft"
      destination={{
        table: 'scenario_edition_prices',
        column: 'clothing_cost',
      }}
      initiallyOpen
    />,
  )
  const price = await screen.findByLabelText('Current clothing price (USD)')
  await user.clear(price)
  await user.type(price, '66.25')
  expect(screen.getByRole('button', { name: 'Pause' })).toBeDisabled()
  await user.click(screen.getByRole('button', { name: 'Save clothing price' }))
  expect(cms.saveCmsClothingPrice).toHaveBeenCalledExactlyOnceWith(
    workspace,
    expect.any(String),
    '66.25',
  )
  expect(cms.setNumericalConnection).not.toHaveBeenCalled()
  expect(onSaved).toHaveBeenCalledWith(
    loaded,
    'Clothing price saved in this draft.',
  )
})

test('reopening the same numerical panel reuses its read until the draft revision changes', async () => {
  const user = userEvent.setup()
  vi.mocked(cms.readNumericalField).mockResolvedValue(field)
  const controls = {
    workspace,
    perform: async (action: () => Promise<void>) => action(),
    onSaved: vi.fn(),
  }
  const destination = { table: 'choices', column: 'balance_change' } as const
  const panel = render(
    <NumericalFieldPanel
      controls={controls}
      row="choice"
      destination={destination}
    />,
  )
  const summary = screen.getByText('Balance change automatic updates')
  expect(cms.readNumericalField).not.toHaveBeenCalled()
  await user.click(summary)
  await screen.findByRole('combobox', { name: 'Calculation' })
  expect(cms.readNumericalField).toHaveBeenCalledTimes(1)
  await user.click(summary)
  await user.click(summary)
  await screen.findByRole('combobox', { name: 'Calculation' })
  expect(cms.readNumericalField).toHaveBeenCalledTimes(1)
  panel.rerender(
    <NumericalFieldPanel
      controls={{ ...controls, workspace: { ...workspace, revision: 5 } }}
      row="choice"
      destination={destination}
    />,
  )
  await screen.findByRole('combobox', { name: 'Calculation' })
  expect(cms.readNumericalField).toHaveBeenCalledTimes(2)
})

test('removing a paused connection requires confirmation and reloads the saved draft', async () => {
  const user = userEvent.setup()
  const loaded: cms.CmsContent = {
    workspace: { ...workspace, revision: 5 },
    scenarios: [],
    personas: [],
    categories: [],
  }
  vi.mocked(cms.readNumericalField).mockResolvedValue({
    ...field,
    status: 'paused',
  })
  vi.mocked(cms.setNumericalConnection).mockResolvedValue(5)
  vi.mocked(cms.readCmsDraft).mockResolvedValue(loaded)
  const controls = {
    workspace,
    perform: async (action: () => Promise<void>) => action(),
    onSaved: vi.fn(),
  }
  const destination = { table: 'choices', column: 'balance_change' } as const
  render(
    <NumericalFieldPanel
      controls={controls}
      row="choice"
      destination={destination}
      initiallyOpen
    />,
  )
  const remove = await screen.findByRole('button', {
    name: 'Remove connection',
  })
  await user.click(remove)
  const dialog = screen.getByRole('dialog', { name: 'Remove this connection?' })
  expect(cms.setNumericalConnection).not.toHaveBeenCalled()
  await user.click(within(dialog).getByRole('button', { name: 'Confirm' }))
  expect(cms.setNumericalConnection).toHaveBeenCalledExactlyOnceWith(
    workspace,
    'choice',
    destination,
    'remove',
    undefined,
  )
  expect(controls.onSaved).toHaveBeenCalledWith(
    loaded,
    'Connection removed from this draft. The saved amount is unchanged.',
  )
})
