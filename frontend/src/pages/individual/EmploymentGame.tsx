import { ScenarioPicture } from '../../components/simulation/ScenarioPicture'
import { ScenarioLoading } from '../../components/simulation/ScenarioLoading'
import { useInterviewDescription } from '../../hooks/useInterviewDescription'
import { EmploymentLetter } from '../../components/simulation/EmploymentLetter'
import { useEffect, useRef, useState, type ReactNode } from 'react'
import { RadioGroup } from '../../components/ui/RadioGroup'
import { Button } from '../../components/ui/Button'
import { JobBoard } from '../../components/simulation/JobBoard'
import { formatUsd } from '../../lib/money'
import {
  availableJobs,
  cacInterviewClothingLabel,
  clothingOptions,
  type Action,
  type Clothing,
  type Walkthrough,
} from '../../state/employmentWalkthrough'
import '../../components/simulation/employment.css'
import { SimulationResult } from '../../components/simulation/SimulationResult'

const headings = {
  board: 'Find your next opportunity.',
  'preparation-result': 'CAC preparation completed.',
  'application-result': 'You got an interview!',
  day: 'Your household decisions.',
  interview: 'Your interview is today! What will you wear?',
  'interview-result': 'Your interview result.',
  reapply: 'A different opportunity.',
  'reapply-result': 'You got an interview!',
  income: 'Your weekly pay has arrived.',
  popup: 'Consequence',
  complete: 'You reached Day 30.',
  ended: 'Simulation ended early.',
} as const

export function EmploymentGame({
  state,
  dispatch,
  onReplay,
  recapFacts,
  allowPlaceholder = false,
  runId,
  unpaidBills,
  loading = false,
}: {
  state: Walkthrough
  dispatch: (action: Action) => void
  onReplay: (support: boolean) => void
  recapFacts?: ReactNode
  // The caller must resolve bills and real scenarios before allowing fallback.
  allowPlaceholder?: boolean
  unpaidBills?: Walkthrough['balance']
  runId?: string
  loading?: boolean
}) {
  const interview = useInterviewDescription(
    state.stage === 'interview' ? state.persona.versionId : null,
    state.persona.id,
    state.day === 3,
    state.support,
  )
  const heading = useRef<HTMLHeadingElement>(null)
  useEffect(() => {
    heading.current?.focus({ preventScroll: true })
    const panel = heading.current?.closest('.stage__panel')
    if (panel) panel.scrollTop = 0
    if (document.scrollingElement) document.scrollingElement.scrollTop = 0
    document.title =
      state.stage === 'day'
        ? `Day ${state.day} | CAC Poverty Simulation`
        : `${headings[state.stage]} | CAC Poverty Simulation`
  }, [state.stage, state.day, state.popup?.id])
  const advance = () => dispatch({ type: 'continue' })
  const target = state.jobs.find((item) => item.job.id === state.targetId)?.job
  const invited =
    state.stage === 'application-result' || state.stage === 'reapply-result'
  const finished = state.stage === 'complete' || state.stage === 'ended'
  const labels: Record<Clothing, string> = {
    purchase: 'Buy professional clothes',
    current: 'Make my current clothes work',
    cac: cacInterviewClothingLabel,
    owned: 'Wear my professional clothes',
  }
  return (
    <div
      key={`${state.stage}:${state.day}:${state.popup?.id ?? state.targetId ?? ''}`}
      className="employment-game"
    >
      <div className="employment-layout">
        <section className="employment-content" aria-labelledby="page-heading">
          {state.stage !== 'day' && state.stage !== 'income' && (
            <p className="placeholder-label">
              {state.day === 0
                ? 'Before Day 1 · Job search'
                : `Day ${state.day} of 30`}
              {state.stage === 'reapply' && ' · Reapply'}
            </p>
          )}
          {!invited && state.stage !== 'interview' && (
            <h2
              id="page-heading"
              className={
                state.stage === 'day' || state.stage === 'income'
                  ? 'sr-only'
                  : undefined
              }
              ref={heading}
              tabIndex={-1}
            >
              {headings[state.stage]}
            </h2>
          )}
          {(state.stage === 'board' || state.stage === 'reapply') && (
            <JobBoard
              key={state.stage}
              jobs={state.jobs}
              eligibleIds={availableJobs(state).map((item) => item.job.id)}
              reapplying={state.stage === 'reapply'}
              onApply={(jobId) => dispatch({ type: 'apply', jobId })}
              onPrepare={
                state.support && !state.prepared && state.stage === 'board'
                  ? () => dispatch({ type: 'prepare' })
                  : undefined
              }
            />
          )}
          {state.stage === 'preparation-result' && (
            <div>
              <p>
                You used resources at the CAC Empowerment Center. Return to the
                job board to explore more opportunities.
              </p>
              <Button onClick={advance}>Return to job board</Button>
            </div>
          )}
          {state.stage === 'application-result' && (
            <div>
              <div className="decision-summary decision-summary--saved employment-outcome">
                <div className="decision-summary__story">
                  <h2 id="page-heading" tabIndex={-1} ref={heading}>
                    {headings[state.stage]}
                  </h2>
                </div>
                <EmploymentLetter
                  kind="invitation"
                  job={target?.title}
                  persona={state.persona.name}
                  day={2}
                />
              </div>
              {recapFacts}
              <Button className="scenario-continue" onClick={advance}>
                Start Day 1
              </Button>
            </div>
          )}

          {state.stage === 'interview' && (
            <>
              <div className="decision-summary">
                {interview.imageSource && (
                  <ScenarioPicture {...interview.imageSource} />
                )}
                <div className="decision-summary__story">
                  <h2 id="page-heading" ref={heading} tabIndex={-1}>
                    {headings.interview}
                  </h2>
                  <p>
                    {interview.description ??
                      (target
                        ? `You have ${state.day === 3 ? 'a follow-up' : 'an'} interview for the ${target.title} job today. Choose what to wear.`
                        : 'Your interview is today. Choose what to wear.')}
                  </p>
                </div>
              </div>
              <div
                className="scenario-choice-controls"
                role="group"
                aria-label="Interview clothing"
              >
                <ClothingDecision
                  key={`${state.day}:${state.targetId}`}
                  state={state}
                  labels={labels}
                  onSubmit={(choice) => dispatch({ type: 'interview', choice })}
                />
              </div>
            </>
          )}
          {state.stage === 'interview-result' && (
            <div role="status">
              <div className="decision-summary decision-summary--saved employment-outcome">
                <div className="decision-summary__story">
                  <h2>
                    {state.hiredDay !== null
                      ? `You got the ${target?.title} job.`
                      : 'The interview did not lead to an offer.'}
                  </h2>
                </div>
                <EmploymentLetter
                  kind={state.hiredDay === null ? 'rejection' : 'offer'}
                  job={target?.title}
                  persona={state.persona.name}
                  weeklyPay={
                    target && target.weeklyGrossIncome > 0
                      ? formatUsd(target.weeklyGrossIncome)
                      : undefined
                  }
                />
              </div>
              {recapFacts}
              <Button className="scenario-continue" onClick={advance}>
                {state.hiredDay === null
                  ? 'Search open jobs'
                  : `Continue to Day ${state.day + 1}`}
              </Button>
            </div>
          )}
          {state.stage === 'reapply-result' && (
            <div>
              <div className="decision-summary decision-summary--saved employment-outcome">
                <div className="decision-summary__story">
                  <h2 id="page-heading" tabIndex={-1} ref={heading}>
                    {headings[state.stage]}
                  </h2>
                </div>
                <EmploymentLetter
                  kind="invitation"
                  job={target?.title}
                  persona={state.persona.name}
                  day={3}
                />
              </div>
              {recapFacts}
              <Button className="scenario-continue" onClick={advance}>
                Continue to Day 3
              </Button>
            </div>
          )}
          {(state.stage === 'day' || state.stage === 'income') &&
            (loading || state.stage === 'income' || !allowPlaceholder ? (
              <ScenarioLoading />
            ) : (
              <div>
                <p className="scenario-loading">No more decisions today.</p>
                <Button onClick={advance}>
                  {state.day === 30 ? 'Finish Day 30' : 'Next'}
                </Button>
              </div>
            ))}
          {finished && (
            <SimulationResult
              reason={state.reason}
              balance={state.balance}
              runId={runId}
              unpaidBills={unpaidBills}
              onReplay={onReplay}
            />
          )}
        </section>
      </div>
    </div>
  )
}

function ClothingDecision({
  state,
  labels,
  onSubmit,
}: {
  state: Walkthrough
  labels: Record<Clothing, string>
  onSubmit: (choice: Clothing) => void
}) {
  const [selected, select] = useState<Clothing | null>(null)
  const options = clothingOptions(state)
  return (
    <RadioGroup
      label="Your decision"
      name="interview-clothing"
      value={selected}
      options={options.map((choice) => ({
        value: choice,
        label: labels[choice],
        description:
          choice === 'purchase'
            ? `Pay ${formatUsd(state.clothingCost)} for an interview outfit.`
            : choice === 'owned'
              ? 'Wear the professional clothes you already have.'
              : choice === 'cac'
                ? 'Get professional clothing through CAC at no cost.'
                : 'Wear clothes you already own at no cost.',
      }))}
      onChange={(value) => {
        const choice = options.find((option) => option === value)
        if (!choice) return
        select(choice)
        onSubmit(choice)
      }}
    />
  )
}
