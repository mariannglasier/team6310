import { FieldInfo } from '../../../components/ui/FieldInfo'
import { FieldInspection } from '../../../components/ui/fieldInspection'
import { useRef, useState } from 'react'
import { Button } from '../../../components/ui/Button'
import { DeleteControl } from '../../../components/ui/DeleteControl'
import { Dialog } from '../../../components/ui/Dialog'
import {
  Form,
  RequiredFieldLegend,
  SelectField,
  TextAreaField,
  TextField,
} from '../../../components/ui/FormFields'
import {
  readCmsDraft,
  writeCmsPopupEvent,
  type CmsContent,
  type CmsPopupEvent,
  type CmsPopupFields,
} from '../../../services/cms'
import {
  NumericalAmountField,
  type NumericalControls,
} from './NumericalUpdates'

const defaults: CmsPopupFields = {
  cause_choice_id: null,
  cause_bill_expense_id: null,
  delay_in_days: 1,
  visible: false,
  description: '',
  missed_work_days: 0,
  weekly_pay_effect: 'unchanged',
  weekly_pay_change: 0,
  balance_change: 0,
}

export function PopupEventEditor({
  content,
  initialEventId,
  busy,
  navigate,
  perform,
  onDirtyChange,
  onSaved,
  numerical,
}: {
  content: CmsContent
  initialEventId?: string
  busy: boolean
  navigate: (action: () => void) => void
  perform: (action: () => Promise<void>) => Promise<void>
  onDirtyChange: (dirty: boolean) => void
  onSaved: (content: CmsContent) => Promise<void>
  numerical?: NumericalControls
}) {
  const initialEvent = content.popup_events?.find(
    (event) => event.popup_event_id === initialEventId,
  )
  const [eventId, setEventId] = useState<string | null>(
    initialEvent?.popup_event_id ?? null,
  )
  const [fields, setFields] = useState<CmsPopupFields | null>(
    initialEvent ?? null,
  )
  const [dirty, setDirty] = useState(false)
  const readOnly = content.edition?.status === 'published'
  const [query, setQuery] = useState('')
  const [removing, setRemoving] = useState<CmsPopupEvent | null>(null)
  const request = useRef<{ payload: string; id: string } | null>(null)
  const choices = content.choices ?? []
  const expenses = content.expenses ?? []
  const events = content.popup_events ?? []
  const scenarioNames = new Map(
    content.scenarios.map((s) => [s.scenario_id, s.title]),
  )
  const sortedChoices = [...choices].sort((first, second) => {
    const firstScenario = first.scenario_id ?? ''
    const secondScenario = second.scenario_id ?? ''
    return (
      (scenarioNames.get(firstScenario) ?? 'Scenario').localeCompare(
        scenarioNames.get(secondScenario) ?? 'Scenario',
      ) || firstScenario.localeCompare(secondScenario)
    )
  })
  const personaNames = new Map(
    content.personas.map((p) => [p.persona_id, p.name]),
  )
  const causes = new Map<string, string>([
    ...sortedChoices.flatMap((choice) =>
      choice.choice_id
        ? [
            [
              `choice:${choice.choice_id}`,
              `${scenarioNames.get(choice.scenario_id ?? '') ?? 'Scenario'} → ${choice.choice_text}`,
            ] as const,
          ]
        : [],
    ),
    ...expenses.map(
      (expense) =>
        [
          `bill:${expense.expense_id}`,
          `${personaNames.get(expense.persona_id) ?? 'Household'} · ${expense.name} → Ignore the bill for now`,
        ] as const,
    ),
  ])

  function triggerValue(event: CmsPopupFields | null) {
    if (event?.cause_choice_id) return 'choice:' + event.cause_choice_id
    if (event?.cause_bill_expense_id)
      return 'bill:' + event.cause_bill_expense_id
    return ''
  }

  const triggerLabel = (event: CmsPopupEvent) =>
    causes.get(triggerValue(event)) ?? 'Unavailable trigger'
  const eventSummary = (event: CmsPopupEvent) =>
    `${event.delay_in_days} day(s) · ${event.visible ? 'Visible' : 'Hidden'}`
  const filtered = events.filter((event) =>
    `${triggerLabel(event)} ${eventSummary(event)} ${event.description ?? ''}`
      .toLowerCase()
      .includes(query.trim().toLowerCase()),
  )

  function markDirty(next: boolean) {
    setDirty(next)
    onDirtyChange(next)
  }

  function update(patch: Partial<CmsPopupFields>) {
    if (!fields) return
    const next = { ...fields, ...patch }
    setFields(next)
    const saved =
      events.find((event) => event.popup_event_id === eventId) ?? defaults
    markDirty(JSON.stringify(next) !== JSON.stringify(saved))
  }

  function select(event: CmsPopupEvent | null) {
    navigate(() => {
      setEventId(event?.popup_event_id ?? null)
      setFields(event ?? defaults)
      markDirty(false)
    })
  }

  async function save(input: CmsPopupFields | null, id = eventId) {
    const { version_id: version, revision } = content.workspace
    const payload = JSON.stringify([id, input, revision])
    if (request.current?.payload !== payload) {
      request.current = { payload, id: crypto.randomUUID() }
    }
    const saved = await writeCmsPopupEvent(
      version,
      revision,
      request.current.id,
      id,
      input,
    )
    const loaded = await readCmsDraft(version).catch(() => {
      throw new Error(
        'The popup change was saved. Reload the draft to check it before saving again.',
      )
    })
    await onSaved(loaded)
    const selectedId = input
      ? saved.popup_event_id
      : eventId === id
        ? null
        : eventId
    const selected = loaded.popup_events?.find(
      (event) => event.popup_event_id === selectedId,
    )
    setEventId(selectedId)
    setFields(selected ?? input)
    setRemoving(null)
    markDirty(false)
  }

  return (
    <section className="cms-columns" aria-label="Popup Events">
      <section className="admin-card" aria-label="Popup Events Library">
        <div className="cms-draft-heading">
          <h3>Popup Events Library</h3>
          {!readOnly && (
            <Button disabled={busy} onClick={() => select(null)}>
              New popup event
            </Button>
          )}
        </div>
        <TextField
          label="Search popup events"
          type="search"
          value={query}
          onChange={(event) => setQuery(event.target.value)}
        />
        <p className="admin-muted">{filtered.length} popup events</p>
        <ul className="cms-library">
          {filtered.map((event) => (
            <li key={event.popup_event_id} className="cms-scenario-item">
              <button
                type="button"
                disabled={busy}
                aria-current={
                  eventId === event.popup_event_id ? 'true' : undefined
                }
                onClick={() => select(event)}
              >
                <strong>{triggerLabel(event)}</strong>
                <span>{eventSummary(event)}</span>
              </button>
              {!readOnly && (
                <DeleteControl
                  className="cms-scenario-delete"
                  disabled={busy}
                  label={`Delete popup event for ${triggerLabel(event)} · ${eventSummary(event)}`}
                  onClick={() => navigate(() => setRemoving(event))}
                />
              )}
            </li>
          ))}
        </ul>
        {!filtered.length && (
          <p>
            {query.trim()
              ? 'No popup events match this search.'
              : 'No popup events yet.'}
          </p>
        )}
      </section>
      <section className="admin-card" aria-label="Popup event editor">
        {!fields ? (
          <>
            <h3>Select a popup event</h3>
            <p>Choose a popup event from this draft, or create a new one.</p>
          </>
        ) : (
          <Form
            requiredIndicator="asterisk"
            onSubmit={(event) => {
              event.preventDefault()
              if (readOnly) return
              void perform(() => save(fields))
            }}
          >
            {!readOnly && (
              <div className="cms-save-controls">
                <Button type="submit" loading={busy}>
                  Save Changes
                </Button>
                <div className="cms-save-status">
                  <span
                    aria-live="polite"
                    className={dirty ? 'cms-unsaved' : 'admin-muted'}
                  >
                    {dirty ? 'Unsaved changes' : 'No unsaved changes'}
                  </span>
                  <RequiredFieldLegend />
                </div>
              </div>
            )}
            <h3>
              {eventId
                ? readOnly
                  ? 'Popup event'
                  : 'Edit popup event'
                : 'New popup event'}
            </h3>
            <FieldInspection value={readOnly}>
              <fieldset className="cms-editor-fields" disabled={busy}>
                <SelectField
                  label="Cause choice"
                  labelAction={
                    <FieldInfo
                      label="Cause choice"
                      text="A scenario choice triggers this event when it is submitted. A bill triggers it when the player chooses Ignore the bill for now. The delay starts on the day that action is committed."
                    />
                  }
                  value={triggerValue(fields)}
                  required
                  onChange={(event) => {
                    const [kind, id] = event.target.value.split(':')
                    update({
                      cause_choice_id: kind === 'choice' ? id : null,
                      cause_bill_expense_id: kind === 'bill' ? id : null,
                    })
                  }}
                >
                  <option value="">Choose a trigger</option>
                  {[...causes].map(([value, label]) => (
                    <option key={value} value={value}>
                      {label}
                    </option>
                  ))}
                </SelectField>
                <TextField
                  label="Delay in days"
                  type="number"
                  min={1}
                  max={2147483647}
                  step={1}
                  required
                  value={fields.delay_in_days}
                  onChange={(event) =>
                    update({ delay_in_days: event.target.value })
                  }
                />
                <label>
                  <input
                    type="checkbox"
                    disabled={readOnly}
                    checked={fields.visible}
                    onChange={(event) =>
                      update({ visible: event.target.checked })
                    }
                  />
                  Visible to players
                </label>
                <TextAreaField
                  label="Description"
                  required={fields.visible}
                  value={fields.description ?? ''}
                  onChange={(event) =>
                    update({ description: event.target.value })
                  }
                />
                <TextField
                  label="Missed work days"
                  type="number"
                  min={0}
                  step="any"
                  required
                  value={fields.missed_work_days}
                  onChange={(event) =>
                    update({ missed_work_days: event.target.value })
                  }
                />
                <SelectField
                  label="Weekly pay effect"
                  value={fields.weekly_pay_effect}
                  onChange={(event) => {
                    const effect = event.target.value
                    if (
                      effect === 'unchanged' ||
                      effect === 'zero' ||
                      effect === 'add' ||
                      effect === 'percent'
                    ) {
                      update({
                        weekly_pay_effect: effect,
                        weekly_pay_change: 0,
                      })
                    }
                  }}
                >
                  <option value="unchanged">No change</option>
                  <option value="zero">Set to $0</option>
                  <option value="add">Add or subtract an amount</option>
                  <option value="percent">
                    Increase or decrease by a percentage
                  </option>
                </SelectField>
                {(fields.weekly_pay_effect === 'add' ||
                  fields.weekly_pay_effect === 'percent') && (
                  <TextField
                    label={
                      fields.weekly_pay_effect === 'percent'
                        ? 'Weekly pay change (%)'
                        : 'Weekly pay change (USD)'
                    }
                    type="number"
                    step="0.01"
                    required
                    value={fields.weekly_pay_change}
                    onChange={(event) =>
                      update({ weekly_pay_change: event.target.value })
                    }
                  />
                )}
                <NumericalAmountField
                  key={eventId ?? 'new-popup'}
                  controls={numerical}
                  row={eventId}
                  destination={{
                    table: 'popup_events',
                    column: 'balance_change',
                  }}
                  label="Balance change (USD)"
                  type="number"
                  step="0.01"
                  required
                  value={fields.balance_change}
                  onChange={(event) =>
                    update({ balance_change: event.target.value })
                  }
                />
              </fieldset>
            </FieldInspection>
          </Form>
        )}
      </section>
      <Dialog
        open={removing !== null}
        title="Remove popup event"
        description={
          removing
            ? `Remove the popup for “${triggerLabel(removing)}” from the draft?`
            : ''
        }
        onDismiss={() => setRemoving(null)}
        dismissDisabled={busy}
      >
        <Button
          variant="secondary"
          disabled={busy}
          onClick={() => setRemoving(null)}
        >
          Cancel
        </Button>
        <Button
          disabled={busy}
          onClick={() => {
            if (removing)
              void perform(() => save(null, removing.popup_event_id))
          }}
        >
          Remove popup
        </Button>
      </Dialog>
    </section>
  )
}
