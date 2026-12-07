import { render, screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter } from 'react-router'
import { test, expect, vi, beforeEach } from 'vitest'
import App from '../../../App'
import * as cms from '../../../services/cms'

const auth = vi.hoisted(() => ({
  restoreStaffSession: vi.fn(),
  signOutStaff: vi.fn(),
}))
vi.mock('../../../services/staffAuth', async (importOriginal) => ({
  ...(await importOriginal<typeof import('../../../services/staffAuth')>()),
  ...auth,
  onStaffSignedOut: () => () => {},
}))
vi.mock('../../../services/cms')

const editions: cms.CmsPublishedEdition[] = [
  {
    version_id: 'newer',
    version_number: 2,
    name: 'Current content',
    source_version: 'older',
    published_at: '2026-12-06T01:00:00Z',
    is_live: true,
  },
  {
    version_id: 'older',
    version_number: 1,
    name: 'Earlier content',
    source_version: null,
    published_at: '2026-12-05T01:00:00Z',
    is_live: false,
  },
]

beforeEach(() => {
  vi.resetAllMocks()
  auth.restoreStaffSession.mockResolvedValue({ email: 'staff@example.org' })
  vi.mocked(cms.listCmsDrafts).mockResolvedValue([])
  vi.mocked(cms.listCmsPublications).mockResolvedValue(editions)
  HTMLDialogElement.prototype.showModal = function () {
    this.setAttribute('open', '')
  }
  HTMLDialogElement.prototype.close = function () {
    this.removeAttribute('open')
  }
})

test('opens the CMS workspace directly and can activate an older published edition', async () => {
  const user = userEvent.setup()
  vi.mocked(cms.setCmsLiveEdition).mockResolvedValue('older')
  render(
    <MemoryRouter initialEntries={['/admin/dashboard']}>
      <App />
    </MemoryRouter>,
  )

  expect(
    await screen.findByRole('heading', { name: 'CMS workspace' }),
  ).toBeVisible()
  await user.click(await screen.findByText('Published editions (2)'))
  expect(
    screen.getByRole('button', { name: 'Set published version: Edition 2' }),
  ).toHaveAttribute('aria-pressed', 'true')
  await user.click(
    screen.getByRole('button', { name: 'Set published version: Edition 1' }),
  )
  await user.click(
    within(screen.getByRole('dialog')).getByRole('button', {
      name: 'Set published version',
    }),
  )
  expect(
    await screen.findByText('Edition 1 is live for new games.'),
  ).toBeVisible()
  expect(cms.setCmsLiveEdition).toHaveBeenCalledWith('older')
  expect(
    screen.getByRole('button', { name: 'Set published version: Edition 1' }),
  ).toHaveAttribute('aria-pressed', 'true')
})
