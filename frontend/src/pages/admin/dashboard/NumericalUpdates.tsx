import { useEffect, useState } from 'react'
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
  if (status === 'missing')
    return { label: 'Destination missing', color: 'red' }
  if (status === 'ambiguous' || needsReview)
    return { label: 'Needs review', color: 'red' }
  if (overridden) return { label: 'Manually overridden', color: 'yellow' }
  if (status === 'paused') return { label: 'Paused', color: 'yellow' }
  if (status === 'confirmed') return { label: 'Connected', color: 'green' }
  if (!available) return { label: 'Unavailable', color: 'red' }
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
      {calculation.baseline != null
        ? `. CPI baseline: ${currency.format(calculation.baseline)} in ${calculation.baseline_period}. The adjustment uses the fixed baseline price × latest index ÷ baseline index. If this series is unavailable, the saved value is kept.`
        : table === 'jobs'
          ? '. Looks up typical pay for the occupation in the selected labor market. Availability is checked during a refresh.'
          : calculation.provider === 'RentCast'
            ? '. Uses local rental listings for the selected bedroom count and household share.'
            : '. Uses Georgia residential electricity revenue and customer counts.'}
    </p>
  )
}

function NumericalFieldDetails({
  controls,
  row,
  table,
  column,
}: {
  controls: NumericalControls
  row: string
} & NumericalDestination) {
  const [field, setField] = useState<NumericalField>()
  const [selection, setSelection] = useState<string>()
  const [priceDraft, setPriceDraft] = useState<string>()
  const [priceRequest, setPriceRequest] = useState<string>()
  const [priceError, setPriceError] = useState('')
  const [dialog, setDialog] = useState<'pause' | 'unpause' | 'confirm' | null>(
    null,
  )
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
  const cpiConnected = isCpi(field.connected)
  const editingPrice =
    priceDraft !== undefined && priceDraft !== String(field.value)
  const connectionDisabled = controls.disabled || editingPrice
  const actionLabel =
    field.issue || field.status === 'ambiguous'
      ? 'Reconfirm'
      : field.overridden
        ? 'Resume automatic updates'
        : field.status
          ? 'Change calculation'
          : isCpi(selected)
            ? 'Enable CPI adjustment'
            : 'Connect calculation'
  const editable = !controls.readOnly && field.exists
  const mayConfirm =
    selected &&
    (!field.status ||
      field.overridden ||
      field.issue ||
      field.status === 'ambiguous' ||
      selected.key !== field.connected?.key)
  const history = field.history[0]
  const newCalculation =
    selection !== undefined &&
    selected !== undefined &&
    selected.key !== field.connected?.key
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
            {cpiConnected ? 'Disable CPI adjustment' : 'Pause'}
          </Button>
        )}
        {editable &&
          field.status === 'paused' &&
          !field.issue &&
          existingOption && (
            <Button
              variant="secondary"
              disabled={connectionDisabled}
              onClick={() => setDialog('unpause')}
            >
              {cpiConnected ? 'Enable CPI adjustment' : 'Unpause'}
            </Button>
          )}
      </div>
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
          {mayConfirm && (
            <Button
              variant="secondary"
              disabled={connectionDisabled}
              onClick={() => setDialog('confirm')}
            >
              {actionLabel}
            </Button>
          )}
        </>
      )}
      {(!editable || field.calculations.length === 0) && field.connected && (
        <div>
          <strong>{field.connected.label}</strong>
          <CalculationDescription calculation={field.connected} table={table} />
        </div>
      )}
      {cpiConnected && field.connected && (
        <p>
          Configured CPI calculation · {field.connected.label}
          {field.status === 'paused' && ' · Disabled'}
        </p>
      )}
      {editable && cpiOptions.length > 0 && (
        <p className="admin-muted">
          Save the current price separately. CPI uses the calculation’s fixed
          baseline. Publish the draft to put connection changes into effect.
        </p>
      )}
      {field.unavailable_reason && <p>{field.unavailable_reason}</p>}
      {isWage && (
        <section
          className="cms-numerical-value"
          aria-label="Configuration used"
        >
          <p>
            <strong>Configuration used</strong>
          </p>
          <p>
            BLS matches the job’s occupation code (SOC) and metropolitan area
            code to a wage series. The area name is for display.
          </p>
          <p>
            The job must use Metropolitan area geography. The minimum reporting
            year sets the earliest year the updater can accept.
          </p>
        </section>
      )}
      {reviewingWage ? (
        <WageReview context={field.wage_context} canReconfirm={!!selected} />
      ) : (
        field.issue && <p>{field.issue}</p>
      )}
      {!newCalculation && isWage && (
        <WageObservation field={field} reviewing={reviewingWage} />
      )}
      <div className="cms-numerical-value">
        {isWage && (
          <p>
            <strong>Saved result</strong>
          </p>
        )}
        <p>
          <strong>
            {field.overridden
              ? table === 'jobs'
                ? 'Retained manual wage'
                : 'Retained manual value'
              : table === 'jobs'
                ? 'Saved hourly wage'
                : 'Saved value'}
          </strong>
          {' · '}
          {field.value === null
            ? 'Unavailable'
            : `${currency.format(field.value)}${table === 'jobs' ? ' / hour' : ''}`}
        </p>
        {!isWage && (
          <p className="admin-muted">
            {controls.readOnly
              ? 'Stored for this edition.'
              : 'Stored on this draft. Publication uses this amount.'}
          </p>
        )}
        {field.overridden && (
          <p>
            Automatic updates are held for this field.
            {editable &&
              ` Choose ${field.status === 'paused' && !field.issue ? 'Unpause' : actionLabel} to clear the hold.`}
          </p>
        )}
        {field.status === 'paused' && (
          <p>
            This field is paused in this draft. Unpausing keeps the saved
            amount.
          </p>
        )}
        {!newCalculation && !isWage && (
          <>
            {field.observation ? (
              <p>
                <strong>
                  {field.observation.simulated
                    ? 'Simulated calculation'
                    : 'Latest recorded calculation'}
                </strong>
                {' · '}
                {currency.format(field.observation.cents / 100)}
                {field.observation.period && ` · ${field.observation.period}`}
                {field.value !== field.observation.cents / 100 &&
                  ' · Differs from saved value'}
              </p>
            ) : (
              field.status && (
                <p>No recorded calculation for this connection.</p>
              )
            )}
            {field.observation &&
              (field.source_evidence ? (
                <SourceEvidence evidence={field.source_evidence} />
              ) : (
                <p>Source input unavailable in the stored records.</p>
              ))}
          </>
        )}
        {newCalculation && (
          <p>
            The selected calculation will be available for future refreshes
            after it is saved and published.
          </p>
        )}
        {field.status === 'confirmed' &&
          !field.overridden &&
          field.latest &&
          !field.latest.available &&
          !newCalculation && (
            <p>
              The most recent check had no valid result. The saved amount was
              kept.
            </p>
          )}
        {field.latest?.warning && !newCalculation && (
          <p className="admin-muted">{field.latest.warning}</p>
        )}
      </div>
      {connectionDisabled && editable && (
        <p>Save or discard pending edits before changing automatic updates.</p>
      )}
      {history && (
        <details>
          <summary>
            {history.simulated
              ? 'Simulated applied value'
              : isWage
                ? 'Applied wage history · Last applied'
                : 'Last applied'}{' '}
            {currency.format(history.after_cents / 100)}
          </summary>
          <ul>
            {field.history.map((change) => (
              <li key={change.version_id}>
                {date(change.recorded_at)} ·{' '}
                {currency.format(change.before_cents / 100)} →{' '}
                {currency.format(change.after_cents / 100)}
                {change.period && ` · Observation ${change.period}`}
                {change.simulated && ' · Local test fixture'}
              </li>
            ))}
          </ul>
          {field.last_applied_evidence &&
            (newCalculation ||
              !field.source_evidence ||
              field.source_evidence.accepted_at !==
                field.last_applied_evidence.accepted_at) &&
            (isWage ? (
              <WageSourceEvidence
                evidence={field.last_applied_evidence}
                context={field.wage_context}
              />
            ) : (
              <SourceEvidence evidence={field.last_applied_evidence} />
            ))}
        </details>
      )}
      {field.events.length > 0 && (
        <details>
          <summary>Connection audit · this field in this edition</summary>
          <p className="admin-muted">
            The account identifies the saved change. A test script can also use
            an authorized account.
          </p>
          <ul>
            {field.events.map((event, index) => (
              <li key={event.event_id ?? index}>
                <time dateTime={event.recorded_at}>
                  {date(event.recorded_at)}
                </time>{' '}
                · {event.action ?? 'Connection details updated'}
                {event.actor && ` · Account: ${event.actor}`}
              </li>
            ))}
          </ul>
        </details>
      )}
      <Dialog
        open={dialog !== null}
        title={
          dialog === 'pause'
            ? 'Pause this connection?'
            : dialog === 'unpause'
              ? 'Unpause this connection?'
              : `${actionLabel}?`
        }
        description={
          dialog === 'pause'
            ? 'This holds the connection in this draft and keeps its saved value.'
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
                action === 'pause' ? 'pause' : 'confirm',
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

function WageReview({
  context,
  canReconfirm,
}: {
  context: NumericalWageContext | null | undefined
  canReconfirm: boolean
}) {
  const previous = context?.previous
  const area = (value: NonNullable<NumericalWageContext['previous']>) =>
    [
      value.area_name,
      value.area && `area code ${value.area}`,
      value.geography === 'STATE' ? 'state' : null,
    ]
      .filter(Boolean)
      .join(', ') || 'unavailable'
  const areaChanged =
    context &&
    previous &&
    (previous.area !== context.area || previous.geography !== context.geography)

  return (
    <div
      className="admin-notice"
      aria-label="Why the wage connection needs review"
    >
      {previous && context ? (
        <>
          <p>
            This connection was confirmed for occupation{' '}
            {previous.soc ?? 'unavailable'}
            {' in '}
            {area(previous)}.
          </p>
          {previous.soc !== context.soc && (
            <p>The saved occupation code is now {context.soc ?? 'missing'}.</p>
          )}
          {areaChanged && <p>The saved area is now {area(context)}.</p>}
          {previous.soc === context.soc && !areaChanged && (
            <p>The saved record gives no further reason for the hold.</p>
          )}
        </>
      ) : (
        <p>
          The earlier occupation and area could not be recovered from this
          connection.
        </p>
      )}
      <p>
        Different occupations and areas can have different BLS wages. Automatic
        updates are held and the saved wage is kept.
      </p>
      <p>
        {canReconfirm
          ? 'Check that the saved occupation code describes this job and the metropolitan area is the one you intend. Reconfirm to use that setup after publication.'
          : 'Check the saved occupation and area in Jobs. Save a wage and valid metropolitan area details before reconfirming.'}
      </p>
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

function SourceEvidence({ evidence }: { evidence: NumericalSourceEvidence }) {
  const heading = evidence.simulated
    ? 'Simulated source evidence'
    : 'Source observation'
  const inputLabel =
    evidence.unit === 'index'
      ? 'Consumer price index'
      : evidence.unit === 'market_rent'
        ? 'Weighted market rent'
        : 'Average monthly residential bill'
  return (
    <section className="cms-numerical-evidence" aria-label={heading}>
      <p>
        <strong>{heading}</strong>
      </p>
      <p>
        {evidence.simulated ? 'Local test fixture' : evidence.provider}
        {evidence.period && ` · ${evidence.period}`}
      </p>
      {evidence.input == null ? (
        <p>
          {evidence.simulated
            ? 'No original provider input is attached to this fixture.'
            : 'The original provider input is unavailable in the stored records.'}
        </p>
      ) : (
        <p>
          {inputLabel} ·{' '}
          {evidence.unit === 'index'
            ? evidence.input
            : currency.format(evidence.input)}
        </p>
      )}
      {evidence.baseline_index != null && (
        <p>
          Baseline index · {evidence.baseline_index}
          {evidence.baseline_period && ` · ${evidence.baseline_period}`}
        </p>
      )}
      {evidence.listings != null && (
        <p>
          {evidence.listings} listings
          {evidence.zip_count != null &&
            ` across ${evidence.zip_count} ZIP codes`}
        </p>
      )}
      {evidence.citation && (
        <p>
          <a href={evidence.citation} target="_blank" rel="noreferrer">
            {evidence.series
              ? `Source series ${evidence.series}`
              : 'Recorded BLS series reference (input unconfirmed)'}
          </a>
        </p>
      )}
      {!evidence.citation && evidence.series && (
        <p>Series · {evidence.series}</p>
      )}
      {evidence.accepted_at && (
        <p className="admin-muted">
          {evidence.simulated ? 'Recorded for testing' : 'Accepted'} ·{' '}
          {date(evidence.accepted_at)}
        </p>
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
        <StatusIndicator
          state={{ label: 'Paused or overridden', color: 'yellow' }}
        />
        <StatusIndicator
          state={{ label: 'Needs review or unavailable', color: 'red' }}
        />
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
