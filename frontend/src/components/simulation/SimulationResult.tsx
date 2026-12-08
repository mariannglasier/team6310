import { useEffect, useState, type ReactNode } from 'react'
import { Button, ExternalButtonLink } from '../ui/Button'
import { AssistedReplayButton } from './AssistedReplayButton'
import pantryPhoto from '../../assets/cac-results-pantry.jpg'
import { externalLinks } from '../../app/externalLinks'
import { paths } from '../../app/paths'
import { formatUsd } from '../../lib/money'
import {
  loadResultComparisons,
  loadResultHistory,
  type ResultComparison,
} from '../../services/resultComparisons'
import { usdCents, type UsdCents } from '../../types/domain'
import './simulationResult.css'

export function SimulationResult({
  reason,
  balance,
  unpaidBills,
  runId,
  onReplay,
}: {
  reason: string | null
  balance: UsdCents
  unpaidBills?: UsdCents
  runId?: string
  onReplay: (support: boolean) => void
}) {
  return (
    <div className="simulation-result">
      {reason && <p className="simulation-result__reason">{reason}</p>}
      <SimulationResultHelp
        description={
          <p>
            The Community Assistance Center helps neighbors facing financial
            hardship with essentials to help them have the funds to meet their
            needs and remain housed. Try a new run with CAC assistance to see
            how new options can change the choices available to your household.
          </p>
        }
      >
        <AssistedReplayButton onContinue={() => onReplay(true)}>
          Play with CAC assistance
        </AssistedReplayButton>
        <ExternalButtonLink href={externalLinks.learn}>
          Learn more about CAC
        </ExternalButtonLink>
        <ExternalButtonLink href={externalLinks.donate}>
          Donate to CAC
        </ExternalButtonLink>
        <ExternalButtonLink href={paths.data} variant="secondary">
          Explore data visualizations
        </ExternalButtonLink>
      </SimulationResultHelp>

      <section className="simulation-result__outcome" aria-label="Your outcome">
        <EndingFinances
          balance={formatUsd(balance)}
          unpaidBills={
            unpaidBills === undefined
              ? undefined
              : {
                  amount: formatUsd(unpaidBills),
                  hasBalanceDue: unpaidBills > 0,
                }
          }
        />
        <Button variant="secondary" onClick={() => onReplay(false)}>
          Replay from household selection
        </Button>
        <p className="simulation-result__note">
          Choose a household and start a fresh run without CAC assistance.
        </p>
      </section>

      {runId && <ResultComparisons key={runId} sessionId={runId} />}
    </div>
  )
}

export function EndingFinances({
  balance,
  unpaidBills,
}: {
  balance: string
  unpaidBills?: { amount: string; hasBalanceDue: boolean }
}) {
  return (
    <dl className="simulation-result__finances" aria-label="Ending finances">
      <div>
        <dt>Ending balance</dt>
        <dd className="simulation-result__amount">{balance}</dd>
      </div>
      {unpaidBills !== undefined && (
        <div>
          <dt>Unpaid obligations</dt>
          <dd className="simulation-result__amount">{unpaidBills.amount}</dd>
          <dd className="simulation-result__finance-note">
            {unpaidBills.hasBalanceDue
              ? 'Includes late fees. These bills remain unpaid and may have consequences beyond this month.'
              : 'No unpaid bills or fees.'}
          </dd>
        </div>
      )}
    </dl>
  )
}

export function SimulationResultHelp({
  description,
  children,
}: {
  description: ReactNode
  children: ReactNode
}) {
  return (
    <section className="simulation-result__help" aria-labelledby="result-help">
      <div className="simulation-result__help-content">
        <h3 id="result-help">When money is tight, CAC can help.</h3>
        {description}
        <div className="simulation-result__actions">{children}</div>
      </div>
      <img className="simulation-result__help-photo" src={pantryPhoto} alt="" />
    </section>
  )
}

export function ResultComparisons({
  sessionId,
  group = false,
}: {
  sessionId: string
  group?: boolean
}) {
  const [average, setAverage] = useState<number | null>()
  const [rows, setRows] = useState<ResultComparison[] | null>(null)
  const [failed, setFailed] = useState(false)
  const [attempt, setAttempt] = useState(0)

  useEffect(() => {
    let current = true
    const history = Promise.resolve().then(() =>
      loadResultHistory(sessionId, group),
    )
    void history.then(
      (result) => {
        if (current) setAverage(result.averageBalance)
      },
      () => {
        if (current) setAverage(undefined)
      },
    )
    const comparisons = group
      ? history.then((result) => result.comparisons)
      : loadResultComparisons(sessionId)
    void comparisons.then(
      (result) => {
        if (current) setRows(result)
      },
      () => {
        if (current) setFailed(true)
      },
    )
    return () => {
      current = false
    }
  }, [sessionId, group, attempt])

  return (
    <section
      className="simulation-result__comparison"
      aria-labelledby="result-comparison"
    >
      <h3 id="result-comparison">How players answered</h3>
      <p>
        {group
          ? 'Group decisions compared with votes from past groups using the same household and assistance setting.'
          : 'Decisions you answered, with comparisons to other players using the same household and assistance setting.'}
      </p>
      <p>
        Average ending balance for this household and assistance setting:{' '}
        {average === undefined
          ? 'Unavailable'
          : average === null
            ? 'Insufficient completed runs'
            : formatUsd(usdCents(Math.round(average * 100)))}
      </p>
      {failed ? (
        <div>
          <p role="status">Player comparisons are unavailable right now.</p>
          <Button
            variant="text"
            onClick={() => {
              setFailed(false)
              setAttempt(attempt + 1)
            }}
          >
            Retry comparisons
          </Button>
        </div>
      ) : rows === null ? (
        <p role="status">Loading player comparisons…</p>
      ) : rows.length === 0 ? (
        <p>No scenario answers were saved for this run.</p>
      ) : (
        <div className="simulation-result__cards">
          {rows.map((row) => (
            <article key={row.category}>
              <p className="simulation-result__category">{row.category}</p>
              <h4>{row.question}</h4>
              <p>
                <strong>
                  {group ? 'Top vote in your group' : 'Your answer'}
                </strong>{' '}
                <span>{row.answer}</span>
              </p>
              {(!group || row.responses !== null) && (
                <p>
                  {row.responses ?? 1}{' '}
                  {(row.responses ?? 1) === 1 ? 'response' : 'responses'}
                </p>
              )}
              {group && row.responses === null && (
                <p>Insufficient historical responses</p>
              )}
              <ComparisonPie
                options={
                  row.responses === null
                    ? group
                      ? []
                      : [{ id: 'own', label: row.answer, percent: 100 }]
                    : row.options
                }
              />
            </article>
          ))}
        </div>
      )}
    </section>
  )
}

const pieColors = [
  '#9e203b',
  '#456345',
  '#315e80',
  '#90571c',
  '#68518b',
  '#216a6c',
]

function ComparisonPie({ options }: { options: ResultComparison['options'] }) {
  const total = options.reduce((sum, option) => sum + option.percent, 0)
  const slices = options.map((option, index) => {
    const color = pieColors[index % pieColors.length]
    const start = options
      .slice(0, index)
      .reduce((sum, previous) => sum + previous.percent, 0)
    const end = start + option.percent
    return {
      ...option,
      color,
      stop: `${color} ${(100 * start) / total}% ${(100 * end) / total}%`,
    }
  })
  return (
    <>
      {total > 0 && (
        <div
          aria-hidden="true"
          className="simulation-result__pie"
          style={{
            background: `conic-gradient(${slices
              .filter((slice) => slice.percent > 0)
              .map((slice) => slice.stop)
              .join(', ')}, transparent 100%)`,
          }}
        />
      )}
      <ul
        className="simulation-result__legend"
        aria-label="Response percentages"
      >
        {slices.map((slice) => (
          <li key={slice.id}>
            <span aria-hidden="true" style={{ backgroundColor: slice.color }} />
            <span>{slice.label}</span>
            <strong>{slice.percent}%</strong>
          </li>
        ))}
      </ul>
    </>
  )
}
