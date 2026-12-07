import { useEffect, useId, useRef, useState, type ComponentProps } from 'react'
import { Button } from '../../../components/ui/Button'
import { Dialog } from '../../../components/ui/Dialog'
import { SelectField, TextField } from '../../../components/ui/FormFields'
import {
  readCmsDraft,
  readNumericalOverview,
  readNumericalField,
  saveCmsClothingPrice,
  setNumericalConnection,
  type CmsContent,
  type CmsDraft,
  type NumericalCalculation,
  type NumericalDestination,
  type NumericalField,
  type NumericalOverviewObject,
  type NumericalSourceEvidence,
  type NumericalWageContext,
} from '../../../services/cms'

export interface NumericalControls {
  workspace: CmsDraft
  disabled?: boolean
  readOnly?: boolean
  summary?: NumericalOverviewObject[]
  perform: (action: () => Promise<void>) => Promise<void>
  onSaved: (content: CmsContent, message: string) => Promise<void>
}

const fields = {
  balance_change: 'Balance change',
  upfront_cost: 'Upfront cost',
  median_hourly_wage: 'Hourly wage',
  amount: 'Bill principal',
  late_fee_amount: 'Late fee',
  clothing_cost: 'Clothing cost',
}
const categories = {
  choices: 'Choices',
  popup_events: 'Popup Events',
  persona_expenses: 'Scheduled expenses',
  jobs: 'Jobs',
  scenario_edition_prices: 'Edition prices',
}
const currency = new Intl.NumberFormat('en-US', {
  style: 'currency',
  currency: 'USD',
})
const date = (value: string) =>
  new Date(value).toLocaleString(undefined, {
    dateStyle: 'medium',
    timeStyle: 'medium',
  })

function connectionState(
  status: NumericalField['status'],
  overridden: boolean,
  needsReview: boolean,
  available: boolean,
) {
  if (overridden || status === 'paused')
    return { label: 'Paused', color: 'yellow' }
  if (status === 'missing') return { label: 'Unconnected', color: 'red' }
  if (status === 'ambiguous' || needsReview)
    return { label: 'Needs review', color: 'red' }
  if (status === 'confirmed') return { label: 'Connected', color: 'green' }
  if (!available) return { label: 'Unconnected', color: 'red' }
  return { label: 'Staff managed', color: 'neutral' }
}

function StatusIndicator({
  state,
  label,
  dotOnly,
}: {
  state: ReturnType<typeof connectionState>
  label?: string
  dotOnly?: boolean
}) {
  const description = label ? `${label}: ${state.label}` : state.label
  return (
    <span className="cms-numerical-status" title={description}>
      <span
        className={`cms-numerical-dot cms-numerical-dot--${state.color}`}
        aria-hidden="true"
      />
      {dotOnly ? (
        <span className="cms-numerical-sr">{description}</span>
      ) : (
        state.label
      )}
    </span>
  )
}

export function NumericalAmountField({
  controls,
  row,
  destination,
  ...input
}: ComponentProps<typeof TextField> & {
  controls?: NumericalControls
  row: string | null
  destination: NumericalDestination
}) {
  const panelId = useId()
  const [opened, setOpened] = useState(false)
  const [visible, setVisible] = useState(false)
  const triggerRef = useRef<HTMLButtonElement>(null)
  const panelRef = useRef<HTMLDivElement>(null)

  useEffect(() => {
    if (!visible) return
    const field = triggerRef.current?.closest('[data-numerical-field]')
    const panel = panelRef.current
    if (!field || !panel) return
    const editor = field.closest('.cms-editor-fields, .cms-job-editor, form')
    const align = () => {
      const fieldBox = field.getBoundingClientRect()
      const editorBox = editor?.getBoundingClientRect() ?? fieldBox
      panel.style.left = `${editorBox.left}px`
      panel.style.width = `${editorBox.width}px`
      const spaceBelow = window.innerHeight - fieldBox.bottom - 8
      const spaceAbove = fieldBox.top - 8
      const fieldInView =
        fieldBox.bottom > 0 && fieldBox.top < window.innerHeight
      const openAbove =
        fieldInView && spaceBelow < 240 && spaceAbove > spaceBelow
      panel.style.top = openAbove ? 'auto' : `${fieldBox.bottom}px`
      panel.style.bottom = openAbove
        ? `${window.innerHeight - fieldBox.top}px`
        : 'auto'
      panel.style.maxHeight = fieldInView
        ? `min(50vh, 32rem, ${Math.max(0, openAbove ? spaceAbove : spaceBelow)}px)`
        : ''
    }
    align()
    window.addEventListener('scroll', align, true)
    window.addEventListener('resize', align)
    return () => {
      window.removeEventListener('scroll', align, true)
      window.removeEventListener('resize', align)
    }
  }, [visible])

  const field = controls?.summary
    ?.find((entry) => entry.kind === destination.table && entry.id === row)
    ?.fields.find((entry) => entry.column === destination.column)
  const active =
    field?.status === 'confirmed' && !field.overridden && !field.needs_review
  const paused = field?.status === 'paused' || field?.overridden
  const inspectState = !row
    ? 'unsaved'
    : !controls?.summary
      ? 'status unavailable'
      : active
        ? 'connected'
        : paused
          ? 'paused'
          : field?.status === 'ambiguous' ||
              (field?.status === 'confirmed' && field.needs_review)
            ? 'needs review'
            : 'unconnected'
  const label = fields[destination.column]
  return (
    <div data-numerical-field>
      <TextField
        {...input}
        readOnly={
          input.readOnly || active || (!!controls && !!row && !controls.summary)
        }
        labelAction={
          <>
            {input.labelAction}
            {controls && (
              <button
                type="button"
                className="cms-connection-wrench"
                data-state={
                  active
                    ? 'active'
                    : paused
                      ? 'paused'
                      : controls.summary
                        ? 'unconnected'
                        : undefined
                }
                aria-label={`${label} connection, ${inspectState}`}
                popoverTarget={panelId}
                ref={triggerRef}
                aria-expanded={visible}
                onClick={() => setOpened(true)}
              >
                <svg
                  viewBox="0 0 24 24"
                  width="36"
                  height="36"
                  aria-hidden="true"
                >
                  <path d="M14.7 6.3a5 5 0 0 0-6.2 6.2l-5 5a2.1 2.1 0 0 0 3 3l5-5a5 5 0 0 0 6.2-6.2l-3 3-3-3z" />
                </svg>
              </button>
            )}
          </>
        }
      />
      {controls && (
        <div
          id={panelId}
          ref={panelRef}
          onToggle={(event) =>
            setVisible(event.currentTarget.matches(':popover-open'))
          }
          popover="auto"
          className="cms-connection-popover"
          aria-label={`${label} connection settings`}
        >
          {opened &&
            (row ? (
              <NumericalFieldDetails
                key={`${controls.workspace.version_id}:${controls.workspace.revision}:${row}`}
                controls={controls}
                row={row}
                draftAmount={input.value}
                {...destination}
              />
            ) : (
              <p>Save this item before connecting a calculation.</p>
            ))}
        </div>
      )}
    </div>
  )
}

export function NumericalFieldPanel({
  controls,
  row,
  destination,
  overview,
  initiallyOpen = false,
}: {
  controls: NumericalControls
  row: string | null
  destination: NumericalDestination
  overview?: NumericalOverviewObject['fields'][number]
  initiallyOpen?: boolean
}) {
  const [expanded, setExpanded] = useState(initiallyOpen)
  const [openedKey, setOpenedKey] = useState<string>()
  const { version_id: version, revision } = controls.workspace
  const { column } = destination
  const key = `${version}:${revision}:${row}:${column}`
  return (
    <details
      className="cms-numerical"
      open={expanded}
      onToggle={(event) => {
        if (event.currentTarget.open || expanded) setOpenedKey(key)
        setExpanded(event.currentTarget.open)
      }}
    >
      <summary>
        <span className="cms-numerical-row">
          <span>
            {fields[column]}
            {overview ? '' : ' automatic updates'}
          </span>
          {overview && (
            <StatusIndicator
              state={connectionState(
                overview.status,
                overview.overridden,
                overview.needs_review,
                overview.available,
              )}
            />
          )}
        </span>
      </summary>
      {(expanded || openedKey === key) &&
        (row ? (
          <NumericalFieldDetails
            key={key}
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

const isCpi = (calculation?: NumericalCalculation | null) =>
  calculation?.provider === 'BLS Consumer Price Index'

function CalculationDescription({
  calculation,
  table,
}: {
  calculation: NumericalCalculation
  table: NumericalDestination['table']
}) {
  return (
    <p className="admin-muted">
      {calculation.provider}
      {table !== 'jobs' && calculation.context && ` · ${calculation.context}`}
      {!isCpi(calculation) && ' · Direct provider update'}
      {calculation.key === 'general-cpi' ||
      calculation.key.startsWith('general-cpi-')
        ? '. Adjusts the price using the change in the selected BLS index since this connection’s starting price was set.'
        : calculation.baseline != null
          ? `. CPI baseline: ${currency.format(calculation.baseline)} in ${calculation.baseline_period}. The adjustment uses the fixed baseline price × latest index ÷ baseline index. If this series is unavailable, the saved value is kept.`
          : table === 'jobs'
            ? '. Looks up typical pay for the occupation in the selected labor market using the job’s SOC, Area code, Geography level, and Minimum acceptable wage reporting year.'
            : calculation.provider === 'RentCast'
              ? '. Uses local rental listings for the selected bedroom count and household share.'
              : '. Uses Georgia residential electricity revenue and customer counts.'}
      {table === 'jobs' && (
        <>
          {' '}
          <a href="https://www.bls.gov/oes/">BLS occupational wage data</a>
        </>
      )}
    </p>
  )
}

function NumericalFieldDetails({
  controls,
  row,
  table,
  column,
  draftAmount,
}: {
  controls: NumericalControls
  row: string
  draftAmount?: ComponentProps<typeof TextField>['value']
} & NumericalDestination) {
  const [field, setField] = useState<NumericalField>()
  const [selection, setSelection] = useState<string>()
  const [priceDraft, setPriceDraft] = useState<string>()
  const [priceRequest, setPriceRequest] = useState<string>()
  const [priceError, setPriceError] = useState('')
  const [dialog, setDialog] = useState<
    'pause' | 'unpause' | 'confirm' | 'remove' | null
  >(null)
  const [error, setError] = useState(false)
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
        if (active) setError(true)
      })
    return () => {
      active = false
    }
  }, [version, row, table, column, attempt])

  if (error)
    return (
      <p role="alert">
        Automatic update information is unavailable.{' '}
        <Button
          variant="text"
          inspection
          onClick={() => {
            setError(false)
            setAttempt(attempt + 1)
          }}
        >
          Retry
        </Button>
      </p>
    )
  if (!field) return <p role="status">Loading automatic updates…</p>

  const isWage = table === 'jobs'
  const reviewingWage =
    isWage && (field.status === 'ambiguous' || !!field.issue)
  const selected = field.calculations.find(
    (option) =>
      option.key ===
      (selection ?? (reviewingWage ? 'wage' : field.connected?.key)),
  )
  const existingOption = field.calculations.find(
    (option) => option.key === field.connected?.key,
  )
  const state = connectionState(
    field.status,
    field.overridden,
    !!field.issue,
    field.calculations.length > 0,
  )
  const cpiOptions = field.calculations.filter(isCpi)
  const otherOptions = field.calculations.filter((option) => !isCpi(option))
  const editingPrice =
    priceDraft !== undefined && priceDraft !== String(field.value)
  const amountText =
    draftAmount === undefined ? undefined : String(draftAmount).trim()
  const editingAmount =
    amountText !== undefined &&
    (amountText === ''
      ? field.value !== null
      : field.value !== Number(amountText))
  const mustSaveAmount = editingPrice || editingAmount
  const connectionDisabled = controls.disabled || mustSaveAmount
  const actionLabel =
    field.issue || field.status === 'ambiguous'
      ? 'Reconfirm'
      : field.status
        ? 'Change calculation'
        : 'Connect calculation'
  const editable = !controls.readOnly && field.exists
  const mayConfirm =
    selected &&
    (!field.status ||
      field.overridden ||
      field.issue ||
      field.status === 'ambiguous' ||
      selected.key !== field.connected?.key)
  const newCalculation =
    selection !== undefined &&
    selected !== undefined &&
    selected.key !== field.connected?.key
  const cachedResult = selected && field.cached_results?.[selected.key]
  const displayedResult =
    cachedResult ?? (!newCalculation ? field.observation : null)
  return (
    <div className="cms-numerical__fields">
      {editable && table === 'scenario_edition_prices' && (
        <div className="cms-numerical-value">
          <TextField
            label="Current clothing price (USD)"
            inputMode="decimal"
            value={priceDraft ?? String(field.value ?? '')}
            disabled={controls.disabled}
            error={priceError || undefined}
            onChange={(event) => {
              setPriceDraft(event.target.value)
              setPriceRequest(undefined)
              setPriceError('')
            }}
          />
          <Button
            variant="secondary"
            disabled={controls.disabled || !editingPrice}
            onClick={() => {
              const amount = priceDraft?.trim() ?? ''
              if (
                !/^[0-9]{1,6}(\.[0-9]{1,2})?$/.test(amount) ||
                Number(amount) <= 0
              ) {
                setPriceError(
                  'Enter a positive price with up to two decimal places.',
                )
                return
              }
              const request = priceRequest ?? crypto.randomUUID()
              setPriceRequest(request)
              void controls.perform(async () => {
                await saveCmsClothingPrice(controls.workspace, request, amount)
                await controls.onSaved(
                  await readCmsDraft(version),
                  'Clothing price saved in this draft.',
                )
              })
            }}
          >
            Save clothing price
          </Button>
          {editingPrice && (
            <Button
              variant="text"
              disabled={controls.disabled}
              onClick={() => {
                setPriceDraft(undefined)
                setPriceRequest(undefined)
                setPriceError('')
              }}
            >
              Discard price edit
            </Button>
          )}
        </div>
      )}
      <div className="cms-numerical-heading">
        <strong>
          <StatusIndicator state={state} />
        </strong>
        {editable && field.status === 'confirmed' && !field.overridden && (
          <Button
            variant="secondary"
            disabled={connectionDisabled}
            onClick={() => setDialog('pause')}
          >
            Pause
          </Button>
        )}
        {editable &&
          (field.status === 'paused' || field.overridden) &&
          !field.issue &&
          existingOption && (
            <Button
              variant="secondary"
              disabled={connectionDisabled}
              onClick={() => setDialog('unpause')}
            >
              Unpause
            </Button>
          )}
      </div>
      {editable && mustSaveAmount && (
        <p role="status" className="cms-connection-warning">
          Save the amount before changing or unpausing this connection.
        </p>
      )}
      {editable && field.calculations.length > 0 && (
        <>
          <SelectField
            label="Calculation"
            disabled={connectionDisabled}
            value={selected?.key ?? ''}
            onChange={(event) => setSelection(event.target.value)}
          >
            <option value="">Choose a calculation</option>
            {cpiOptions.length > 0 && (
              <optgroup label="CPI price adjustments">
                {cpiOptions.map((option) => (
                  <option key={option.key} value={option.key}>
                    {option.label}
                  </option>
                ))}
              </optgroup>
            )}
            {otherOptions.length > 0 && (
              <optgroup label="Direct provider updates">
                {otherOptions.map((option) => (
                  <option key={option.key} value={option.key}>
                    {option.label}
                  </option>
                ))}
              </optgroup>
            )}
          </SelectField>
          {selected && (
            <CalculationDescription calculation={selected} table={table} />
          )}
        </>
      )}
      {(!editable || field.calculations.length === 0) && field.connected && (
        <div>
          <strong>{field.connected.label}</strong>
          <CalculationDescription calculation={field.connected} table={table} />
        </div>
      )}
      <p>
        <strong>Saved value</strong> ·{' '}
        {field.value === null ? '—' : currency.format(field.value)}
      </p>
      {selected && (
        <p>
          <strong>Calculated value</strong> ·{' '}
          {displayedResult
            ? currency.format(displayedResult.cents / 100)
            : 'No recorded calculation'}
          {cachedResult && ` · ${cachedResult.period}`}
        </p>
      )}
      {!newCalculation &&
        field.status === 'confirmed' &&
        !field.overridden &&
        !field.issue &&
        displayedResult &&
        (cachedResult ||
          (field.latest?.available && !field.observation?.simulated)) &&
        displayedResult.cents / 100 !== field.value && (
          <p className="cms-connection-warning">
            This will replace the current value
          </p>
        )}
      {editable &&
        (mayConfirm ||
          (field.status === 'paused' && mustSaveAmount && selected)) && (
          <Button
            variant="secondary"
            disabled={connectionDisabled}
            onClick={() => setDialog('confirm')}
          >
            {actionLabel}
          </Button>
        )}
      {!controls.readOnly && field.status && (
        <Button
          variant="secondary"
          disabled={connectionDisabled}
          onClick={() => setDialog('remove')}
        >
          Remove connection
        </Button>
      )}
      {isWage && !newCalculation && (
        <>
          <hr />
          <WageObservation field={field} reviewing={reviewingWage} />
        </>
      )}
      <Dialog
        open={dialog !== null}
        title={
          dialog === 'pause'
            ? 'Pause this connection?'
            : dialog === 'unpause'
              ? 'Unpause this connection?'
              : dialog === 'remove'
                ? 'Remove this connection?'
                : `${actionLabel}?`
        }
        description={
          dialog === 'pause'
            ? 'This holds the connection in this draft and keeps its saved value.'
            : dialog === 'remove'
              ? 'The saved amount stays the same. Publishing this draft stops automatic updates for this field.'
              : reviewingWage
                ? `This confirms the saved occupation and metropolitan area in this draft. The hourly wage stays as saved. After publication, a future refresh can look up a wage for this setup. ${field.overridden ? 'This also clears the manual override.' : ''}`.trim()
                : `This changes the connection in this draft and keeps its saved value. ${field.overridden ? 'This also clears the manual override. ' : ''}It can receive new calculations after publication.`
        }
        onDismiss={() => setDialog(null)}
        dismissLabel="Cancel"
      >
        <Button
          disabled={connectionDisabled}
          onClick={() => {
            const action = dialog
            if (!action) return
            setDialog(null)
            void controls.perform(async () => {
              await setNumericalConnection(
                controls.workspace,
                row,
                { table, column } as NumericalDestination,
                action === 'unpause' ? 'confirm' : action,
                action === 'unpause'
                  ? existingOption?.key
                  : action === 'confirm'
                    ? selected?.key
                    : undefined,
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
                  : action === 'unpause'
                    ? 'Connection unpaused. The saved amount is unchanged.'
                    : action === 'remove'
                      ? 'Connection removed from this draft. The saved amount is unchanged.'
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

function WageObservation({
  field,
  reviewing,
}: {
  field: NumericalField
  reviewing: boolean
}) {
  const { observation, source_evidence: evidence, latest } = field
  const unchanged =
    observation &&
    !observation.simulated &&
    !reviewing &&
    latest?.available &&
    latest.outcome === 'unchanged' &&
    latest.recorded_at === observation.recorded_at
  return (
    <div className="cms-numerical-value">
      {!evidence && (
        <p>
          <strong>Source observation</strong>
        </p>
      )}
      {reviewing && observation && (
        <p>This observation belongs to the previous connection.</p>
      )}
      {observation ? (
        <>
          {evidence ? (
            <WageSourceEvidence
              evidence={evidence}
              context={field.wage_context}
            />
          ) : (
            <div>
              {observation.period && (
                <p>Recorded reporting period · {observation.period}</p>
              )}
              <p>
                Source observation details are unavailable in the stored
                records.
              </p>
            </div>
          )}
          <p>
            <strong>
              {observation.simulated && !evidence?.archive_url
                ? 'Simulated calculated wage'
                : 'Calculated hourly wage'}
            </strong>
            {' · '}
            {currency.format(observation.cents / 100)} / hour
            {field.value !== observation.cents / 100 &&
              ' · Differs from saved wage'}
          </p>
          {unchanged && (
            <p>
              The recorded refresh accepted this observation without publishing
              a change.
            </p>
          )}
        </>
      ) : (
        <p>
          No accepted BLS observation is recorded
          {reviewing ? ' for the previous connection.' : '.'}
          {field.status === 'confirmed' &&
            ' The connection is configured. A refresh must find and validate a matching wage before it can update the saved amount.'}
        </p>
      )}
    </div>
  )
}

function WageSourceEvidence({
  evidence,
  context,
}: {
  evidence: NumericalSourceEvidence
  context: NumericalWageContext | null | undefined
}) {
  const { archive_url: archive, citation, input, series } = evidence
  const simulated = evidence.simulated && !archive
  const location = [context, context?.previous].find(
    (item) => evidence.area && item?.area === evidence.area,
  )
  const period = evidence.archive_release ?? evidence.period
  return (
    <section className="cms-numerical-evidence" aria-label="Source observation">
      <p>
        <strong>Source observation</strong>
      </p>
      <p>
        {simulated ? 'Simulated test evidence' : evidence.provider}
        {period && ` · ${simulated ? 'Test period ' : ''}${period}`}
      </p>
      {(evidence.soc || evidence.area) && (
        <p>
          {evidence.soc && `Occupation code (SOC) ${evidence.soc}`}
          {evidence.soc && evidence.area && ' · '}
          {evidence.area &&
            (location?.area_name
              ? `${location.area_name} (area code ${evidence.area})`
              : `Metropolitan area code ${evidence.area}`)}
        </p>
      )}
      {input == null ? (
        <p>The original wage input is unavailable in the stored records.</p>
      ) : evidence.unit === 'annual' ? (
        <p>
          Reported annual median · {currency.format(input)} / year. Divide by
          2,080 to get the hourly wage.
        </p>
      ) : (
        <p>
          {archive ? 'Published' : 'Reported'} hourly median ·{' '}
          {currency.format(input)} / hour. This is used directly for the hourly
          calculation.
        </p>
      )}
      {archive && (
        <p>
          The source figure is from the published BLS release. The application
          to this local draft and its wage-change history are simulated.
        </p>
      )}
      {(archive || citation) && (
        <p>
          <a
            href={archive ?? citation ?? undefined}
            target="_blank"
            rel="noreferrer"
          >
            {archive
              ? 'View published BLS wage table'
              : input == null
                ? 'Recorded BLS series reference (input unconfirmed)'
                : 'View BLS source series'}
          </a>
        </p>
      )}
      {(series || evidence.accepted_at) && (
        <details>
          <summary>Source details</summary>
          {series && <p>Series ID · {series}</p>}
          {evidence.accepted_at && (
            <p>
              {evidence.simulated
                ? 'Recorded for testing'
                : 'Accepted by the updater'}{' '}
              · {date(evidence.accepted_at)}
            </p>
          )}
        </details>
      )}
    </section>
  )
}

export function NumericalUpdates({
  controls,
}: {
  controls: NumericalControls
}) {
  const [rows, setRows] = useState<NumericalOverviewObject[]>()
  const [error, setError] = useState(false)
  const [attempt, setAttempt] = useState(0)
  const version = controls.workspace.version_id
  useEffect(() => {
    let active = true
    void readNumericalOverview(version)
      .then((result) => {
        if (active) {
          setRows(result)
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
    <section className="admin-card cms-numerical-overview">
      <h3>Automatic updates</h3>
      <div className="cms-numerical-legend" aria-label="Connection status key">
        <StatusIndicator
          state={connectionState('confirmed', false, false, true)}
        />
        <StatusIndicator state={{ label: 'Paused', color: 'yellow' }} />
        <StatusIndicator state={{ label: 'Unconnected', color: 'red' }} />
        <StatusIndicator state={connectionState(null, false, false, true)} />
      </div>
      {error ? (
        <p role="alert">
          Unable to load numerical connections.{' '}
          <Button variant="text" onClick={() => setAttempt(attempt + 1)}>
            Retry
          </Button>
        </p>
      ) : !rows ? (
        <p role="status">Loading numerical connections…</p>
      ) : (
        (
          Object.entries(categories) as [
            NumericalDestination['table'],
            string,
          ][]
        ).map(([kind, label]) => {
          const objects = rows
            .filter((row) => row.kind === kind)
            .map((row) => ({
              ...row,
              fields: row.fields.filter(
                (field) => field.available || field.status !== null,
              ),
            }))
            .filter((row) => row.fields.length > 0)
          if (objects.length === 0) return null
          return (
            <details className="cms-numerical-category" key={kind}>
              <summary>
                <strong>{label}</strong>{' '}
                <span className="admin-muted">({objects.length})</span>
              </summary>
              {objects.map((object) => (
                <details className="cms-numerical-object" key={object.id}>
                  <summary>
                    <span className="cms-numerical-row">
                      <span>
                        {[object.parent, object.title, object.persona]
                          .filter(Boolean)
                          .join(' : ')}
                      </span>
                      <span className="cms-numerical-indicators">
                        {object.fields.map((field) => (
                          <StatusIndicator
                            key={field.column}
                            dotOnly
                            label={fields[field.column]}
                            state={connectionState(
                              field.status,
                              field.overridden,
                              field.needs_review,
                              field.available,
                            )}
                          />
                        ))}
                      </span>
                    </span>
                  </summary>
                  {object.fields.map((field) => (
                    <NumericalFieldPanel
                      key={field.column}
                      controls={controls}
                      row={object.id}
                      overview={field}
                      destination={
                        {
                          table: kind,
                          column: field.column,
                        } as NumericalDestination
                      }
                    />
                  ))}
                </details>
              ))}
            </details>
          )
        })
      )}
    </section>
  )
}
