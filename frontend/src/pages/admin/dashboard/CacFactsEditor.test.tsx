import { render, screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { useState } from 'react'
import { beforeEach, expect, test, vi } from 'vitest'
import {
  readCmsDraft,
  removeCmsCacFactYear,
  saveCmsCacFacts,
  type CmsCacFact,
  type CmsContent,
} from '../../../services/cms'
import { CacFactsEditor } from './CacFactsEditor'

vi.mock('../../../services/cms', () => ({
  readCmsDraft: vi.fn(),
  removeCmsCacFactYear: vi.fn(),
  saveCmsCacFacts: vi.fn(),
}))

const fact = (
  service_key: string,
  fact_key: string,
  fact_title: string,
  reporting_year: number,
  value: number,
  unit = 'Dollars',
  last_updated_at: string | null = null,
): CmsCacFact => ({
  service_key,
  fact_key,
  fact_title,
  reporting_year,
  value,
  unit,
  last_updated_at,
})

const facts = [
  fact('thrift', 'credits', 'Client credits used', 2024, 1000),
  fact(
    'thrift',
    'credits',
    'Client credits used',
    2025,
    1250.5,
    'Dollars',
    '2026-12-01T15:00:00Z',
  ),
  fact('pantry', 'pounds', 'Food distributed', 2025, 5000, 'Pounds'),
]

const content: CmsContent = {
  workspace: {
    version_id: 'draft',
    source_version: 'source',
    revision: 4,
    name: 'CAC draft',
    updated_at: '',
  },
  edition: {
    version_id: 'draft',
    version_number: 9,
    status: 'draft',
    published_at: null,
  },
  categories: [],
  personas: [],
  scenarios: [],
  cac_facts: facts,
  cac_services: [
    { service_key: 'thrift', service_name: 'Canopy Thrift' },
    { service_key: 'pantry', service_name: 'Food Pantry' },
  ],
  cac_facts_baseline: true,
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

function Editor({
  initial = content,
  onDirty = () => {},
  busy = false,
  perform = async (action: () => Promise<void>) => action(),
}: {
  initial?: CmsContent
  onDirty?: (dirty: boolean) => void
  busy?: boolean
  perform?: (action: () => Promise<void>) => Promise<void>
}) {
  const [draft, setDraft] = useState(initial)
  return (
    <CacFactsEditor
      content={draft}
      busy={busy}
      navigate={(action) => action()}
      perform={perform}
      onDirtyChange={onDirty}
      onSaved={async (loaded) => setDraft(loaded)}
    />
  )
}

const input = (name: RegExp | string) =>
  screen.getByRole('textbox', { name }) as HTMLInputElement

test('shows each statistic for the latest year with its last-updated state', () => {
  render(<Editor />)
  expect(screen.getByLabelText('Reporting year')).toHaveValue('2025')
  expect(input(/Canopy Thrift, Client credits used, 2025/)).toHaveValue(
    '1250.5',
  )
  const row = screen.getByRole('row', { name: /Client credits used/ })
  expect(within(row).getByText('$1,000 (2024)')).toBeVisible()
  expect(within(row).getByText(/Dec 1, 2026/)).toBeVisible()
  const pantry = screen.getByRole('row', { name: /Food distributed/ })
  expect(within(pantry).getByText('Original import')).toBeVisible()
  expect(screen.getByText(/Shared baseline/)).toBeVisible()
  expect(screen.getByText('No unsaved changes')).toBeVisible()
})

test('editing one statistic is reviewed first, then saved once with the revision and year', async () => {
  const user = userEvent.setup()
  const dirty = vi.fn()
  render(<Editor onDirty={dirty} />)
  const value = input(/Canopy Thrift, Client credits used, 2025/)
  await user.clear(value)
  await user.type(value, '1300')
  expect(dirty).toHaveBeenLastCalledWith(true)
  expect(screen.getByText('Unsaved changes')).toBeVisible()

  await user.click(screen.getByRole('button', { name: 'Review changes' }))
  expect(saveCmsCacFacts).not.toHaveBeenCalled()
  const dialog = screen.getByRole('dialog', { name: 'Review CAC fact changes' })
  expect(within(dialog).getByText(/\$1,250.50 → \$1,300/)).toBeVisible()

  vi.mocked(saveCmsCacFacts).mockResolvedValue({
    changed: 1,
    added: 0,
    updated: 1,
    revision: 5,
  })
  vi.mocked(readCmsDraft).mockResolvedValue({
    ...content,
    workspace: { ...content.workspace, revision: 5 },
    cac_facts_baseline: false,
    cac_facts: [
      facts[0],
      fact(
        'thrift',
        'credits',
        'Client credits used',
        2025,
        1300,
        'Dollars',
        '2026-12-06T12:00:00Z',
      ),
      facts[2],
    ],
  })
  await user.click(
    within(dialog).getByRole('button', { name: 'Save CAC facts' }),
  )
  expect(saveCmsCacFacts).toHaveBeenCalledTimes(1)
  expect(saveCmsCacFacts).toHaveBeenCalledWith(
    'draft',
    4,
    expect.any(String),
    2025,
    [{ service_key: 'thrift', fact_key: 'credits', value: '1300' }],
  )
  expect(input(/Canopy Thrift, Client credits used, 2025/)).toHaveValue('1300')
  expect(screen.getByText('No unsaved changes')).toBeVisible()
  expect(screen.queryByText(/Shared baseline/)).toBeNull()
})

test('a whole new year can be entered for any subset of statistics', async () => {
  const user = userEvent.setup()
  render(<Editor />)
  await user.selectOptions(screen.getByLabelText('Reporting year'), 'new')
  await user.type(screen.getByLabelText('New reporting year'), '2026')
  const pantry = input(/Food Pantry, Food distributed, 2026/)
  expect(pantry).toHaveValue('')
  expect(pantry).toHaveAttribute('placeholder', 'No value')
  const row = screen.getByRole('row', { name: /Food distributed/ })
  expect(within(row).getByText('5,000 (2025)')).toBeVisible()
  await user.type(pantry, '5200')
  await user.click(screen.getByRole('button', { name: 'Review changes' }))

  vi.mocked(saveCmsCacFacts).mockResolvedValue({
    changed: 1,
    added: 1,
    updated: 0,
    revision: 5,
  })
  vi.mocked(readCmsDraft).mockResolvedValue({
    ...content,
    cac_facts: [
      ...facts,
      fact('pantry', 'pounds', 'Food distributed', 2026, 5200, 'Pounds'),
    ],
  })
  await user.click(screen.getByRole('button', { name: 'Save CAC facts' }))
  expect(saveCmsCacFacts).toHaveBeenCalledWith(
    'draft',
    4,
    expect.any(String),
    2026,
    [{ service_key: 'pantry', fact_key: 'pounds', value: '5200' }],
  )
  expect(screen.getByLabelText('Reporting year')).toHaveValue('2026')
})

test('invalid values and years are blocked before any request', async () => {
  const user = userEvent.setup()
  render(<Editor />)
  const value = input(/Canopy Thrift, Client credits used, 2025/)
  await user.clear(value)
  await user.type(value, '-5')
  expect(
    screen.getAllByText(/zero or more with at most six decimal places/)[0],
  ).toBeVisible()
  await user.click(screen.getByRole('button', { name: 'Review changes' }))
  expect(
    screen.getByText('Correct the highlighted values before saving.'),
  ).toBeVisible()
  expect(
    screen.queryByRole('dialog', { name: 'Review CAC fact changes' }),
  ).toBeNull()

  await user.clear(value)
  await user.type(value, '1250.50')
  await user.click(screen.getByRole('button', { name: 'Review changes' }))
  expect(
    screen.getByText('Change at least one value before saving.'),
  ).toBeVisible()
  expect(screen.getByText('No unsaved changes')).toBeVisible()

  await user.selectOptions(screen.getByLabelText('Reporting year'), 'new')
  await user.type(screen.getByLabelText('New reporting year'), '1999')
  expect(screen.getByText(/Enter a reporting year from 2000 to/)).toBeVisible()
  expect(saveCmsCacFacts).not.toHaveBeenCalled()
})

test('a failed save closes the review, keeps the entries and reports the error', async () => {
  const user = userEvent.setup()
  const failures: string[] = []
  render(
    <Editor
      perform={async (action) => {
        try {
          await action()
        } catch (failure) {
          failures.push((failure as Error).message)
        }
      }}
    />,
  )
  const value = input(/Canopy Thrift, Client credits used, 2025/)
  await user.clear(value)
  await user.type(value, '1400')
  await user.click(screen.getByRole('button', { name: 'Review changes' }))
  vi.mocked(saveCmsCacFacts).mockRejectedValue(
    new Error('The draft changed. Reload it before saving CAC facts.'),
  )
  await user.click(screen.getByRole('button', { name: 'Save CAC facts' }))
  expect(failures).toEqual([
    'The draft changed. Reload it before saving CAC facts.',
  ])
  expect(readCmsDraft).not.toHaveBeenCalled()
  expect(
    screen.queryByRole('dialog', { name: 'Review CAC fact changes' }),
  ).toBeNull()
  expect(input(/Canopy Thrift, Client credits used, 2025/)).toHaveValue('1400')
  expect(screen.getByText('Unsaved changes')).toBeVisible()
})

test('a retry of the same unchanged save reuses its request id', async () => {
  const user = userEvent.setup()
  render(<Editor perform={async (action) => action().catch(() => {})} />)
  const value = input(/Canopy Thrift, Client credits used, 2025/)
  await user.clear(value)
  await user.type(value, '1500')
  vi.mocked(saveCmsCacFacts).mockRejectedValue(new Error('network'))
  for (let attempt = 0; attempt < 2; attempt++) {
    await user.click(screen.getByRole('button', { name: 'Review changes' }))
    await user.click(screen.getByRole('button', { name: 'Save CAC facts' }))
  }
  const [first, second] = vi.mocked(saveCmsCacFacts).mock.calls
  expect(first[2]).toBe(second[2])
})

test('statistics can be filtered by service or title', async () => {
  const user = userEvent.setup()
  render(<Editor />)
  await user.type(
    screen.getByRole('searchbox', { name: 'Search CAC facts' }),
    'pantry',
  )
  expect(screen.queryByRole('row', { name: /Client credits used/ })).toBeNull()
  expect(screen.getByRole('row', { name: /Food distributed/ })).toBeVisible()
  await user.type(
    screen.getByRole('searchbox', { name: 'Search CAC facts' }),
    'zzz',
  )
  expect(screen.getByText('No CAC facts match this search.')).toBeVisible()
})

test('published editions show frozen facts without any save control', () => {
  render(
    <Editor
      initial={{
        ...content,
        edition: {
          version_id: 'draft',
          version_number: 9,
          status: 'published',
          published_at: '2026-12-01T00:00:00Z',
        },
        cac_facts_baseline: false,
      }}
    />,
  )
  expect(screen.getByText(/CAC facts are frozen/)).toBeVisible()
  expect(screen.queryByRole('button', { name: 'Review changes' })).toBeNull()
  expect(input(/Canopy Thrift, Client credits used, 2025/)).toHaveAttribute(
    'readonly',
  )
  expect(screen.queryByRole('option', { name: 'Add a new year…' })).toBeNull()
})

test('a legacy published edition labels registry values as the shared baseline', () => {
  render(
    <Editor
      initial={{
        ...content,
        edition: {
          version_id: 'draft',
          version_number: 9,
          status: 'published',
          published_at: '2026-12-01T00:00:00Z',
        },
        cac_facts_baseline: true,
      }}
    />,
  )
  expect(screen.getByText(/Shared baseline/)).toBeVisible()
  expect(screen.queryByText(/CAC facts are frozen/)).toBeNull()
})

test('a draft read from a database without CAC facts explains that editing is unavailable', () => {
  render(<Editor initial={{ ...content, cac_facts: undefined }} />)
  expect(screen.getByRole('status')).toHaveTextContent(
    'CAC fact editing is not available',
  )
  expect(screen.queryByRole('table')).toBeNull()
})

test('removing a year is confirmed, then reloads the draft and selects the latest remaining year', async () => {
  const user = userEvent.setup()
  render(<Editor />)
  expect(screen.getByLabelText('Reporting year')).toHaveValue('2025')
  await user.click(
    screen.getByRole('button', { name: 'Remove 2025 from this draft' }),
  )
  const dialog = screen.getByRole('dialog', { name: 'Remove 2025 CAC facts' })
  expect(
    within(dialog).getByText(
      /Nothing reaches players until the draft is published/,
    ),
  ).toBeVisible()
  expect(removeCmsCacFactYear).not.toHaveBeenCalled()

  vi.mocked(removeCmsCacFactYear).mockResolvedValue({ removed: 2, revision: 5 })
  vi.mocked(readCmsDraft).mockResolvedValue({
    ...content,
    workspace: { ...content.workspace, revision: 5 },
    cac_facts: [facts[0]],
  })
  await user.click(within(dialog).getByRole('button', { name: 'Remove 2025' }))
  expect(removeCmsCacFactYear).toHaveBeenCalledWith(
    'draft',
    4,
    expect.any(String),
    2025,
  )
  expect(screen.getByLabelText('Reporting year')).toHaveValue('2024')
  expect(
    screen.queryByRole('dialog', { name: 'Remove 2025 CAC facts' }),
  ).toBeNull()
})

test('a failed removal keeps the year and its values', async () => {
  const user = userEvent.setup()
  const perform = async (action: () => Promise<void>) => {
    try {
      await action()
    } catch {
      /* the page shows the error; the year stays */
    }
  }
  vi.mocked(removeCmsCacFactYear).mockRejectedValue(
    new Error('The draft changed. Reload it before saving CAC facts.'),
  )
  render(<Editor perform={perform} />)
  await user.click(
    screen.getByRole('button', { name: 'Remove 2025 from this draft' }),
  )
  await user.click(screen.getByRole('button', { name: 'Remove 2025' }))
  expect(removeCmsCacFactYear).toHaveBeenCalledTimes(1)
  expect(screen.getByLabelText('Reporting year')).toHaveValue('2025')
  expect(input(/Canopy Thrift, Client credits used, 2025/)).toHaveValue(
    '1250.5',
  )
  expect(readCmsDraft).not.toHaveBeenCalled()
})

test('removal is unavailable for a new year, for unsaved edits and for published editions', async () => {
  const user = userEvent.setup()
  const { unmount } = render(<Editor />)
  await user.clear(input(/Canopy Thrift, Client credits used, 2025/))
  await user.type(input(/Canopy Thrift, Client credits used, 2025/), '1')
  expect(
    screen.getByRole('button', { name: 'Remove 2025 from this draft' }),
  ).toBeDisabled()
  unmount()

  render(
    <Editor
      initial={{
        ...content,
        edition: {
          ...content.edition!,
          status: 'published',
          published_at: '2026-12-01T00:00:00Z',
        },
      }}
    />,
  )
  expect(screen.queryByRole('button', { name: /Remove/ })).toBeNull()
})
