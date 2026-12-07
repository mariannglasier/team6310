import { useEffect, useState } from 'react'
import { plural } from '../../../components/admin/format'
import { Button } from '../../../components/ui/Button'
import { Dialog } from '../../../components/ui/Dialog'
import { SelectField } from '../../../components/ui/FormFields'
import {
  deleteCmsPublishedEdition,
  reviewCmsPublishedDeletion,
  type CmsPublishedEdition,
  type EditionDeletionReview,
  type EditionHistoryLocation,
  type EditionHistoryMappings,
} from '../../../services/cms'

type MappingKind = keyof EditionHistoryMappings
type VisibleLocations = Record<MappingKind, string[]>
type Option = { id: string; label: string }

const kinds: MappingKind[] = ['personas', 'bills', 'choices']
const unmapped = (row: EditionHistoryLocation) => !row.valid || !row.successor
const selectedSuccessor = (row: EditionHistoryLocation) =>
  row.valid ? (row.successor ?? '') : ''
const unresolvedLocations = (
  review: EditionDeletionReview,
): VisibleLocations => ({
  personas: review.personas.filter(unmapped).map((row) => row.id),
  bills: review.bills.filter(unmapped).map((row) => row.id),
  choices: review.choices.filter(unmapped).map((row) => row.id),
})

function RemapName({ name }: { name: string }) {
  return (
    <th scope="row" className="cms-remap-name" tabIndex={0}>
      <span>{name}</span>
      <span className="cms-remap-full-name" aria-hidden="true">
        {name}
      </span>
    </th>
  )
}

function RemapSelect({
  type,
  label,
  value,
  options,
  disabled,
  onChange,
}: {
  type: string
  label: string
  value: string
  options: Option[]
  disabled: boolean
  onChange?: (value: string) => void
}) {
  const selected = options.find((option) => option.id === value)
  return (
    <label className="cms-remap-picker">
      <span>{type}:</span>
      <span className="cms-remap-square" data-mapped={!!selected}>
        <span aria-hidden="true">{selected ? '✓' : '▾'}</span>
        <select
          aria-label={label}
          disabled={disabled}
          value={selected?.id ?? ''}
          onChange={(event) => onChange?.(event.target.value)}
        >
          <option value="">Unmapped</option>
          {options.map((option) => (
            <option key={option.id} value={option.id}>
              {option.label}
            </option>
          ))}
        </select>
        <span
          className="cms-remap-preview"
          aria-hidden="true"
          title={selected?.label}
        >
          {selected?.label ?? 'Unmapped'}
        </span>
      </span>
    </label>
  )
}

function ChoiceMapping({
  choice,
  review,
  busy,
  onChange,
}: {
  choice: EditionDeletionReview['choices'][number]
  review: EditionDeletionReview
  busy: boolean
  onChange: (id: string | null) => void
}) {
  const scenarios = review.destination_scenarios.filter(
    (scenario) =>
      !scenario.persona_id ||
      !choice.personas.length ||
      (choice.personas.length === 1 &&
        choice.personas[0] === scenario.persona_id),
  )
  const choiceId = selectedSuccessor(choice)
  const saved = scenarios.find((scenario) =>
    scenario.choices.some((option) => option.id === choiceId),
  )
  const [scenarioId, setScenarioId] = useState(saved?.id ?? '')
  const selected = scenarios.find((scenario) => scenario.id === scenarioId)
  return (
    <>
      <RemapSelect
        type="Scenario"
        label={`Scenario for ${choice.label}`}
        value={scenarioId}
        options={scenarios.map((scenario) => ({
          id: scenario.id,
          label: scenario.persona
            ? `${scenario.title} : ${scenario.persona}`
            : scenario.title,
        }))}
        disabled={busy}
        onChange={(id) => {
          setScenarioId(id)
          if (choiceId && id !== saved?.id) onChange(null)
        }}
      />
      <RemapSelect
        type="Choice"
        label={`Choice for ${choice.label}`}
        value={choiceId}
        options={selected?.choices ?? []}
        disabled={busy || !selected}
        onChange={(id) => onChange(id || null)}
      />
    </>
  )
}

export function PublishedDeletionReview({
  source,
  editions,
  onDismiss,
  onDeleted,
}: {
  source: CmsPublishedEdition
  editions: CmsPublishedEdition[]
  onDismiss: () => void
  onDeleted: (id: string, migrated: number, discarded: number) => void
}) {
  const [target, setTarget] = useState('')
  const [discardReview, setDiscardReview] = useState<EditionDeletionReview>()
  const [migration, setMigration] = useState<EditionDeletionReview>()
  const [visible, setVisible] = useState<VisibleLocations>({
    personas: [],
    choices: [],
    bills: [],
  })
  const [mappings, setMappings] = useState<EditionHistoryMappings>({})
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(true)
  const [confirmed, setConfirmed] = useState(false)
  const sourceId = source.version_id

  useEffect(() => {
    let current = true
    void reviewCmsPublishedDeletion(sourceId, null, {})
      .then((result) => {
        if (current) setDiscardReview(result)
      })
      .catch((failure: unknown) => {
        if (current)
          setError(
            failure instanceof Error
              ? failure.message
              : 'Unable to review deletion.',
          )
      })
      .finally(() => {
        if (current) setBusy(false)
      })
    return () => {
      current = false
    }
  }, [sourceId])

  async function refresh(
    nextTarget: string,
    nextMappings: EditionHistoryMappings,
    reset = false,
  ) {
    setBusy(true)
    setError('')
    setConfirmed(false)
    try {
      const result = await reviewCmsPublishedDeletion(
        sourceId,
        nextTarget,
        nextMappings,
      )
      const unmatched = unresolvedLocations(result)
      setMigration(result)
      setMappings(nextMappings)
      setVisible((previous) =>
        reset
          ? unmatched
          : {
              personas: [
                ...new Set([...previous.personas, ...unmatched.personas]),
              ],
              bills: [...new Set([...previous.bills, ...unmatched.bills])],
              choices: [
                ...new Set([...previous.choices, ...unmatched.choices]),
              ],
            },
      )
    } catch (failure) {
      setError(
        failure instanceof Error
          ? failure.message
          : 'Unable to review deletion.',
      )
    } finally {
      setBusy(false)
    }
  }

  function map(
    kind: MappingKind,
    location: EditionHistoryLocation,
    id: string | null,
  ) {
    void refresh(target, {
      ...mappings,
      [kind]: { ...mappings[kind], [location.id]: id },
    })
  }

  const usingMigration = !!migration && migration.target === target
  const currentReview = usingMigration ? migration : discardReview
  const individualRuns =
    discardReview?.individual_runs ??
    discardReview?.personas.reduce((count, row) => count + row.records, 0) ??
    0
  const groups = discardReview?.groups ?? 0
  const hasHistory = !!(
    individualRuns ||
    groups ||
    discardReview?.group_votes ||
    discardReview?.personas.some((row) => row.records > 0)
  )
  const blocked =
    !currentReview ||
    currentReview.live ||
    currentReview.active_runs > 0 ||
    currentReview.open_groups > 0
  const needsDiscard =
    hasHistory &&
    (!usingMigration ||
      kinds.some((kind) => currentReview?.[kind].some(unmapped)))
  const canDelete = !busy && !blocked && (!needsDiscard || confirmed)
  const personas = usingMigration
    ? migration.personas.filter((row) => visible.personas.includes(row.id))
    : []
  const bills = usingMigration
    ? migration.bills.filter((row) => visible.bills.includes(row.id))
    : []
  const choices = usingMigration
    ? migration.choices.filter((row) => visible.choices.includes(row.id))
    : []
  const hasRemaps = !!(personas.length || bills.length || choices.length)

  async function remove() {
    if (!currentReview || !canDelete) return
    setBusy(true)
    setError('')
    try {
      const result = await deleteCmsPublishedEdition(
        sourceId,
        currentReview,
        usingMigration ? mappings : {},
      )
      onDeleted(result.version_id, result.migrated, result.discarded)
    } catch (failure) {
      setError(
        failure instanceof Error
          ? failure.message
          : 'Unable to delete the edition. Reload to verify its status.',
      )
      setConfirmed(false)
    } finally {
      setBusy(false)
    }
  }

  return (
    <Dialog
      open
      title="Delete published edition"
      className={hasRemaps ? 'cms-edition-deletion-wide' : undefined}
      description={
        discardReview
          ? hasHistory
            ? `Deleting a published edition will discard all historical data regarding its playthroughs unless they are migrated to a newer version. What would you like to do with this version’s ${plural(individualRuns, 'playthrough')} and ${plural(groups, 'group session')}?`
            : 'No historical playthrough data to migrate.'
          : 'Checking for historical playthrough data…'
      }
      dismissLabel="Cancel"
      dismissDisabled={busy}
      onDismiss={onDismiss}
      content={
        <div className="cms-edition-deletion">
          {error && <p role="alert">{error}</p>}
          {currentReview?.live && (
            <p role="alert">
              Select a different Live edition before deleting this edition.
            </p>
          )}
          {hasHistory && (
            <div className="cms-edition-destination">
              <SelectField
                label="Destination edition"
                value={target}
                disabled={busy}
                onChange={(event) => {
                  setTarget(event.target.value)
                  setMigration(undefined)
                  setConfirmed(false)
                }}
              >
                <option value="">Choose a newer edition</option>
                {editions
                  .filter(
                    (edition) => edition.version_number > source.version_number,
                  )
                  .map((edition) => (
                    <option key={edition.version_id} value={edition.version_id}>
                      Edition {edition.version_number} · {edition.name}
                    </option>
                  ))}
              </SelectField>
              <Button
                variant="secondary"
                disabled={busy || !target}
                onClick={() => void refresh(target, {}, true)}
              >
                Migrate
              </Button>
            </div>
          )}
          {hasRemaps && migration && (
            <div className="cms-remap-scroll">
              <table className="cms-remap-table" aria-label="History remapping">
                <colgroup>
                  <col className="cms-remap-name-column" />
                  <col />
                </colgroup>
                {!!personas.length && (
                  <tbody>
                    <tr>
                      <th colSpan={2} scope="colgroup">
                        Playthroughs
                      </th>
                    </tr>
                    {personas.map((row) => (
                      <tr key={row.id}>
                        <RemapName name={row.label} />
                        <td>
                          <div className="cms-remap-controls">
                            <RemapSelect
                              type="Persona"
                              label={`Persona for ${row.label}`}
                              value={selectedSuccessor(row)}
                              options={migration.destination_personas.map(
                                (persona) => ({
                                  id: persona.id,
                                  label: persona.name,
                                }),
                              )}
                              disabled={busy}
                              onChange={(id) =>
                                map('personas', row, id || null)
                              }
                            />
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                )}
                {!!bills.length && (
                  <tbody>
                    <tr>
                      <th colSpan={2} scope="colgroup">
                        Persona Expenses
                      </th>
                    </tr>
                    {bills.map((row) => (
                      <tr key={row.id}>
                        <RemapName
                          name={`${row.label} · ${row.source_persona}`}
                        />
                        <td>
                          <div className="cms-remap-controls">
                            <RemapSelect
                              type="Persona"
                              label={`Locked persona for ${row.label}`}
                              value={row.persona ?? ''}
                              options={migration.destination_personas.map(
                                (persona) => ({
                                  id: persona.id,
                                  label: persona.name,
                                }),
                              )}
                              disabled
                            />
                            <RemapSelect
                              type="Bill"
                              label={`Bill for ${row.label}`}
                              value={selectedSuccessor(row)}
                              options={migration.destination_bills.filter(
                                (bill) => bill.persona_id === row.persona,
                              )}
                              disabled={busy || !row.persona}
                              onChange={(id) => map('bills', row, id || null)}
                            />
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                )}
                {!!choices.length && (
                  <tbody>
                    <tr>
                      <th colSpan={2} scope="colgroup">
                        Choices
                      </th>
                    </tr>
                    {choices.map((row) => (
                      <tr key={row.id}>
                        <RemapName name={`${row.scenario} · ${row.label}`} />
                        <td>
                          <div className="cms-remap-controls">
                            <ChoiceMapping
                              choice={row}
                              review={migration}
                              busy={busy}
                              onChange={(id) => map('choices', row, id)}
                            />
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                )}
              </table>
            </div>
          )}
          {needsDiscard && (
            <label>
              <input
                type="checkbox"
                checked={confirmed}
                disabled={busy}
                onChange={(event) => setConfirmed(event.target.checked)}
              />{' '}
              Delete unmigrated history?
            </label>
          )}
        </div>
      }
    >
      <Button
        variant="danger"
        title={
          currentReview?.active_runs || currentReview?.open_groups
            ? 'This edition still has a game in progress'
            : undefined
        }
        loading={busy}
        disabled={!canDelete}
        onClick={() => void remove()}
      >
        Delete edition
      </Button>
    </Dialog>
  )
}
