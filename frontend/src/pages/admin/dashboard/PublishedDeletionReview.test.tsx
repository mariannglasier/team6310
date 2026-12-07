import { render, screen, waitFor, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { expect, test, vi } from 'vitest'
import * as cms from '../../../services/cms'
import { PublishedDeletionReview } from './PublishedDeletionReview'

vi.mock('../../../services/cms')

const source = {
  version_id: 'source',
  version_number: 1,
  name: 'Source',
  source_version: null,
  published_at: '2026-12-07',
}
const destination = {
  ...source,
  version_id: 'next',
  version_number: 2,
  name: 'Destination',
}
const empty = {
  fingerprint: 'discard',
  target: null,
  live: false,
  active_runs: 0,
  open_groups: 0,
  groups: 0,
  group_votes: 0,
  personas: [],
  choices: [],
  bills: [],
  destination_personas: [],
  destination_scenarios: [],
  destination_bills: [],
} satisfies cms.EditionDeletionReview
const plan: cms.EditionDeletionReview = {
  ...empty,
  fingerprint: 'reviewed',
  target: 'next',
  personas: [
    {
      id: 'old-persona',
      label: 'Alex',
      records: 2,
      successor: 'alex',
      valid: true,
      decided: false,
    },
  ],
  choices: [
    {
      id: 'old-choice',
      label: 'Pay rent',
      scenario: 'Rent due',
      personas: ['alex'],
      records: 2,
      successor: null,
      decided: false,
      valid: true,
    },
  ],
  bills: [
    {
      id: 'old-bill',
      label: 'Rent',
      persona: 'alex',
      source_persona: 'Alex',
      records: 2,
      successor: null,
      decided: false,
      valid: true,
    },
  ],
  destination_personas: [
    { id: 'alex', name: 'Alex' },
    { id: 'other', name: 'Other persona' },
  ],
  destination_scenarios: [
    {
      id: 'rent',
      title: 'Housing',
      persona_id: 'alex',
      persona: 'Alex',
      choices: [{ id: 'pay', label: 'Pay today' }],
    },
    {
      id: 'other-scenario',
      title: 'Other story',
      persona_id: 'other',
      persona: 'Other persona',
      choices: [],
    },
  ],
  destination_bills: [
    { id: 'new-bill', persona_id: 'alex', label: 'Apartment rent' },
    { id: 'other-bill', persona_id: 'other', label: 'Other rent' },
  ],
}
HTMLDialogElement.prototype.showModal = function () {
  this.setAttribute('open', '')
}
HTMLDialogElement.prototype.close = function () {
  this.removeAttribute('open')
}

test('reviews history by location, filters destination bills by the mapped persona and confirms deletion', async () => {
  vi.mocked(cms.reviewCmsPublishedDeletion)
    .mockResolvedValueOnce({
      ...empty,
      individual_runs: 2,
      groups: 1,
      personas: [{ ...plan.personas[0], successor: null }],
    })
    .mockResolvedValueOnce(plan)
    .mockResolvedValueOnce({
      ...plan,
      fingerprint: 'mapped',
      bills: [{ ...plan.bills[0], valid: false }],
      choices: [{ ...plan.choices[0], successor: 'pay', decided: true }],
    })
  vi.mocked(cms.deleteCmsPublishedEdition).mockResolvedValue({
    version_id: 'source',
    migrated: 2,
    discarded: 0,
  })
  const onDeleted = vi.fn()
  const user = userEvent.setup()
  render(
    <PublishedDeletionReview
      source={source}
      editions={[source, destination]}
      onDismiss={vi.fn()}
      onDeleted={onDeleted}
    />,
  )
  const dialog = screen.getByRole('dialog')
  await within(dialog).findByText(/2 playthroughs and 1 group session/)
  const picker = within(dialog).getByLabelText('Destination edition')
  expect(within(dialog).getByRole('button', { name: 'Migrate' })).toBeDisabled()
  expect(
    within(dialog).getByRole('button', { name: 'Delete edition' }),
  ).toBeDisabled()
  await user.selectOptions(picker, 'next')
  await user.click(within(dialog).getByRole('button', { name: 'Migrate' }))
  await screen.findByRole('table', { name: 'History remapping' })
  expect(
    within(dialog).getByRole('columnheader', { name: 'Persona Expenses' }),
  ).toBeInTheDocument()
  const expenseName = within(dialog).getByRole('rowheader', {
    name: 'Rent · Alex',
  })
  expect(expenseName.querySelector('.cms-remap-full-name')).toHaveTextContent(
    'Rent · Alex',
  )
  const bill = within(dialog).getByLabelText('Bill for Rent')
  expect(
    within(bill).getByRole('option', { name: 'Apartment rent' }),
  ).toBeInTheDocument()
  expect(within(bill).queryByRole('option', { name: 'Other rent' })).toBeNull()
  const scenario = within(dialog).getByLabelText('Scenario for Pay rent')
  expect(
    within(scenario).getByRole('option', { name: 'Housing : Alex' }),
  ).toBeInTheDocument()
  expect(
    within(scenario).queryByRole('option', { name: /Other story/ }),
  ).toBeNull()
  await user.selectOptions(scenario, 'rent')
  await user.selectOptions(
    within(dialog).getByLabelText('Choice for Pay rent'),
    'pay',
  )
  await waitFor(() =>
    expect(within(dialog).getByLabelText('Choice for Pay rent')).toHaveValue(
      'pay',
    ),
  )
  await user.click(
    await within(dialog).findByRole('checkbox', {
      name: 'Delete unmigrated history?',
    }),
  )
  await user.click(
    within(dialog).getByRole('button', { name: 'Delete edition' }),
  )
  expect(cms.deleteCmsPublishedEdition).toHaveBeenCalledWith(
    'source',
    expect.objectContaining({ fingerprint: 'mapped' }),
    { choices: { 'old-choice': 'pay' } },
  )
  expect(onDeleted).toHaveBeenCalledWith('source', 2, 0)
})

test('an edition without history needs no migration controls or discard checkbox', async () => {
  vi.mocked(cms.reviewCmsPublishedDeletion).mockResolvedValue(empty)
  vi.mocked(cms.deleteCmsPublishedEdition).mockResolvedValue({
    version_id: 'source',
    migrated: 0,
    discarded: 0,
  })
  const user = userEvent.setup()
  const onDeleted = vi.fn()
  render(
    <PublishedDeletionReview
      source={source}
      editions={[source]}
      onDismiss={vi.fn()}
      onDeleted={onDeleted}
    />,
  )
  await screen.findByText('No historical playthrough data to migrate.')
  expect(screen.queryByRole('combobox')).toBeNull()
  expect(screen.queryByRole('checkbox')).toBeNull()
  expect(screen.getByRole('button', { name: 'Cancel' })).toBeEnabled()
  await user.click(screen.getByRole('button', { name: 'Delete edition' }))
  expect(onDeleted).toHaveBeenCalledWith('source', 0, 0)
})

test('the discard checkbox can be selected before migration even if an open group session blocks deletion', async () => {
  vi.mocked(cms.reviewCmsPublishedDeletion).mockResolvedValue({
    ...empty,
    individual_runs: 14,
    open_groups: 1,
  })
  const user = userEvent.setup()
  render(
    <PublishedDeletionReview
      source={source}
      editions={[source, destination]}
      onDismiss={vi.fn()}
      onDeleted={vi.fn()}
    />,
  )
  const discard = await screen.findByRole('checkbox', {
    name: 'Delete unmigrated history?',
  })
  expect(screen.queryByText(/14 active playthroughs/)).toBeNull()
  await user.click(discard)
  expect(discard).toBeChecked()
  expect(screen.getByRole('button', { name: 'Delete edition' })).toBeDisabled()
})

test('active standalone runs can be discarded without starting migration', async () => {
  vi.mocked(cms.reviewCmsPublishedDeletion).mockResolvedValue({
    ...empty,
    individual_runs: 2,
    active_individual_runs_to_discard: 2,
  })
  vi.mocked(cms.deleteCmsPublishedEdition).mockResolvedValue({
    version_id: 'source',
    migrated: 0,
    discarded: 2,
  })
  const user = userEvent.setup()
  render(
    <PublishedDeletionReview
      source={source}
      editions={[source, destination]}
      onDismiss={vi.fn()}
      onDeleted={vi.fn()}
    />,
  )
  await user.click(
    await screen.findByRole('checkbox', { name: 'Delete unmigrated history?' }),
  )
  const remove = screen.getByRole('button', { name: 'Delete edition' })
  expect(remove).toBeEnabled()
  await user.click(remove)
  expect(cms.deleteCmsPublishedEdition).toHaveBeenCalledWith(
    'source',
    expect.objectContaining({ target: null }),
    {},
  )
})

test('complete remaps enable Delete even when active standalone runs will be discarded', async () => {
  const migrated = {
    ...plan,
    active_individual_runs_to_discard: 14,
    choices: [{ ...plan.choices[0], successor: 'pay' }],
    bills: [{ ...plan.bills[0], successor: 'new-bill' }],
  }
  vi.mocked(cms.reviewCmsPublishedDeletion)
    .mockResolvedValueOnce({
      ...empty,
      individual_runs: 34,
      active_individual_runs_to_discard: 14,
    })
    .mockResolvedValueOnce(migrated)
  vi.mocked(cms.deleteCmsPublishedEdition).mockResolvedValue({
    version_id: 'source',
    migrated: 20,
    discarded: 14,
  })
  const user = userEvent.setup()
  render(
    <PublishedDeletionReview
      source={source}
      editions={[source, destination]}
      onDismiss={vi.fn()}
      onDeleted={vi.fn()}
    />,
  )
  await user.selectOptions(
    await screen.findByLabelText('Destination edition'),
    'next',
  )
  await user.click(screen.getByRole('button', { name: 'Migrate' }))
  const remove = screen.getByRole('button', { name: 'Delete edition' })
  await waitFor(() => expect(remove).toBeEnabled())
  expect(
    screen.queryByRole('checkbox', { name: 'Delete unmigrated history?' }),
  ).toBeNull()
  await user.click(remove)
  expect(cms.deleteCmsPublishedEdition).toHaveBeenCalledWith(
    'source',
    migrated,
    {},
  )
})
