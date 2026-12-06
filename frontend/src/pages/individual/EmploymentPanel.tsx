import { ConsequenceDialog } from '../../components/simulation/ConsequenceDialog'
import { ConsequenceScenario } from '../../components/simulation/ConsequenceScenario'
import { JobSearchIntro } from '../../components/simulation/JobSearchIntro'
import { useEffect, useEffectEvent, useRef, useState } from 'react'
import { useNavigate } from 'react-router'
import { Button } from '../../components/ui/Button'
import { useSetup } from '../../state/setupContext'
import {
  employmentSnapshot,
  employmentRestoreMessage,
  submitEmployment,
  hasPending,
  MissingEmploymentMarkerError,
  UnsupportedEmploymentDocumentError,
  type EmploymentAction,
  type CommittedEmployment,
} from '../../services/employmentGameplay'
import type { LoadedPlaythrough } from '../../types/playthrough'
import { paths } from '../../app/paths'
import { EmploymentGame } from './EmploymentGame'
import { ScenarioPanel } from '../../components/simulation/ScenarioPanel'
import { ScenarioFacts } from '../../components/simulation/ScenarioFacts'
import { PlaythroughRecovery } from './PlaythroughRecovery'
import type { BillSnapshot } from '../../services/billGameplay'
import {
  DueBillsPanel,
  type BillAction,
} from '../../components/simulation/BillControls'
import { formatUsd } from '../../lib/money'
import { useSimulationMutation } from '../../state/simulationMutation'

export function EmploymentPanel({
  run,
  onCommit,
  bills,
  billBusy = false,
  onBillAction,
  onPendingChange,
}: {
  run: LoadedPlaythrough
  onCommit: (snapshot: CommittedEmployment) => void | Promise<void>
  bills?: BillSnapshot | null
  billBusy?: boolean
  onBillAction?: BillAction
  onPendingChange?: (pending: boolean) => void
}) {
  const { replay, replayOf, setEmployment } = useSetup()
  const navigate = useNavigate()
  const [snapshot, setSnapshot] = useState<CommittedEmployment | null>(null)
  const [error, setError] = useState('')
  const [recoverable, setRecoverable] = useState(false)
  const [uncertain, setUncertain] = useState(false)
  const [pending, setPending] = useState(false)
  const [replaying, setReplaying] = useState(false)
  const busy = useRef(false)
  const mutation = useSimulationMutation()
  const markUncertain = mutation.uncertain
  async function startReplay(support: boolean) {
    if (busy.current || billBusy) return
    busy.current = true
    setReplaying(true)
    setError('')
    try {
      await replay(support)
      navigate(paths.individual)
    } catch {
      setError(
        'Unable to prepare replay. Check browser storage and try Replay again.',
      )
    } finally {
      busy.current = false
      setReplaying(false)
    }
  }
  useEffect(() => {
    onPendingChange?.(pending)
  }, [pending, onPendingChange])
  // Content identity is independent of financial synchronization. A payment or
  // decision can change cash/revision without changing the mounted day's panel.
  // Missing snapshots never establish that a day has no scheduled bills.
  const dayContentReady = Boolean(
    bills &&
    snapshot &&
    run.id === snapshot.run.id &&
    run.versionId === snapshot.run.versionId &&
    bills.run.id === snapshot.run.id &&
    bills.run.versionId === snapshot.run.versionId &&
    bills.run.currentDay === snapshot.run.currentDay &&
    bills.run.currentScenarioId === snapshot.run.currentScenarioId,
  )
  const billsReady =
    dayContentReady &&
    Boolean(
      bills &&
      snapshot &&
      bills.run.currentBalance === snapshot.run.currentBalance &&
      (bills.run.employmentState as { revision?: number })?.revision ===
        snapshot.revision,
    )
  const dueToday =
    bills?.items.some((b) => b.dueDay === snapshot?.run.currentDay) ?? false
  useEffect(() => {
    let current = true
    Promise.all([employmentSnapshot(run), hasPending(run.id)]).then(
      ([s, p]) => {
        if (current) {
          setSnapshot(s)
          setEmployment(s.state ? { runId: run.id, state: s.state } : null)
          setUncertain(p)
          markUncertain('employment', p)
        }
      },
      (cause) => {
        if (current) {
          setError(employmentRestoreMessage(cause))
          setRecoverable(
            cause instanceof MissingEmploymentMarkerError ||
              cause instanceof UnsupportedEmploymentDocumentError,
          )
        }
      },
    )
    return () => {
      current = false
    }
  }, [run, setEmployment, markUncertain])
  async function send(action: EmploymentAction, retry = false) {
    if (!snapshot || busy.current || billBusy || !mutation.begin(retry)) return
    busy.current = true
    setPending(true)
    setError('')
    try {
      const s = await submitEmployment(
        snapshot.run,
        snapshot.revision,
        action,
        retry,
      )
      setSnapshot(s)
      await onCommit(s)
      setUncertain(false)
      mutation.uncertain('employment', false)
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : 'Submission failed')
      const unresolved = await hasPending(run.id).catch(() => true)
      setUncertain(unresolved)
      mutation.uncertain('employment', unresolved)
    } finally {
      busy.current = false
      setPending(false)
      mutation.finish()
    }
  }
  const advanceAutomatically = useEffectEvent(() => {
    void send({ type: 'continue' })
  })
  useEffect(() => {
    const state = snapshot?.state
    if (!state || pending || uncertain || error || billBusy || mutation.busy)
      return
    if (
      state.stage === 'income' ||
      (state.stage === 'day' &&
        billsReady &&
        !dueToday &&
        (state.day === 2 || (state.day === 3 && state.hiredDay === 3)))
    ) {
      const timer = window.setTimeout(() => advanceAutomatically(), 0)
      return () => window.clearTimeout(timer)
    }
  }, [
    snapshot,
    pending,
    uncertain,
    error,
    billBusy,
    billsReady,
    dueToday,
    mutation.busy,
  ])
  const state = snapshot?.state
  const allowPlaceholder =
    billsReady &&
    !billBusy &&
    !uncertain &&
    !error &&
    !dueToday &&
    !snapshot?.run.currentScenarioId
  const skipInterviewDay =
    state?.stage === 'day' &&
    billsReady &&
    !dueToday &&
    (state.day === 2 || (state.day === 3 && state.hiredDay === 3))
  const popup = state?.stage === 'popup' ? state.popup : undefined
  const automatic = skipInterviewDay || state?.stage === 'income'
  return (
    <>
      {error && !popup && <p role="alert">{error}</p>}
      {recoverable && <PlaythroughRecovery />}
      {uncertain && !popup && (
        <Button
          loading={pending}
          onClick={() => {
            void send({ type: 'continue' }, true)
          }}
        >
          Reconcile pending submission
        </Button>
      )}
      <fieldset
        disabled={
          pending ||
          replaying ||
          uncertain ||
          automatic ||
          billBusy ||
          mutation.busy ||
          (state?.stage === 'day' && !billsReady)
        }
        aria-busy={pending || automatic}
        className="employment-controls"
      >
        {popup && snapshot ? (
          <ConsequenceScenario run={snapshot.run} popupId={popup.id} />
        ) : state?.stage === 'income' ? (
          <p className="scenario-loading" role="status">
            Loading…
          </p>
        ) : state?.stage === 'day' &&
          (!dayContentReady || (dueToday && !onBillAction)) ? (
          <p className="scenario-loading" role="status">
            Loading…
          </p>
        ) : skipInterviewDay ? (
          <p className="sr-only" role="status">
            Opening Day {state.day + 1}…
          </p>
        ) : state?.stage === 'day' && bills && dueToday && onBillAction ? (
          <DueBillsPanel
            snapshot={bills}
            onAction={onBillAction}
            busy={pending || billBusy}
            onContinue={() => void send({ type: 'continue' })}
          />
        ) : snapshot?.state &&
          snapshot.state.stage === 'day' &&
          snapshot.run.currentScenarioId ? (
          <ScenarioPanel
            key={`${snapshot.run.id}:${snapshot.run.currentScenarioId}`}
            run={snapshot.run}
            onCommit={(run) => {
              return employmentSnapshot(run).then(
                async (value) => {
                  setSnapshot(value)
                  await onCommit(value)
                },
                (cause) => {
                  setError('Unable to restore saved progress. Reload to retry.')
                  throw cause
                },
              )
            }}
            onContinue={() => void send({ type: 'continue' })}
          />
        ) : snapshot?.state ? (
          <EmploymentGame
            runId={snapshot.run.id}
            loading={pending || automatic}
            recapFacts={
              snapshot.run.versionId ? (
                <ScenarioFacts
                  runId={snapshot.run.id}
                  scenarioId={
                    snapshot.state.stage === 'reapply-result'
                      ? 'D003'
                      : snapshot.state.stage === 'interview-result'
                        ? snapshot.state.day === 3
                          ? 'D004'
                          : 'D002'
                        : 'D001'
                  }
                  versionId={snapshot.run.versionId}
                  supportEnabled={snapshot.run.supportEnabled === true}
                />
              ) : undefined
            }
            state={snapshot.state}
            allowPlaceholder={allowPlaceholder}
            dispatch={(a) => {
              void send(a)
            }}
            onReplay={(support) => {
              void startReplay(support)
            }}
          />
        ) : (
          snapshot && (
            <JobSearchIntro
              onContinue={() => {
                void send(
                  replayOf
                    ? { type: 'initialize', replayOf }
                    : { type: 'initialize' },
                )
              }}
            />
          )
        )}
        {state?.stage === 'complete' && bills && (
          <section aria-label="Unpaid obligations at completion">
            <h2>Unpaid obligations</h2>
            <p>{formatUsd(bills.outstandingTotal)}, including late fees.</p>
            {bills.outstandingTotal > 0 && (
              <p>
                These bills remain unpaid. Further consequences could occur
                beyond this month.
              </p>
            )}
          </section>
        )}
      </fieldset>
      {popup && (
        <ConsequenceDialog
          key={popup.id}
          description={popup.description}
          busy={pending}
          disabled={billBusy || (mutation.busy && !uncertain)}
          continueLabel={
            uncertain ? 'Reconcile pending submission' : 'Continue'
          }
          onContinue={() => void send({ type: 'continue' }, uncertain)}
        >
          {error && <p role="alert">{error}</p>}
        </ConsequenceDialog>
      )}
    </>
  )
}
