import { useRef, useState } from 'react'
import { Button } from '../../../components/ui/Button'
import { Dialog } from '../../../components/ui/Dialog'
import {
  SelectField,
  TextAreaField,
  TextField,
} from '../../../components/ui/FormFields'
import {
  readCmsDraft,
  writeCmsPopupEvent,
  type CmsContent,
  type CmsPopupFields,
} from '../../../services/cms'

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
  busy,
  navigate,
  perform,
  onDirtyChange,
  onSaved,
}: {
  content: CmsContent
  busy: boolean
  navigate: (action: () => void) => void
  perform: (action: () => Promise<void>) => Promise<void>
  onDirtyChange: (dirty: boolean) => void
  onSaved: (content: CmsContent) => Promise<void>
}) {
  const [eventId, setEventId] = useState<string | null>(null)
  const [fields, setFields] = useState(defaults)
  const [removing, setRemoving] = useState(false)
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
  const cause = fields.cause_choice_id
    ? `choice:${fields.cause_choice_id}`
    : fields.cause_bill_expense_id
      ? `bill:${fields.cause_bill_expense_id}`
      : ''
  const causes = new Map([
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

  function update(patch: Partial<CmsPopupFields>) {
    setFields({ ...fields, ...patch })
    onDirtyChange(true)
  }

  function select(id: string | null) {
    navigate(() => {
      setEventId(id)
      setFields(events.find((event) => event.popup_event_id === id) ?? defaults)
      onDirtyChange(false)
    })
  }

  async function save(input: CmsPopupFields | null) {
    const { version_id: version, revision } = content.workspace
    const payload = JSON.stringify([eventId, input, revision])
    if (request.current?.payload !== payload) {
      request.current = { payload, id: crypto.randomUUID() }
    }
    const saved = await writeCmsPopupEvent(
      version,
      revision,
      request.current.id,
      eventId,
      input,
    )
    const loaded = await readCmsDraft(version).catch(() => {
      throw new Error(
        'The popup change was saved. Reload the draft to check it before saving again.',
      )
    })
    await onSaved(loaded)
    setEventId(input ? saved.popup_event_id : null)
    setFields(
      input
        ? (loaded.popup_events?.find(
            (event) => event.popup_event_id === saved.popup_event_id,
          ) ?? input)
        : defaults,
    )
    setRemoving(false)
    onDirtyChange(false)
  }

  return (
    <section className="cms-columns" aria-label="Popup Events">
      <div className="admin-card">
        <h3>Popup Events</h3>
        <Button disabled={busy} onClick={() => select(null)}>
          New popup event
        </Button>
        <ul>
          {events.map((event) => (
            <li key={event.popup_event_id}>
              <Button
                variant="secondary"
                disabled={busy}
                onClick={() => select(event.popup_event_id)}
              >
                {causes.get(
                  event.cause_choice_id
                    ? `choice:${event.cause_choice_id}`
                    : `bill:${event.cause_bill_expense_id}`,
                )}
                {' · '}
                {event.delay_in_days} day(s) ·{' '}
                {event.visible ? 'Visible' : 'Hidden'}
              </Button>
            </li>
          ))}
        </ul>
      </div>
      <form
        className="admin-card"
        onSubmit={(event) => {
          event.preventDefault()
          void perform(() => save(fields))
        }}
      >
        <h3>{eventId ? 'Edit popup event' : 'New popup event'}</h3>
        <fieldset className="cms-editor-fields" disabled={busy}>
          <SelectField
            label="Cause choice"
            value={cause}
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
            onChange={(event) => update({ delay_in_days: event.target.value })}
          />
          <label>
            <input
              type="checkbox"
              checked={fields.visible}
              onChange={(event) => update({ visible: event.target.checked })}
            />
            Visible to players
          </label>
          <TextAreaField
            label="Description"
            required={fields.visible}
            value={fields.description ?? ''}
            onChange={(event) => update({ description: event.target.value })}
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
                update({ weekly_pay_effect: effect, weekly_pay_change: 0 })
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
          <TextField
            label="Balance change (USD)"
            type="number"
            step="0.01"
            required
            value={fields.balance_change}
            onChange={(event) => update({ balance_change: event.target.value })}
          />
          <Button type="submit">Save popup event</Button>
          {eventId && (
            <Button variant="secondary" onClick={() => setRemoving(true)}>
              Remove popup event
            </Button>
          )}
        </fieldset>
      </form>
      <Dialog
        open={removing}
        title="Remove popup event"
        description="Remove this popup from the draft?"
        onDismiss={() => setRemoving(false)}
        dismissDisabled={busy}
      >
        <Button
          variant="secondary"
          disabled={busy}
          onClick={() => setRemoving(false)}
        >
          Cancel
        </Button>
        <Button disabled={busy} onClick={() => void perform(() => save(null))}>
          Remove popup
        </Button>
      </Dialog>
    </section>
  )
}
