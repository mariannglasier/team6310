import { render, screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { beforeEach, expect, test, vi } from 'vitest'
import * as cms from '../../../services/cms'
import { ChoiceEditor } from './ChoiceEditor'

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
  await user.click(screen.getByText('Balance effect automatic updates'))
  await user.click(
    await screen.findByRole('button', { name: 'Pause automatic updates' }),
  )
  expect(cms.setNumericalConnection).not.toHaveBeenCalled()
  await user.click(
    within(screen.getByRole('dialog')).getByRole('button', { name: 'Confirm' }),
  )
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
  await user.click(screen.getByText('Upfront cost automatic updates'))
  expect(
    await screen.findByRole('button', { name: 'Pause automatic updates' }),
  ).toBeVisible()
  expect(await screen.findByText('Staff managed')).toBeVisible()
  expect(cms.readNumericalField).toHaveBeenCalledWith('draft', 'choice', {
    table: 'choices',
    column: 'upfront_cost',
  })
})
