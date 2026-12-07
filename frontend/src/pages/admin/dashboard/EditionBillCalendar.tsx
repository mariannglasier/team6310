import { useEffect, useState } from 'react'
import { Button } from '../../../components/ui/Button'
import { Form, TextField } from '../../../components/ui/FormFields'
import {
  readCmsDraft,
  setCmsBillCalendar,
  type CmsContent,
} from '../../../services/cms'

export function EditionBillCalendar({
  content,
  busy,
  perform,
  onDirtyChange,
  onSaved,
}: {
  content: CmsContent
  busy: boolean
  perform: (action: () => Promise<void>) => Promise<void>
  onDirtyChange: (dirty: boolean) => void
  onSaved: (loaded: CmsContent) => Promise<void>
}) {
  const readOnly = content.edition?.status === 'published'
  const [initial] = useState(() =>
    Array.from({ length: 6 }, (_, index) =>
      String(content.bill_days?.[index] ?? ''),
    ),
  )
  const [days, setDays] = useState(initial)
  const dirty = days.some((day, index) => day !== initial[index])
  useEffect(() => onDirtyChange(dirty), [dirty, onDirtyChange])
  useEffect(() => () => onDirtyChange(false), [onDirtyChange])
  return (
    <Form
      aria-label="Edition bill calendar"
      className="admin-card"
      onSubmit={(event) => {
        event.preventDefault()
        if (readOnly) return
        void perform(async () => {
          const dates = days.map(Number)
          if (
            new Set(dates).size !== 6 ||
            dates.some((day) => !Number.isInteger(day) || day < 1 || day > 30)
          ) {
            throw new Error(
              'Choose six distinct bill days between Day 1 and Day 30.',
            )
          }
          const { version_id, revision } = content.workspace
          await setCmsBillCalendar(version_id, revision, dates)
          await onSaved(
            await readCmsDraft(version_id).catch(() => {
              throw new Error(
                'The calendar save may have completed. Reload the draft to check.',
              )
            }),
          )
        })
      }}
    >
      <h3>Bill days</h3>
      <p>
        All households share these six days. Set each expense to a specific day
        or Random draw in Personas.
      </p>
      <fieldset disabled={busy || readOnly} className="cms-inline">
        {days.map((day, index) => (
          <TextField
            key={index}
            label={'Bill day ' + (index + 1)}
            type="number"
            min="1"
            max="30"
            step="1"
            required
            value={day}
            onChange={(event) =>
              setDays(
                days.map((value, slot) =>
                  slot === index ? event.target.value : value,
                ),
              )
            }
          />
        ))}
      </fieldset>
      {!readOnly && (
        <Button type="submit" loading={busy} disabled={!dirty}>
          Save bill days
        </Button>
      )}
    </Form>
  )
}
