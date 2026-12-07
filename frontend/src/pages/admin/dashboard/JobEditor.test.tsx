import {
  fireEvent,
  render,
  screen,
  waitFor,
  within,
} from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { beforeEach, expect, test, vi } from 'vitest'
import { ScenarioWorkspace } from './ScenarioWorkspace'
import * as cms from '../../../services/cms'
vi.mock('../../../services/cms')
const job: cms.CmsJob = {
  job_id: 'job',
  version_id: 'draft',
  soc_code: '11-1111',
  title: 'Legacy job',
  description: null,
  area_code: '12060',
  area_name: 'Atlanta',
  geography_level: 'MSA',
  wage_year: null,
  median_hourly_wage: '10.25',
  hours_per_week: '37.50',
  weekly_gross_income: '384.38',
  entry_education: null,
  related_experience: null,
  on_job_training: null,
  simulation_requirements: { notes: { legacy: true }, retained: ['metadata'] },
  wage_source_url: '',
  requirements_source_url: null,
  reviewed_at: '2026-11-01T01:30:00.123-04:00',
  last_synced_at: null,
  created_at: '2026-01-01T00:00:00Z',
  is_approved: false,
  is_active: false,
  needs_english_skills: true,
  needs_computer_skills: null,
}
const content: cms.CmsContent = {
  workspace: {
    version_id: 'draft',
    source_version: 'source',
    name: 'Job workshop',
    revision: 0,
    updated_at: '',
  },
  scenarios: [],
  personas: [],
  categories: [],
  jobs: [job],
}
beforeEach(() => {
  vi.resetAllMocks()
  HTMLDialogElement.prototype.showModal = function () {
    this.setAttribute('open', '')
  }
  HTMLDialogElement.prototype.close = function () {
    this.removeAttribute('open')
  }
  vi.mocked(cms.listCmsDrafts).mockResolvedValue([content.workspace])
  vi.mocked(cms.readCmsDraft).mockResolvedValue(content)
  vi.mocked(cms.readNumericalOverview).mockResolvedValue([])
  vi.mocked(cms.readNumericalField).mockResolvedValue({
    exists: true,
    value: 10.25,
    status: null,
    overridden: false,
    issue: null,
    connected: null,
    calculations: [],
    observation: null,
    latest: null,
    events: [],
    history: [],
    wage_context: {
      title: job.title,
      soc: job.soc_code,
      area: job.area_code,
      area_name: job.area_name,
      geography: job.geography_level,
      hours: 37.5,
      weekly_gross: 384.38,
      previous: null,
    },
  })
})
async function open() {
  const user = userEvent.setup()
  render(<ScenarioWorkspace editions={[]} />)
  await user.click(await screen.findByRole('button', { name: 'Job workshop' }))
  await user.click(screen.getByRole('tab', { name: /^Jobs/ }))
  return user
}
async function select() {
  const user = await open()
  await user.click(screen.getByRole('button', { name: /^Legacy job SOC/ }))
  return user
}
test('protected library searches/selects inactive jobs, retaining legacy values and generated income read-only', async () => {
  const user = await open()
  await user.type(screen.getByLabelText(/^Search jobs/), 'no match')
  expect(screen.queryByRole('button', { name: /^Legacy job SOC/ })).toBeNull()
  await user.clear(screen.getByLabelText(/^Search jobs/))
  await user.click(screen.getByRole('button', { name: /^Legacy job SOC/ }))
  expect(screen.getByLabelText(/^Job description/)).toHaveValue('')
  expect(screen.getByLabelText(/^Needs English/)).toHaveValue('true')
  expect(screen.getByLabelText(/^Needs computer/)).toHaveValue('false')
  expect(await screen.findByText(/\$384.38/)).toBeVisible()
  expect(screen.queryByRole('textbox', { name: /Weekly gross/ })).toBeNull()
  expect(screen.getByText(/37.5 saved hours per week/)).toBeVisible()
  await user.click(
    screen.getByRole('button', { name: /Hourly wage connection/ }),
  )
  expect(
    await screen.findByText(/No accepted BLS observation is recorded/),
  ).toBeInTheDocument()
})
test('job editing saves only changed authored fields and reloads stable identity', async () => {
  const user = await select()
  await user.clear(screen.getByLabelText(/^Job title/))
  await user.type(screen.getByLabelText(/^Job title/), 'Updated job')
  vi.mocked(cms.saveCmsJob).mockResolvedValue({ job_id: 'job', revision: 1 })
  vi.mocked(cms.readCmsDraft).mockResolvedValue({
    ...content,
    workspace: { ...content.workspace, revision: 1 },
    jobs: [{ ...job, title: 'Updated job' }],
  })
  await user.click(screen.getByRole('button', { name: 'Save Changes' }))
  await waitFor(() =>
    expect(cms.saveCmsJob).toHaveBeenCalledWith(
      'draft',
      0,
      expect.any(String),
      'job',
      { title: 'Updated job', needs_computer_skills: false },
    ),
  )
  expect(
    await screen.findByText('Saved and reloaded from the database.'),
  ).toBeVisible()
  expect(screen.getByLabelText(/^Job title/)).toHaveValue('Updated job')
  expect(screen.getByText('No unsaved changes')).toBeVisible()
})
test('new jobs have empty money/hours, asterisks and required legend; no generated write', async () => {
  const user = await open()
  await user.click(screen.getByRole('button', { name: 'New job' }))
  expect(screen.getByLabelText(/^Needs English/)).toHaveValue('false')
  expect(screen.getByLabelText(/^Needs computer/)).toHaveValue('false')
  expect(screen.getByLabelText(/^Approved/)).toHaveValue('true')
  expect(screen.getByLabelText(/^Active/)).toHaveValue('true')
  expect(
    screen.getByLabelText(/^Minimum acceptable wage reporting year/),
  ).toBeRequired()
  expect(screen.getByLabelText(/^Authored source reviewed at/)).toBeRequired()
  expect(screen.getByLabelText(/^Saved hourly wage/)).toHaveValue('')
  await user.selectOptions(screen.getByLabelText(/^Active/), 'false')
  expect(screen.getByLabelText(/^Saved hourly wage/)).not.toBeRequired()
  expect(screen.getByLabelText(/^Hours per week/)).toHaveValue('')
  expect(screen.getByLabelText(/^Hours per week/)).toBeRequired()
  expect(screen.getByText(/is a required field/)).toBeVisible()
  expect(screen.getByText('Not available')).toBeVisible()
  expect(cms.saveCmsJob).not.toHaveBeenCalled()
})
test('dirty job navigation asks before discarding edits', async () => {
  const user = await select()
  await user.type(screen.getByLabelText(/^Job description/), 'Unsaved')
  await user.click(screen.getByRole('tab', { name: /^Personas/ }))
  expect(screen.getByRole('dialog', { name: /Discard/ })).toBeVisible()
  await user.click(screen.getByRole('button', { name: 'Keep editing' }))
  expect(screen.getByLabelText(/^Job description/)).toHaveValue('Unsaved')
})
test('named deletion confirmation keeps the editor when dependencies block deletion', async () => {
  const user = await select()
  await user.click(
    screen.getByRole('button', { name: 'Delete job Legacy job' }),
  )
  const dialog = screen.getByRole('dialog', { name: 'Delete job?' })
  expect(dialog).toHaveTextContent('Legacy job')
  vi.mocked(cms.deleteCmsJob).mockRejectedValue(
    new Error('Job is referenced by a persona. Nothing was deleted.'),
  )
  await user.click(within(dialog).getByRole('button', { name: 'Delete job' }))
  expect(await within(dialog).findByRole('alert')).toHaveTextContent('persona')
  expect(screen.getByLabelText(/^Job title/)).toHaveValue('Legacy job')
})
test('readback failure locks edits and reloads the committed job without resubmitting', async () => {
  const user = await select()
  await user.type(screen.getByLabelText(/^Job description/), 'Authored')
  vi.mocked(cms.saveCmsJob).mockResolvedValue({ job_id: 'job', revision: 1 })
  vi.mocked(cms.readCmsDraft).mockRejectedValueOnce(new Error('Offline'))
  await user.click(screen.getByRole('button', { name: 'Save Changes' }))
  expect(await screen.findByText('Save awaiting confirmation')).toBeVisible()
  expect(screen.getByLabelText(/^Job description/)).toBeDisabled()
  vi.mocked(cms.readCmsDraft).mockResolvedValueOnce({
    ...content,
    workspace: { ...content.workspace, revision: 1 },
    jobs: [{ ...content.jobs![0], description: 'Authored' }],
  })
  await user.click(screen.getByRole('button', { name: 'Check save' }))
  await waitFor(() =>
    expect(screen.getByLabelText(/^Job description/)).toBeEnabled(),
  )
  expect(screen.getByLabelText(/^Job description/)).toHaveValue('Authored')
  expect(cms.saveCmsJob).toHaveBeenCalledTimes(1)
})
test('a lost job save response reloads a newer revision without resubmitting', async () => {
  const user = await select()
  await user.type(screen.getByLabelText(/^Job description/), 'Authored')
  vi.mocked(cms.saveCmsJob).mockRejectedValueOnce(new cms.CmsJobSaveUncertain())
  await user.click(screen.getByRole('button', { name: 'Save Changes' }))
  const check = await screen.findByRole('button', { name: 'Check save' })
  vi.mocked(cms.readCmsDraft).mockResolvedValueOnce({
    ...content,
    workspace: { ...content.workspace, revision: 1 },
    jobs: [{ ...content.jobs![0], description: 'Authored' }],
  })
  await user.click(check)
  expect(
    await screen.findByText(/Check whether your changes were saved/),
  ).toBeVisible()
  expect(screen.getByLabelText(/^Job description/)).toHaveValue('Authored')
  expect(cms.saveCmsJob).toHaveBeenCalledTimes(1)
})
test('stale or unauthorized save preserves edited text', async () => {
  const user = await select()
  await user.type(screen.getByLabelText(/^Job description/), 'Authored')
  vi.mocked(cms.saveCmsJob).mockRejectedValue(
    new Error('Draft changed. Reload before saving.'),
  )
  await user.click(screen.getByRole('button', { name: 'Save Changes' }))
  expect(
    await screen.findByRole('dialog', { name: 'CMS action failed' }),
  ).toHaveAccessibleDescription('Draft changed. Reload before saving.')
  expect(screen.getByLabelText(/^Job description/)).toHaveValue('Authored')
})

test('review picker converts offsets to UTC and saves an explicitly edited instant', async () => {
  const user = await select()
  const input = screen.getByLabelText(/^Authored source reviewed at/)
  expect(input).toHaveAttribute('type', 'datetime-local')
  expect(input).toHaveValue('2026-11-01T05:30')
  expect(screen.getByText(/^Saved review/)).toBeVisible()
  vi.mocked(cms.saveCmsJob).mockResolvedValue({ job_id: 'job', revision: 1 })
  fireEvent.change(input, { target: { value: '2026-11-01T06:30:15' } })
  await user.click(screen.getByRole('button', { name: 'Save Changes' }))
  expect(cms.saveCmsJob).toHaveBeenCalledWith(
    'draft',
    0,
    expect.any(String),
    'job',
    { reviewed_at: '2026-11-01T06:30:15.000Z', needs_computer_skills: false },
  )
})

test('setting the review time is explicit and does not submit the form', async () => {
  const user = await open()
  await user.click(screen.getByRole('button', { name: 'New job' }))
  const input = screen.getByLabelText(/^Authored source reviewed at/)
  expect(input).toHaveValue('')
  vi.setSystemTime(new Date('2026-11-27T21:22:23.456Z'))
  try {
    await user.click(
      screen.getByRole('button', { name: 'Set to current time' }),
    )
    expect(input).toHaveValue('2026-11-27T21:22:23')
    expect(cms.saveCmsJob).not.toHaveBeenCalled()
  } finally {
    vi.useRealTimers()
  }
})
