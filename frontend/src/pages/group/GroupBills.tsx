import { ScenarioFacts } from '../../components/simulation/ScenarioFacts'
import { ScenarioPicture } from '../../components/simulation/ScenarioPicture'
import {
  cacBillDescription,
  cacBillLabel,
  scenarioDescription,
  scenarioProse,
} from '../../lib/gameplayText'
import { Button } from '../../components/ui/Button'
import { RadioGroup } from '../../components/ui/RadioGroup'
import { ExpenseRow } from '../../components/simulation/ExpenseRow'
import { DecisionRecap } from '../../components/simulation/DecisionRecap'
import { parseUsdCents } from '../../services/contentService'
import { usdCents } from '../../types/domain'
import type {
  BillChoice,
  GroupBill,
  GroupBillReceipt,
  GroupBillRound,
  GroupSession,
  GroupUpcomingBill,
} from '../../services/groupSessionService'
import { formatVoteTally, voteFill } from './voteTally'

const dollars = new Intl.NumberFormat('en-US', {
  style: 'currency',
  currency: 'USD',
})
const money = (value: string | number) => dollars.format(Number(value))

function projectedBills(session: GroupSession): GroupUpcomingBill[] {
  if (session.upcomingBills) return session.upcomingBills
  const occurrences: GroupUpcomingBill[] = []
  for (const expense of session.sharedExpenses ?? []) {
    const interval = expense.repeatIntervalDays ?? 31
    if (
      !Number.isInteger(interval) ||
      interval <= 0 ||
      !Number.isInteger(expense.firstDueDay) ||
      expense.firstDueDay < 1
    )
      continue
    for (
      let day = expense.firstDueDay;
      day <= session.totalDayCount;
      day += interval
    ) {
      if (day >= session.currentDay) {
        occurrences.push({
          billId: `${expense.expenseId}:${day}`,
          name: expense.name,
          amount: expense.amount,
          dueDay: day,
        })
      }
    }
  }
  return occurrences
    .sort((a, b) => a.dueDay - b.dueDay || a.name.localeCompare(b.name))
    .slice(0, 3)
}

export function GroupUpcomingExpenses({ session }: { session: GroupSession }) {
  const upcoming = projectedBills(session)
  if (!upcoming.length) return null
  return (
    <div className="group-shared-expenses">
      <h3>Shared upcoming expenses</h3>
      <ul className="finance-upcoming">
        {upcoming.map((expense) => (
          <ExpenseRow
            key={expense.billId}
            name={expense.name}
            amount={parseUsdCents(expense.amount, 'Expense amount')}
            dueLabel={`Due Day ${expense.dueDay}`}
          />
        ))}
      </ul>
    </div>
  )
}

export function GroupBillBallot({
  bill,
  acceptingVotes,
  assistance,
  onVote,
  currentDay,
}: {
  bill: GroupBillRound
  acceptingVotes: boolean
  assistance?: number | string | null
  onVote?: (choice: BillChoice) => void
  currentDay: number
}) {
  const overdue = bill.dueDay < currentDay
  const choices: BillChoice[] =
    assistance == null ? ['pay', 'ignore'] : ['pay', 'cac', 'ignore']
  const exhausted = assistance != null && Number(assistance) === 0
  return (
    <>
      <div className="group-bill-prompt">
        {bill.imagePath && <ScenarioPicture imagePath={bill.imagePath} />}
        <div className="group-bill-prompt__story">
          <h1 id="page-heading">{bill.name}</h1>
          {bill.description && (
            <p>
              {scenarioProse(
                scenarioDescription(bill.description, assistance != null),
              )}
            </p>
          )}
        </div>
      </div>
      <p>
        Due Day {bill.dueDay} · {money(bill.total)} to pay in full
      </p>
      {overdue && (
        <p>
          {money(bill.principal)} bill + {money(bill.lateFee)} late fee
        </p>
      )}
      <div className="employment-controls scenario-choice-controls">
        <RadioGroup
          label={onVote ? 'Your vote' : 'Bill choices'}
          name="group-bill-choice"
          value={onVote ? bill.selectedChoice : null}
          disabled={!onVote || !acceptingVotes}
          onChange={(choice) => {
            if (choice === 'pay' || choice === 'ignore' || choice === 'cac')
              onVote?.(choice)
          }}
          options={choices.map((choice) => {
            const votes =
              choice === 'pay'
                ? bill.payVotes
                : choice === 'cac'
                  ? bill.cacVotes
                  : bill.ignoreVotes
            const label =
              choice === 'pay'
                ? 'Pay bill'
                : choice === 'cac'
                  ? cacBillLabel
                  : 'Ignore bill'
            return {
              value: choice,
              label,
              className: votes != null ? 'group-vote-fill' : undefined,
              style:
                votes != null ? voteFill(votes, bill.voteCount) : undefined,
              disabled: choice === 'cac' && exhausted,
              ariaLabel:
                onVote && bill.selectedChoice === choice
                  ? `${label}, Selected`
                  : label,
              description: (
                <>
                  {choice === 'pay'
                    ? `Pay ${money(bill.total)} now.`
                    : choice === 'cac'
                      ? exhausted
                        ? 'No CAC financial assistance remaining.'
                        : cacBillDescription
                      : overdue
                        ? 'Leave unpaid'
                        : `${money(bill.lateFee)} late fee`}
                  {votes != null && (
                    <span className="group-choice-tally">
                      {formatVoteTally(votes, bill.voteCount)}
                    </span>
                  )}
                </>
              ),
            }
          })}
        />
      </div>
    </>
  )
}

export function GroupBillResults({
  bills,
  session,
}: {
  bills: readonly GroupBillReceipt[]
  session: Pick<
    GroupSession,
    'sessionId' | 'currentDay' | 'versionId' | 'cacSupportEnabled'
  >
}) {
  return (
    <>
      <h1 id="page-heading">Today’s bills are resolved.</h1>
      <GroupBillReceipts bills={bills} session={session} />
    </>
  )
}

export function GroupBillReceipts({
  bills,
  session,
}: {
  bills: readonly GroupBillReceipt[]
  session: Pick<
    GroupSession,
    'sessionId' | 'currentDay' | 'versionId' | 'cacSupportEnabled'
  >
}) {
  return (
    <>
      {bills.map((bill) => {
        const total = parseUsdCents(bill.total, 'Bill total')
        const assistance =
          bill.cacAssistanceUsed == null
            ? undefined
            : parseUsdCents(bill.cacAssistanceUsed, 'CAC assistance used')
        return (
          <div key={bill.billId}>
            <DecisionRecap
              title={bill.name}
              day={bill.dueDay ?? session.currentDay}
              focusReceipt={false}
              group
              outcome={
                bill.paid ? 'Bill paid in full.' : 'Bill remains unpaid.'
              }
              receipt={{
                choice: bill.paid
                  ? assistance === undefined
                    ? 'Pay bill'
                    : cacBillLabel
                  : 'Leave unpaid',
                change: usdCents(bill.paid ? (assistance ?? 0) - total : 0),
                cacAssistanceUsed: assistance,
                balanceAfter:
                  bill.balanceAfter == null
                    ? undefined
                    : parseUsdCents(bill.balanceAfter, 'Balance after payment'),
                outstanding: bill.paid ? undefined : total,
              }}
            />
            <ScenarioFacts
              source="group"
              runId={session.sessionId}
              scenarioId={`bill:${bill.billId}`}
              versionId={session.versionId}
              supportEnabled={session.cacSupportEnabled}
            />
          </div>
        )
      })}
    </>
  )
}

export function GroupOverdueBills({
  bills,
  busy,
  onOpen,
}: {
  bills: readonly GroupBill[]
  busy: boolean
  onOpen: (billId: string) => void
}) {
  if (!bills.length) return null
  return (
    <section aria-label="Overdue bills">
      <h2>Overdue bills</h2>
      <ul>
        {bills.map((bill) => (
          <li key={bill.billId}>
            <span>
              {bill.name} · Day {bill.dueDay} · {money(bill.total)}{' '}
            </span>
            <Button
              variant="text"
              disabled={busy}
              aria-label={`Open vote for ${bill.name}, due Day ${bill.dueDay}`}
              onClick={() => onOpen(bill.billId)}
            >
              Open vote
            </Button>
            <span className="group-overdue-icon" aria-hidden="true">
              <svg
                viewBox="0 0 24 24"
                width="20"
                height="20"
                fill="none"
                stroke="currentColor"
                strokeWidth="1.5"
              >
                <path d="M5 3h14v18l-3-2-4 2-4-2-3 2Z M12 6v12m3-9h-4a1.5 1.5 0 0 0 0 3h2a1.5 1.5 0 0 1 0 3H9" />
              </svg>
            </span>
          </li>
        ))}
      </ul>
    </section>
  )
}
