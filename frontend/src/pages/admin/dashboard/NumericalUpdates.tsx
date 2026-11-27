import { useEffect, useState } from 'react'
import { Button } from '../../../components/ui/Button'
import { Dialog } from '../../../components/ui/Dialog'
import { SelectField } from '../../../components/ui/FormFields'
import {
  readCmsDraft,
  readNumericalAssociations,
  readNumericalField,
  setNumericalConnection,
  type CmsContent,
  type CmsDraft,
  type NumericalAssociation,
  type NumericalDestination,
  type NumericalField,
} from '../../../services/cms'

export interface NumericalControls {
  workspace: CmsDraft
  disabled?: boolean
  readOnly?: boolean
  perform: (action: () => Promise<void>) => Promise<void>
  onSaved: (content: CmsContent, message: string) => Promise<void>
}

const fields = {
  balance_change: 'Balance effect',
  upfront_cost: 'Upfront cost',
  median_hourly_wage: 'Hourly wage',
  amount: 'Bill principal',
  late_fee_amount: 'Late fee',
  clothing_cost: 'Interview clothing price',
}
const currency = new Intl.NumberFormat('en-US', {
  style: 'currency',
  currency: 'USD',
})
const date = (value: string) => new Date(value).toLocaleDateString()

function status(
  status: NumericalField['status'],
  overridden: boolean,
  issue?: string | null,
) {
  if (status === 'missing') return 'Destination missing'
  if (status === 'ambiguous' || issue) return 'Needs review'
  if (status === 'paused') return 'Paused'
  if (overridden) return 'Manually overridden'
  return status === 'confirmed' ? 'Connected' : 'Staff managed'
}

export function NumericalFieldPanel({
  controls,
  row,
  destination,
}: {
  controls: NumericalControls
  row: string | null
  destination: NumericalDestination
}) {
  const [expanded, setExpanded] = useState(false)
  const { version_id: version, revision } = controls.workspace
  const { column } = destination
  return (
    <details
      className="cms-numerical"
      onToggle={(event) => setExpanded(event.currentTarget.open)}
    >
      <summary>{fields[column]} automatic updates</summary>
      {expanded &&
        (row ? (
          <NumericalFieldDetails
            key={`${version}:${revision}:${row}:${column}`}
            controls={controls}
            row={row}
            {...destination}
          />
        ) : (
          <p>Save this item before connecting a calculation.</p>
        ))}
    </details>
  )
}

function NumericalFieldDetails({
  controls,
  row,
  table,
  column,
}: { controls: NumericalControls; row: string } & NumericalDestination) {
  const [field, setField] = useState<NumericalField>()
  const [selection, setSelection] = useState<string>()
  const [dialog, setDialog] = useState<'pause' | 'confirm' | null>(null)
  const [error, setError] = useState('')
  const [attempt, setAttempt] = useState(0)
  const version = controls.workspace.version_id
  useEffect(() => {
    let active = true
    void readNumericalField(version, row, {
      table,
      column,
    } as NumericalDestination)
      .then((result) => {
        if (active) setField(result)
      })
      .catch(() => {
        if (active) setError('Automatic update information is unavailable.')
      })
    return () => {
      active = false
    }
  }, [version, row, table, column, attempt])

  if (error)
    return (
      <p role="alert">
        {error}{' '}
        <Button
          variant="text"
          onClick={() => {
            setError('')
            setAttempt(attempt + 1)
          }}
        >
          Retry
        </Button>
      </p>
    )
  if (!field) return <p role="status">Loading automatic updates…</p>
  if (!field.exists && !field.status)
    return (
      <p>
        {column === 'clothing_cost'
          ? 'This edition has no saved clothing price.'
          : 'This destination is missing. Its connection is held.'}
      </p>
    )
  const selectedKey = selection ?? field.connected?.key ?? ''
  const selected = field.calculations.find(
    (option) => option.key === selectedKey,
  )
  const actionLabel =
    field.status === 'ambiguous' || field.issue
      ? 'Reconfirm'
      : field.status === 'paused' || field.overridden
        ? 'Resume automatic updates'
        : field.status === 'confirmed'
          ? 'Change calculation'
          : 'Connect calculation'
  const summary = status(field.status, field.overridden, field.issue)
  return (
    <div className="cms-numerical__fields">
      <p>
        <strong>{summary}</strong> · Current saved value{' '}
        {field.value === null ? 'unavailable' : currency.format(field.value)}
      </p>
      {column === 'balance_change' && (
        <p>
          This signed amount is applied to the household balance when the choice
          commits. The available price calculations produce a cost.
        </p>
      )}
      {column === 'upfront_cost' && (
        <p>
          Individual play checks that the household has this amount on hand
          before applying the balance effect. The check itself makes no
          deduction.
        </p>
      )}
      {table === 'persona_expenses' && (
        <p>
          Existing individual and group bills keep the amounts recorded for
          their edition. A late fee is incurred once when the bill is ignored.
        </p>
      )}
      {column === 'clothing_cost' && (
        <p>
          This price is used for individual interviews in the edition-priced
          runtime. The captured group runtime uses a fixed $60 price.
        </p>
      )}
      {field.connected && (
        <p>
          Connected calculation · {field.connected.label} (
          {field.connected.provider})
          {field.connected.context && ` · ${field.connected.context}`}
          {field.connected.baseline != null &&
            ` · ${currency.format(field.connected.baseline)} baseline · ${field.connected.baseline_period}`}
        </p>
      )}
      {field.issue && <p>{field.issue}</p>}
      {field.overridden && (
        <p>
          A saved manual change holds this value. Returning to an earlier amount
          leaves the hold in place until staff explicitly resume updates.
        </p>
      )}
      {field.status === 'confirmed' && !field.observation && (
        <p>No accepted observation for this connection yet.</p>
      )}
      {field.observation && (
        <p>
          Last accepted observation ·{' '}
          {field.observation.period ?? date(field.observation.recorded_at)} ·{' '}
          {currency.format(field.observation.cents / 100)}
        </p>
      )}
      {field.latest && (
        <p>
          Last refresh · {date(field.latest.recorded_at)} ·{' '}
          {field.latest.outcome === 'unchanged'
            ? 'No edition change'
            : field.latest.outcome === 'fixture'
              ? 'Simulated test refresh'
              : 'Edition published'}
          {field.status === 'confirmed' &&
            !field.overridden &&
            !field.latest.available &&
            ' · Update unavailable for this connection'}
          {field.latest.warning && <> · {field.latest.warning}</>}
        </p>
      )}
      {field.history.length > 0 && (
        <details>
          <summary>
            Last applied {currency.format(field.history[0].after_cents / 100)} ·{' '}
            {date(field.history[0].recorded_at)}
          </summary>
          <ul>
            {field.history.map((change) => (
              <li key={change.version_id}>
                {date(change.recorded_at)} ·{' '}
                {currency.format(change.before_cents / 100)} →{' '}
                {currency.format(change.after_cents / 100)}
                {change.period && ` · Observation ${change.period}`}
              </li>
            ))}
          </ul>
        </details>
      )}
      {field.events.length > 0 && (
        <details>
          <summary>Connection history in this edition</summary>
          <ul>
            {field.events.map((event, index) => (
              <li key={index}>
                {date(event.recorded_at)} ·{' '}
                {status(event.status, event.overridden)}
              </li>
            ))}
          </ul>
        </details>
      )}
      {!controls.readOnly && field.exists && (
        <>
          {field.calculations.length > 0 ? (
            <SelectField
              label={`Calculation for ${fields[column].toLowerCase()}`}
              disabled={controls.disabled}
              value={selected?.key ?? ''}
              onChange={(event) => setSelection(event.target.value)}
            >
              <option value="">Choose a calculation</option>
              {field.calculations.map((option) => (
                <option value={option.key} key={option.key}>
                  {option.label}
                </option>
              ))}
            </SelectField>
          ) : (
            <p>
              No calculation is available for this saved field.
              {table === 'choices' &&
                ' Tax automation and choices with fixed dollar claims require separate copy review.'}
            </p>
          )}
          {selected && (
            <div>
              <p>
                {selected.provider}
                {selected.context && ` · ${selected.context}`}
              </p>
              {selected.baseline != null ? (
                <p>
                  Uses published consumer prices to update{' '}
                  {fields[column].toLowerCase()} from a{' '}
                  {currency.format(selected.baseline)} baseline in{' '}
                  {selected.baseline_period} ({selected.series}). If category
                  data is unavailable, the calculation may use all-items CPI.
                </p>
              ) : table === 'jobs' ? (
                <p>
                  Uses the published median hourly wage for this occupation and
                  area. Older wage releases cannot replace a more recent
                  accepted release.
                </p>
              ) : selected.provider === 'RentCast' ? (
                <p>
                  Uses local rental listings for the selected bedroom and
                  household share profile. Check that the profile fits this
                  household.
                </p>
              ) : (
                <p>
                  Uses EIA monthly revenue and customer counts for Georgia
                  residential electricity.
                </p>
              )}
              <Button
                variant="secondary"
                disabled={
                  controls.disabled ||
                  (field.status === 'confirmed' &&
                    !field.overridden &&
                    !field.issue &&
                    selected.key === field.connected?.key)
                }
                onClick={() => setDialog('confirm')}
              >
                {actionLabel}
              </Button>
            </div>
          )}
          {field.status === 'confirmed' && (
            <Button
              variant="secondary"
              disabled={controls.disabled}
              onClick={() => setDialog('pause')}
            >
              Pause automatic updates
            </Button>
          )}
          {controls.disabled && (
            <p>
              Save or discard pending edits before changing automatic updates.
            </p>
          )}
        </>
      )}
      <Dialog
        open={dialog !== null}
        title={
          dialog === 'pause'
            ? 'Pause automatic updates?'
            : 'Confirm automatic updates?'
        }
        description={
          dialog === 'pause'
            ? 'The current value will be kept. Publish this draft to put the pause into effect.'
            : `Connect ${selected?.label ?? 'this calculation'} to the saved ${fields[column].toLowerCase()}? This clears any manual hold on this field. Automatic updates take effect after publication.`
        }
        onDismiss={() => setDialog(null)}
        dismissLabel="Cancel"
      >
        <Button
          disabled={controls.disabled}
          onClick={() => {
            const action = dialog
            if (!action) return
            setDialog(null)
            void controls.perform(async () => {
              await setNumericalConnection(
                controls.workspace,
                row,
                { table, column } as NumericalDestination,
                action,
                action === 'confirm' ? selected?.key : undefined,
              )
              const loaded = await readCmsDraft(version).catch(() => {
                throw new Error(
                  'The connection was saved. Reload the draft to recover its current revision before making further changes.',
                )
              })
              await controls.onSaved(
                loaded,
                action === 'pause'
                  ? 'Automatic updates paused in this draft.'
                  : 'Calculation confirmed in this draft.',
              )
            })
          }}
        >
          Confirm
        </Button>
      </Dialog>
    </div>
  )
}

export function NumericalUpdates({
  controls,
}: {
  controls: NumericalControls
}) {
  const [rows, setRows] = useState<NumericalAssociation[]>()
  const [error, setError] = useState(false)
  const [attempt, setAttempt] = useState(0)
  const version = controls.workspace.version_id
  useEffect(() => {
    let active = true
    void readNumericalAssociations(version)
      .then((result) => {
        if (active) {
          setRows(result.associations)
          setError(false)
        }
      })
      .catch(() => {
        if (active) setError(true)
      })
    return () => {
      active = false
    }
  }, [version, controls.workspace.revision, attempt])
  return (
    <section className="admin-card">
      <h3>Automatic updates</h3>
      <p>
        Connections belong to this edition. Changes saved here take effect when
        the draft is published.
      </p>
      <NumericalFieldPanel
        controls={controls}
        row={version}
        destination={{
          table: 'scenario_edition_prices',
          column: 'clothing_cost',
        }}
      />
      {error ? (
        <p role="alert">
          Unable to load numerical connections.{' '}
          <Button variant="text" onClick={() => setAttempt(attempt + 1)}>
            Retry
          </Button>
        </p>
      ) : !rows ? (
        <p role="status">Loading numerical connections…</p>
      ) : rows.length === 0 ? (
        <p>No calculations are connected in this edition.</p>
      ) : (
        <ul>
          {rows
            .filter((row) => row.table_name !== 'scenario_edition_prices')
            .map((row) => (
              <li key={row.association_id}>
                <strong>
                  {row.context.title ??
                    row.context.name ??
                    row.context.choice_text ??
                    fields[row.column_name]}
                </strong>
                {' · '}
                {fields[row.column_name]} · {status(row.status, row.overridden)}
                <NumericalFieldPanel
                  controls={controls}
                  row={row.row_id}
                  destination={
                    {
                      table: row.table_name,
                      column: row.column_name,
                    } as NumericalDestination
                  }
                />
              </li>
            ))}
        </ul>
      )}
    </section>
  )
}
