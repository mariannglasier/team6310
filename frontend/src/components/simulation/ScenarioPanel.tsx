import { ScenarioLoading } from './ScenarioLoading'
import { useEffect, useRef, useState } from 'react'
import { loadScenario } from '../../services/scenarioContent'
import {
  restoreScenario,
  submitScenario,
  type ScenarioRunSnapshot,
} from '../../services/scenarioGameplay'
import type { LoadedPlaythrough } from '../../types/playthrough'
import type { Scenario } from '../../types/domain'
import { RadioGroup } from '../ui/RadioGroup'
import { Button } from '../ui/Button'
import { formatUsd } from '../../lib/money'
import { ScenarioFacts } from './ScenarioFacts'
import { scenarioDescription } from '../../lib/gameplayText'
import { useSimulationMutation } from '../../state/simulationMutation'
import { DecisionRecap } from './DecisionRecap'

export function ScenarioPanel({
  run,
  onCommit,
  onContinue,
}: {
  run: LoadedPlaythrough
  onCommit: (run: LoadedPlaythrough) => void | Promise<void>
  onContinue: () => void
}) {
  const [scenario, setScenario] = useState<Scenario | null>(null)
  const [saved, setSaved] = useState<ScenarioRunSnapshot | null>(null)
  const [selected, select] = useState<string | null>(null)
  const [error, setError] = useState('')
  const [pending, setPending] = useState(false)
  const busy = useRef(false)
  const mutation = useSimulationMutation()
  const [uncertain, setUncertain] = useState(false)
  useEffect(() => {
    let active = true
    void (async () => {
      try {
        const content = await loadScenario(
          run.currentScenarioId!,
          run.versionId!,
        )
        if (!content) throw new Error('Scenario unavailable')
        const snapshot = await restoreScenario(run, content)
        if (active) {
          setScenario(content)
          setSaved(snapshot)
          if (snapshot.run.currentBalance !== run.currentBalance)
            await onCommit(snapshot.run)
        }
      } catch {
        if (active) setError('Unable to load this scenario. Reload to retry.')
      }
    })()
    return () => {
      active = false
    }
    // Run/scenario identity controls restoration; balance updates must not reset selection.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [run.id, run.currentScenarioId, run.versionId])
  async function submit(choiceId: string) {
    if (
      !scenario ||
      !choiceId ||
      busy.current ||
      saved?.decision ||
      !mutation.begin()
    )
      return
    busy.current = true
    select(choiceId)
    setPending(true)
    setError('')
    try {
      const value = await submitScenario(run, scenario, choiceId)
      setSaved(value)
      await onCommit(value.run)
    } catch {
      setError('Unable to confirm your decision. Reload or retry.')
      try {
        const value = await restoreScenario(run, scenario)
        setSaved(value)
        await onCommit(value.run)
      } catch {
        setUncertain(true)
        mutation.uncertain('scenario', true)
      }
    } finally {
      busy.current = false
      setPending(false)
      mutation.finish()
    }
  }
  async function reconcile() {
    if (!scenario || busy.current || !mutation.begin(true)) return
    busy.current = true
    setPending(true)
    try {
      const value = await restoreScenario(run, scenario)
      setSaved(value)
      await onCommit(value.run)
      setUncertain(false)
      mutation.uncertain('scenario', false)
      setError('')
    } catch {
      setError('Unable to confirm your decision. Reload or retry.')
    } finally {
      busy.current = false
      setPending(false)
      mutation.finish()
    }
  }
  return (
    <section className="scenario-panel" aria-label="Ordinary scenario">
      {error && <p role="alert">{error}</p>}
      {uncertain && (
        <Button disabled={pending} onClick={() => void reconcile()}>
          Reload saved decision
        </Button>
      )}
      {!scenario && !error && <ScenarioLoading />}
      {scenario && (
        <div
          className="scenario-enter"
          key={saved?.decision ? 'recap' : 'choice'}
        >
          <DecisionRecap
            title={scenario.title}
            imageSource={{
              scenarioId: scenario.id,
              versionId: scenario.versionId,
            }}
            description={scenarioDescription(
              scenario.description,
              run.supportEnabled === true,
            )}
            day={run.currentDay ?? 1}
            outcome={saved?.decision ? saved.responseText : null}
            receipt={
              saved?.decision
                ? {
                    choice:
                      scenario.choices.find(
                        (c) => c.id === saved.decision!.choiceId,
                      )?.text ?? 'Your decision',
                    change: saved.decision.balanceChangeApplied,
                    balanceAfter: saved.decision.balanceAfter,
                  }
                : undefined
            }
          />
          {!scenario.choices.length ? (
            <p role="alert">Choices are unavailable.</p>
          ) : !saved?.decision ? (
            <fieldset
              disabled={
                pending ||
                uncertain ||
                mutation.busy ||
                !!saved?.decision ||
                saved?.run.status === 'ended'
              }
              aria-busy={pending}
              className="employment-controls scenario-choice-controls"
            >
              <RadioGroup
                label="Your decision"
                name="scenario-choice"
                value={saved?.decision?.choiceId ?? selected}
                onChange={(choiceId) => void submit(choiceId)}
                options={scenario.choices
                  .filter(
                    (choice) =>
                      !choice.requiresCac || run.supportEnabled === true,
                  )
                  .sort(
                    (first, second) =>
                      (second.upfrontCost || -second.balanceChange) -
                      (first.upfrontCost || -first.balanceChange),
                  )
                  .map((choice) => ({
                    value: choice.id,
                    label: choice.text,
                    description:
                      choice.upfrontCost && choice.upfrontCost > 0
                        ? `Initial expense: ${formatUsd(choice.upfrontCost)}`
                        : choice.balanceChange < 0
                          ? formatUsd(choice.balanceChange)
                          : undefined,
                  }))}
              />
            </fieldset>
          ) : null}
          {saved?.run.status === 'ended' && (
            <p role="status">Opening your results…</p>
          )}
          {saved?.decision && (
            <>
              <ScenarioFacts
                runId={saved.run.id}
                scenarioId={scenario.id}
                versionId={scenario.versionId}
                supportEnabled={saved.run.supportEnabled === true}
              />
              <div className="scenario-continue">
                <Button onClick={onContinue}>Continue to next day</Button>
              </div>
            </>
          )}
        </div>
      )}
    </section>
  )
}
