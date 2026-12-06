import { render, screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { useState } from 'react'
import { beforeEach, expect, test, vi } from 'vitest'
import {
  readCmsDraft,
  writeCmsPopupEvent,
  type CmsContent,
  type CmsPopupEvent,
} from '../../../services/cms'
import { PopupEventEditor } from './PopupEventEditor'

vi.mock('../../../services/cms', () => ({
  readCmsDraft: vi.fn(),
  writeCmsPopupEvent: vi.fn(),
}))

const first: CmsPopupEvent = {
  popup_event_id: 'first',
  cause_choice_id: 'bus',
  cause_bill_expense_id: null,
  delay_in_days: 1,
  visible: false,
  description: '',
  missed_work_days: 0,
  weekly_pay_effect: 'unchanged',
  weekly_pay_change: 0,
  balance_change: 0,
}

const second: CmsPopupEvent = {
  ...first,
  popup_event_id: 'second',
  cause_choice_id: 'walk',
  visible: true,
  description: 'You arrived late.',
}

const content: CmsContent = {
  workspace: {
    version_id: 'draft',
    source_version: 'source',
    revision: 4,
    name: 'Popup draft',
    updated_at: '',
  },
  categories: [],
  personas: [],
  scenarios: [],
  choices: [
    {
      choice_id: 'bus',
      choice_text: 'Take the bus',
      response_text: 'You took the bus.',
      balance_change: 0,
      upfront_cost: 0,
      requires_cac: false,
      next_scenario_id: null,
    },
    {
      choice_id: 'walk',
      choice_text: 'Walk to work',
      response_text: 'You walked.',
      balance_change: 0,
      upfront_cost: 0,
      requires_cac: false,
      next_scenario_id: null,
    },
  ],
  popup_events: [first, second],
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

function Editor() {
  const [draft, setDraft] = useState(content)
  return (
    <PopupEventEditor
      content={draft}
      busy={false}
      navigate={(action) => action()}
      perform={async (action) => action()}
      onDirtyChange={() => {}}
      onSaved={async (loaded) => setDraft(loaded)}
    />
  )
}

test('starts at the selection panel and saves edits from the top controls', async () => {
  const user = userEvent.setup()
  render(<Editor />)

  expect(
    screen.getByRole('heading', { name: 'Select a popup event' }),
  ).toBeVisible()
  expect(screen.queryByRole('button', { name: 'Save Changes' })).toBeNull()
  const library = screen.getByRole('region', { name: 'Popup Events Library' })
  await user.type(within(library).getByRole('searchbox'), 'late')
  expect(
    within(library).queryByRole('button', { name: /^Scenario → Take the bus/ }),
  ).toBeNull()
  await user.click(
    within(library).getByRole('button', { name: /^Scenario → Walk to work/ }),
  )
  expect(screen.getByText('No unsaved changes')).toBeVisible()
  const delay = screen.getByRole('spinbutton', { name: 'Delay in days' })
  expect((delay as HTMLInputElement).labels?.[0]).toHaveTextContent('*')

  await user.clear(delay)
  await user.type(delay, '3')
  expect(screen.getByText('Unsaved changes', { exact: true })).toBeVisible()
  vi.mocked(writeCmsPopupEvent).mockResolvedValue({
    popup_event_id: 'second',
    revision: 5,
  })
  vi.mocked(readCmsDraft).mockResolvedValue({
    ...content,
    workspace: { ...content.workspace, revision: 5 },
    popup_events: [first, { ...second, delay_in_days: 3 }],
  })
  await user.click(screen.getByRole('button', { name: 'Save Changes' }))
  expect(writeCmsPopupEvent).toHaveBeenCalledWith(
    'draft',
    4,
    expect.any(String),
    'second',
    expect.objectContaining({ delay_in_days: '3' }),
  )
  expect(screen.getByText('No unsaved changes')).toBeVisible()
})

test('the library delete icon targets its own event and keeps another event selected', async () => {
  const user = userEvent.setup()
  render(<Editor />)
  await user.click(
    screen.getByRole('button', { name: /^Scenario → Take the bus/ }),
  )
  vi.mocked(writeCmsPopupEvent).mockResolvedValue({
    popup_event_id: 'second',
    revision: 5,
  })
  vi.mocked(readCmsDraft).mockResolvedValue({
    ...content,
    workspace: { ...content.workspace, revision: 5 },
    popup_events: [first],
  })
  await user.click(
    screen.getByRole('button', { name: /Delete popup event.*Walk to work/ }),
  )
  await user.click(
    within(screen.getByRole('dialog')).getByRole('button', {
      name: 'Remove popup',
    }),
  )
  expect(writeCmsPopupEvent).toHaveBeenCalledWith(
    'draft',
    4,
    expect.any(String),
    'second',
    null,
  )
  expect(
    screen.getByRole('button', { name: /^Scenario → Take the bus/ }),
  ).toHaveAttribute('aria-current', 'true')
  expect(
    screen.queryByRole('button', { name: /Delete popup event.*Walk to work/ }),
  ).toBeNull()
})
