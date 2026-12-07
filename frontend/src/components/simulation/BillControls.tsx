import type {
  Bill,
  BillDecisionAction,
  BillSnapshot,
} from '../../services/billGameplay'
import { useState, useRef, useEffect } from 'react'
import { RadioGroup } from '../ui/RadioGroup'
import {
  cacBillDescription,
  cacBillLabel,
  scenarioDescription,
} from '../../lib/gameplayText'
import { billAssistanceUsed, settlement } from '../../services/billGameplay'
import { formatUsd } from '../../lib/money'
import { Button } from '../ui/Button'
import { ExpenseRow } from './ExpenseRow'
import { ScenarioFacts } from './ScenarioFacts'
import { DecisionRecap } from './DecisionRecap'
import { usdCents } from '../../types/domain'

export type BillAction = (id: string, action: BillDecisionAction) => void

function paymentReceipt(bill: Bill) {
  return {
    choice: bill.paidAt
      ? bill.paidWithCac
        ? cacBillLabel
        : 'Pay the bill'
      : 'Ignore the bill for now',
    change: usdCents(
      bill.paidAt ? billAssistanceUsed(bill) - settlement(bill) : 0,
    ),
    cacAssistanceUsed: bill.cacAssistanceUsed,
    balanceAfter: bill.paymentBalanceAfter ?? undefined,
    outstanding: bill.ignoredAt && !bill.paidAt ? settlement(bill) : undefined,
  }
}

function BillDecision({
  bill,
  snapshot,
  onAction,
  busy,
}: {
  bill: Bill
  snapshot: BillSnapshot
  onAction: BillAction
  busy: boolean
}) {
  const [selected, select] = useState<BillDecisionAction | null>(null)
  const sending = useRef(false)
  const wasBusy = useRef(false)
  useEffect(() => {
    if (wasBusy.current && !busy) sending.current = false
    wasBusy.current = busy
  }, [busy])
  const assistance = snapshot.run.cacAssistanceBalance
  const resolved = Boolean(bill.paidAt || bill.ignoredAt)
  return (
    <article className="bill-decision" aria-label={bill.name}>
      <div className="scenario-enter" key={resolved ? 'receipt' : 'choice'}>
        <DecisionRecap
          title={bill.name}
          imagePath={bill.imagePath}
          description={
            bill.description
              ? scenarioDescription(
                  bill.description,
                  snapshot.run.supportEnabled === true,
                )
              : undefined
          }
          day={bill.dueDay}
          receipt={resolved ? paymentReceipt(bill) : undefined}
        />
        {!resolved ? (
          <fieldset
            className="employment-controls scenario-choice-controls"
            disabled={busy}
            aria-busy={busy}
          >
            <RadioGroup
              label="Your decision"
              name={`bill-${bill.id}`}
              value={selected}
              onChange={(value) => {
                if (!busy && !sending.current) {
                  sending.current = true
                  select(value as BillDecisionAction)
                  onAction(bill.id, value as BillDecisionAction)
                }
              }}
              options={[
                {
                  value: 'pay',
                  label: 'Pay the bill',
                  description: `Pay ${formatUsd(settlement(bill))} now.`,
                  ariaLabel: `Pay ${bill.name}`,
                },
                ...(snapshot.run.supportEnabled === true
                  ? [
                      {
                        value: 'cac',
                        label: cacBillLabel,
                        disabled: assistance === 0,
                        description:
                          assistance === 0
                            ? 'No CAC financial assistance remaining.'
                            : assistance == null
                              ? 'CAC pays this bill.'
                              : cacBillDescription,
                        ariaLabel: `${cacBillLabel} to pay ${bill.name}`,
                      },
                    ]
                  : []),
                {
                  value: 'ignore',
                  label: 'Ignore the bill for now',
                  description:
                    bill.fee > 0
                      ? `A late fee of ${formatUsd(bill.fee)} will be added to what you owe.`
                      : 'The bill will remain unpaid.',
                  ariaLabel: `Ignore ${bill.name}`,
                },
              ]}
            />
          </fieldset>
        ) : (
          <>
            {snapshot.run.versionId && (
              <ScenarioFacts
                runId={snapshot.run.id}
                scenarioId={`bill:${bill.id}`}
                versionId={snapshot.run.versionId}
                supportEnabled={snapshot.run.supportEnabled === true}
              />
            )}
          </>
        )}
      </div>
    </article>
  )
}

function OverdueBillRow({
  bill,
  onAction,
  busy,
  supportEnabled,
  assistanceExhausted,
}: {
  bill: Bill
  onAction: BillAction
  busy: boolean
  supportEnabled: boolean
  assistanceExhausted: boolean
}) {
  return (
    <ExpenseRow
      name={bill.name}
      dueLabel={`Due Day ${bill.dueDay}`}
      amount={settlement(bill)}
      variant="overdue"
      detail={<small>Late fee: {formatUsd(bill.fee)}</small>}
      actions={
        <>
          <Button
            disabled={busy}
            aria-label={`Pay ${bill.name}`}
            onClick={() => onAction(bill.id, 'pay')}
          >
            Pay
          </Button>
          {supportEnabled && (
            <Button
              disabled={busy || assistanceExhausted}
              variant="secondary"
              aria-label={`Use CAC assistance to pay ${bill.name}`}
              onClick={() => onAction(bill.id, 'cac')}
            >
              Use CAC assistance
            </Button>
          )}
        </>
      }
    />
  )
}

export function DueBillsPanel({
  snapshot,
  onAction,
  busy,
  onContinue,
}: {
  snapshot: BillSnapshot
  onAction: BillAction
  busy: boolean
  onContinue: () => void
}) {
  const due = snapshot.items.filter((b) => b.dueDay === snapshot.run.currentDay)
  const resolved = due.every((b) => b.paidAt || b.ignoredAt)
  return (
    <section aria-label="Bills due today">
      {due.map((bill) => (
        <BillDecision
          key={bill.id}
          bill={bill}
          snapshot={snapshot}
          onAction={onAction}
          busy={busy}
        />
      ))}
      {resolved && (
        <div className="scenario-continue">
          <Button disabled={busy} onClick={onContinue}>
            {snapshot.run.currentDay === 30
              ? 'Finish Day 30'
              : 'Continue to next day'}
          </Button>
        </div>
      )}
    </section>
  )
}

export function OverdueBills({
  snapshot,
  onAction,
  busy,
}: {
  snapshot: BillSnapshot
  onAction: BillAction
  busy: boolean
}) {
  const overdue = snapshot.items.filter((b) => b.ignoredAt && !b.paidAt)
  if (!overdue.length) return null
  const active =
    snapshot.run.status === 'active' &&
    (snapshot.run.employmentState as { stage?: string })?.stage === 'day'
  return (
    <section className="finance-overdue" aria-label="Overdue">
      <h2>Overdue</h2>
      <p className="finance-overdue-total">
        Total outstanding: <strong>{formatUsd(snapshot.overdueTotal)}</strong>
      </p>
      <ul className="finance-upcoming">
        {overdue.map((bill) => (
          <OverdueBillRow
            key={bill.id}
            bill={bill}
            onAction={onAction}
            busy={busy || !active}
            supportEnabled={snapshot.run.supportEnabled === true}
            assistanceExhausted={snapshot.run.cacAssistanceBalance === 0}
          />
        ))}
      </ul>
    </section>
  )
}
