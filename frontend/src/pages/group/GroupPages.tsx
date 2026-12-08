import { useInterviewDescription } from '../../hooks/useInterviewDescription'
import { SignedInParticipantError } from '../../services/participantSession'
import { EmploymentLetter } from '../../components/simulation/EmploymentLetter'
import { ConsequenceDialog } from '../../components/simulation/ConsequenceDialog'
import {
  useCallback,
  useEffect,
  useRef,
  useState,
  type Dispatch,
  type ReactNode,
  type SetStateAction,
} from 'react'
import { useLocation, useNavigate } from 'react-router'
import { PageSection } from '../../components/ui/PageSection'
import {
  FinanceTimeline,
  FinanceTotals,
} from '../../components/simulation/FinancialTracking'
import { JobSearchIntro } from '../../components/simulation/JobSearchIntro'
import { BalanceDisplay } from '../../components/simulation/BalanceDisplay'
import { parseUsdCents } from '../../services/contentService'
import { usdCents } from '../../types/domain'
import { DecisionRecap } from '../../components/simulation/DecisionRecap'
import { RadioGroup } from '../../components/ui/RadioGroup'
import { JobPosting } from '../../components/simulation/JobBoard'
import {
  ScenarioFactCards,
  ScenarioFacts,
} from '../../components/simulation/ScenarioFacts'
import {
  cacPreparationLabel,
  gameplayText,
  scenarioDescription,
} from '../../lib/gameplayText'
import { EmpowermentCenterDescription } from '../../components/simulation/EmpowermentCenterDescription'
import { cacInterviewClothingLabel } from '../../state/employmentWalkthrough'
import { Button, ButtonLink } from '../../components/ui/Button'
import { SelectField, TextField } from '../../components/ui/FormFields'
import { paths } from '../../app/paths'
import { HouseholdCarousel } from '../../components/simulation/HouseholdCarousel'
import { PersonaAvatar } from '../../components/simulation/PersonaAvatar'
import { loadPersonaAppearance } from '../../services/personaImages'
import { avatarTone } from '../../components/simulation/avatars'
import { useHouseholds } from '../../hooks/useHouseholds'
import '../../components/simulation/financialTracking.css'
import '../../components/simulation/employment.css'
import {
  groupSessionService,
  type BillAction,
  type BillChoice,
  type DecisionDuration,
  type GroupSession,
} from '../../services/groupSessionService'
import './group.css'
import { GroupEnding } from './GroupEnding'
import { GroupRoundDebrief } from './GroupRoundDebrief'
import { GroupChoicePrice } from './GroupChoicePrice'
import {
  GroupBillBallot,
  GroupBillResults,
  GroupBillReceipts,
  GroupOverdueBills,
  GroupUpcomingExpenses,
} from './GroupBills'
import { countVotes, formatVoteTally, voteFill } from './voteTally'

const weeklyPay = (value: number | string) =>
  new Intl.NumberFormat('en-US', {
    style: 'currency',
    currency: 'USD',
    maximumFractionDigits: 2,
  }).format(Number(value))

const groupMoney = (value: number | string | null | undefined) =>
  value == null ? null : parseUsdCents(value, 'Group budget amount')

function useGroupPolling(
  sessionId: string | undefined,
  busy: boolean,
  setSession: Dispatch<SetStateAction<GroupSession | null>>,
  onEndedByHost?: () => void,
) {
  const [staleSession, setStaleSession] = useState<string>()
  useEffect(() => {
    if (!sessionId || busy) return
    const id = sessionId
    let active = true
    let timer: number
    async function refresh() {
      try {
        const value = await groupSessionService.get(id)
        if (!active) return
        if (value?.sessionId !== id) {
          setStaleSession(id)
          return
        }
        setStaleSession(undefined)
        if (value.status === 'closed' && value.endedByHost) onEndedByHost?.()
        setSession((current) =>
          current?.sessionId === id && current.status === 'open'
            ? value
            : current,
        )
      } catch {
        if (active) setStaleSession(id)
      } finally {
        if (active) timer = window.setTimeout(refresh, 2000)
      }
    }
    timer = window.setTimeout(refresh, 2000)
    return () => {
      active = false
      window.clearTimeout(timer)
    }
  }, [busy, onEndedByHost, sessionId, setSession])
  return sessionId !== undefined && staleSession === sessionId
}

function GroupConnectionNotice() {
  return <p role="status">Group updates are delayed. Reconnecting…</p>
}

function GroupScenarioFacts({ session }: { session: GroupSession }) {
  if (
    session.roundType !== 'scenario' ||
    session.roundState !== 'results' ||
    session.activeBill ||
    !session.question
  )
    return null
  if (session.roundFacts?.length) {
    return (
      <ScenarioFactCards
        facts={session.roundFacts.map((fact) => ({
          ...fact,
          text: gameplayText(fact.text),
          semanticKey: fact.semanticKey ?? '',
        }))}
        supportEnabled={session.cacSupportEnabled}
        showSources
      />
    )
  }
  return (
    <ScenarioFacts
      source="group"
      runId={session.sessionId}
      scenarioId={session.question.scenarioId}
      versionId={session.versionId}
      supportEnabled={session.cacSupportEnabled}
    />
  )
}

function VoteProgress({ session }: { session: GroupSession }) {
  const votes = session.activeBill?.voteCount ?? session.voteCount
  return session.participantCount > 0 && votes >= session.participantCount ? (
    <strong className="group-everyone-voted">Everyone has voted</strong>
  ) : (
    <span>
      {votes}/{session.participantCount} voted
    </span>
  )
}

function VotingCountdown({ session }: { session: GroupSession }) {
  const deadline = session.roundDeadline
  if (session.roundState !== 'voting' || !deadline) return null
  return <ActiveVotingCountdown key={deadline} deadline={deadline} />
}

function ActiveVotingCountdown({ deadline }: { deadline: string }) {
  const [remainingSeconds, setRemainingSeconds] = useState(() =>
    deadline
      ? Math.max(0, Math.ceil((Date.parse(deadline) - Date.now()) / 1000))
      : 0,
  )

  useEffect(() => {
    const update = () =>
      setRemainingSeconds(
        Math.max(0, Math.ceil((Date.parse(deadline) - Date.now()) / 1000)),
      )
    const timer = window.setInterval(update, 250)
    return () => window.clearInterval(timer)
  }, [deadline])

  const minutes = Math.floor(remainingSeconds / 60)
  const seconds = remainingSeconds % 60
  const time = `${minutes}:${seconds.toString().padStart(2, '0')}`

  return (
    <div
      className={`group-countdown${remainingSeconds === 0 ? ' group-countdown--ended' : ''}`}
      role="timer"
      aria-live={remainingSeconds <= 10 ? 'polite' : 'off'}
      aria-label={
        remainingSeconds === 0
          ? 'Voting time has ended'
          : `${remainingSeconds} seconds remaining to vote`
      }
    >
      <span>
        {remainingSeconds === 0 ? 'Voting time ended' : 'Time to vote'}
      </span>
      <strong aria-hidden="true">{time}</strong>
    </div>
  )
}

function GroupJobBoard({
  session,
  onVote,
  busy = false,
}: {
  session: GroupSession
  onVote?: (jobId: string) => void
  busy?: boolean
}) {
  return (
    <div className="employment-board" role="group" aria-label="Available jobs">
      {session.jobs && !session.jobs.some((job) => job.eligible !== false) && (
        <p>No jobs are available for this household right now.</p>
      )}
      <div className="employment-board__postings">
        {session.jobs?.map((job) => {
          const interviewed =
            session.employmentAttempt === 2 &&
            session.roundState === 'voting' &&
            session.winningJobId === job.jobId
          const eligible = job.eligible !== false && !interviewed
          const selected = session.selectedJobId === job.jobId
          return (
            <JobPosting
              key={job.jobId}
              title={job.title}
              resultStyle={
                session.roundState === 'results'
                  ? voteFill(job.voteCount ?? 0, session.voteCount)
                  : undefined
              }
              description={job.description}
              hoursPerWeek={job.hoursPerWeek}
              weeklyPay={weeklyPay(job.weeklyGrossIncome)}
              needsEnglishSkills={job.needsEnglishSkills}
              needsComputerSkills={job.needsComputerSkills}
              eligible={eligible}
              selected={selected}
              status={
                eligible
                  ? session.roundState === 'results'
                    ? formatVoteTally(job.voteCount ?? 0, session.voteCount)
                    : selected
                      ? 'Selected'
                      : 'Now hiring'
                  : session.employmentAttempt === 2
                    ? 'Unavailable for this application'
                    : 'Qualifications not met'
              }
              onChoose={
                onVote && session.acceptingVotes && !busy
                  ? () => onVote(job.jobId)
                  : undefined
              }
            />
          )
        })}
      </div>
    </div>
  )
}

function GroupEmploymentOptions({
  session,
  onVote,
  busy = false,
}: {
  session: GroupSession
  onVote?: (optionId: string) => void
  busy?: boolean
}) {
  return (
    <div
      className="employment-choices"
      role="group"
      aria-label="Group decision"
    >
      {session.employmentOptions?.map((option) => (
        <button
          type="button"
          className={
            session.roundState === 'results'
              ? 'employment-choice group-vote-fill'
              : 'employment-choice'
          }
          style={
            session.roundState === 'results'
              ? voteFill(option.voteCount ?? 0, session.voteCount)
              : undefined
          }
          key={option.optionId}
          aria-pressed={session.selectedEmploymentOption === option.optionId}
          disabled={!onVote || !session.acceptingVotes || busy}
          onClick={() => onVote?.(option.optionId)}
        >
          <strong>
            {session.roundType === 'clothing' && option.optionId === 'cac'
              ? cacInterviewClothingLabel
              : session.roundType === 'preparation' &&
                  option.optionId === 'prepare'
                ? cacPreparationLabel
                : option.text}
            {session.selectedEmploymentOption === option.optionId &&
              session.roundState === 'voting' && (
                <span className="employment-selected"> · Selected</span>
              )}
          </strong>
          <span>
            {Number(option.cost ?? 0) > 0
              ? `Cost ${weeklyPay(option.cost ?? 0)}`
              : 'No cost'}
          </span>
          {session.roundState === 'results' && (
            <span>
              {formatVoteTally(option.voteCount ?? 0, session.voteCount)}
            </span>
          )}
        </button>
      ))}
    </div>
  )
}

function GroupEmploymentRound({
  session,
  busy = false,
  onJobVote,
  onEmploymentVote,
}: {
  session: GroupSession
  busy?: boolean
  onJobVote?: (jobId: string) => void
  onEmploymentVote?: (optionId: string) => void
}) {
  const interview = useInterviewDescription(
    session.roundType === 'clothing' &&
      session.employmentStage !== 'interview-result'
      ? session.versionId
      : null,
    session.sharedHouseholdId,
    session.employmentAttempt === 2,
    session.cacSupportEnabled,
  )
  const winningJob = session.jobs?.find(
    (job) => job.jobId === session.winningJobId,
  )
  if (session.employmentStage === 'interview-result') {
    return (
      <div className="decision-summary decision-summary--saved employment-outcome">
        <div className="decision-summary__story">
          <h1 id="page-heading">
            {session.interviewHired
              ? 'The group got the job.'
              : 'The interview did not lead to an offer.'}
          </h1>
        </div>
        <EmploymentLetter
          kind={session.interviewHired ? 'offer' : 'rejection'}
          job={winningJob?.title ?? session.employmentJobTitle ?? undefined}
          persona={session.sharedHouseholdName}
          weeklyPay={weeklyPay(session.weeklyIncome)}
        />
      </div>
    )
  }
  if (session.roundType === 'preparation') {
    return (
      <>
        <h1 id="page-heading">Prepare for the job search.</h1>
        <EmpowermentCenterDescription />
        <GroupEmploymentOptions
          session={session}
          busy={busy}
          onVote={onEmploymentVote}
        />
      </>
    )
  }

  if (session.roundType === 'clothing') {
    const job = winningJob?.title ?? session.employmentJobTitle
    return (
      <>
        <DecisionRecap
          headingId="page-heading"
          title="What will the household wear?"
          imageSource={interview.imageSource}
          description={
            interview.description ??
            (job
              ? `Your household has an interview for the ${job} job today. Vote for an outfit.`
              : 'Your household has an interview today. Vote for an outfit.')
          }
          day={session.currentDay}
        />
        <div className="scenario-choice-controls">
          <RadioGroup
            label={onEmploymentVote ? 'Your vote' : 'Group decision'}
            name="group-interview-clothing"
            value={session.selectedEmploymentOption}
            disabled={!onEmploymentVote || !session.acceptingVotes || busy}
            onChange={(value) => onEmploymentVote?.(value)}
            options={(session.employmentOptions ?? []).map((option) => {
              const revealed = session.roundState === 'results'
              const details =
                option.optionId === 'cac'
                  ? 'Get professional clothing through CAC at no cost.'
                  : option.optionId === 'owned'
                    ? 'Wear the professional clothes the household already has.'
                    : Number(option.cost ?? 0) > 0
                      ? `Pay ${weeklyPay(option.cost ?? 0)} for an interview outfit.`
                      : 'Wear clothes the household already owns at no cost.'
              return {
                value: option.optionId,
                label:
                  option.optionId === 'cac'
                    ? cacInterviewClothingLabel
                    : option.text,
                description: (
                  <>
                    {details}
                    {revealed && (
                      <span className="group-choice-tally">
                        {formatVoteTally(
                          option.voteCount ?? 0,
                          session.voteCount,
                        )}
                      </span>
                    )}
                  </>
                ),
                className: revealed ? 'group-vote-fill' : undefined,
                style: revealed
                  ? voteFill(option.voteCount ?? 0, session.voteCount)
                  : undefined,
              }
            })}
          />
        </div>
      </>
    )
  }
  return (
    <>
      <h1 id="page-heading">
        {session.employmentAttempt === 1
          ? 'Find your next opportunity.'
          : 'Apply for a different opportunity.'}
      </h1>
      {session.roundState !== 'results' && (
        <p className="group-lead">
          Your household is looking for work. Review the hours, pay, and
          requirements, then vote for a job to apply for.
        </p>
      )}

      {session.roundState === 'results' && winningJob && (
        <div className="decision-summary decision-summary--saved employment-outcome">
          <div className="decision-summary__story">
            <h2>The group chose {winningJob.title}.</h2>
          </div>
          <EmploymentLetter
            kind="invitation"
            job={winningJob.title}
            persona={session.sharedHouseholdName}
            day={session.employmentAttempt === 1 ? 2 : 3}
          />
        </div>
      )}
      <GroupJobBoard session={session} busy={busy} onVote={onJobVote} />
    </>
  )
}

function GroupScenarioRound({
  session,
  onVote,
}: {
  session: GroupSession
  onVote?: (choiceId: string) => void
}) {
  const question = session.question
  if (!question) return null
  const saved = session.scenarioReceipt
  return (
    <>
      <DecisionRecap
        headingId="page-heading"
        title={question.title}
        imageSource={{
          scenarioId: question.scenarioId,
          versionId: session.versionId,
        }}
        description={scenarioDescription(
          question.description,
          session.cacSupportEnabled === true,
        )}
        day={session.currentDay}
        group
        outcome={saved?.outcome ? gameplayText(saved.outcome) : null}
        receipt={
          saved
            ? {
                choice: gameplayText(saved.choice),
                change: parseUsdCents(saved.change, 'Shared decision change'),
                balanceAfter: parseUsdCents(
                  saved.balanceAfter,
                  'Shared balance after decision',
                ),
                unaffordable: saved.endsRun,
              }
            : undefined
        }
      />
      <div className="employment-controls scenario-choice-controls">
        <RadioGroup
          label={onVote ? 'Your vote' : 'Group choices'}
          name="group-scenario-choice"
          value={session.selectedChoiceId}
          disabled={!onVote || !session.acceptingVotes}
          onChange={(choiceId) => onVote?.(choiceId)}
          options={question.choices.map((choice) => ({
            value: choice.choiceId,
            label: choice.text,
            className:
              choice.voteCount !== null ? 'group-vote-fill' : undefined,
            style:
              choice.voteCount !== null
                ? voteFill(choice.voteCount, session.voteCount)
                : undefined,
            description: (
              <>
                <GroupChoicePrice
                  balanceChange={choice.balanceChange}
                  upfrontCost={choice.upfrontCost}
                />
                {choice.voteCount !== null && (
                  <span className="group-choice-tally">
                    {formatVoteTally(choice.voteCount, session.voteCount)}
                  </span>
                )}
              </>
            ),
          }))}
        />
      </div>
    </>
  )
}

function GroupScenarioShell({
  session,
  role,
  children,
}: {
  session: GroupSession
  role: 'host' | 'participant'
  children: ReactNode
}) {
  const { sharedHouseholdId, versionId } = session
  const [artwork, setArtwork] = useState<{
    personaId: string
    versionId: string
    imagePath: string | null
    tone: string | null
  } | null>(null)
  useEffect(() => {
    if (!sharedHouseholdId) return
    let active = true
    void loadPersonaAppearance(sharedHouseholdId, versionId).then(
      (appearance) => {
        if (active && appearance) {
          setArtwork({
            personaId: sharedHouseholdId,
            versionId,
            imagePath: appearance.image_path,
            tone: appearance.tone,
          })
        }
      },
      () => undefined,
    )
    return () => {
      active = false
    }
  }, [sharedHouseholdId, versionId])
  const appearance =
    artwork?.personaId === sharedHouseholdId && artwork.versionId === versionId
      ? artwork
      : null

  return (
    <div className="financial-tracking financial-tracking--preview">
      <FinanceTimeline
        displayDay={session.currentDay}
        firstPayday={session.interviewHired ? 7 : undefined}
      />
      <div className="finance-layout">
        <aside className="finance-sidebar" aria-label="Group session profile">
          <section className="finance-household">
            <span className="finance-label">
              {role === 'host' ? 'Facilitator view' : 'Shared household'}
            </span>
            <div className="finance-household-profile">
              {session.sharedHouseholdName && (
                <div
                  className="finance-avatar"
                  style={{
                    backgroundColor:
                      appearance?.tone ??
                      avatarTone(session.sharedHouseholdName),
                  }}
                >
                  <PersonaAvatar
                    name={session.sharedHouseholdName}
                    imagePath={appearance?.imagePath}
                    variant="profile"
                  />
                </div>
              )}
              <h2>{session.sharedHouseholdName ?? 'Group session'}</h2>
            </div>
            <small>Session code: {session.joinCode}</small>
            <small className="finance-profile-detail">
              {session.roundType === 'job'
                ? 'Before Day 1 · Job board'
                : session.roundType === 'preparation'
                  ? 'Before Day 1 · CAC preparation'
                  : session.roundType === 'clothing'
                    ? 'Before Day 1 · Interview'
                    : `Day ${session.currentDay} of 30`}
            </small>
          </section>
          <section className="finance-money">
            <span className="finance-label">Shared balance</span>
            <BalanceDisplay
              balance={
                session.sharedBalance === null
                  ? null
                  : parseUsdCents(session.sharedBalance, 'Shared balance')
              }
              incomeKey={
                session.lastPayday === session.currentDay
                  ? `${session.sessionId}:${session.currentDay}`
                  : undefined
              }
              missedDays={session.lastPaycheckMissedDays}
              income={
                session.lastPayday === session.currentDay
                  ? parseUsdCents(
                      session.lastPaycheckAmount ?? session.weeklyIncome,
                      'Paycheck',
                    )
                  : usdCents(0)
              }
            />
            {session.cacAssistanceBalance != null && (
              <div className="finance-assistance">
                <span className="finance-label">CAC financial assistance</span>
                <BalanceDisplay
                  balance={groupMoney(session.cacAssistanceBalance)}
                  label="CAC financial assistance"
                  income={usdCents(0)}
                  animateDecrease
                />
              </div>
            )}
            <span className="group-weekly-pay">
              Weekly pay: {weeklyPay(session.weeklyIncome)}
            </span>
            {session.cacSupportEnabled && <span>Playing with CAC support</span>}
            <FinanceTotals
              starting={groupMoney(session.startingBalance)}
              income={groupMoney(session.incomeReceived)}
              charged={groupMoney(session.expensesCharged)}
            />
          </section>
        </aside>
        <div className="finance-main stage__panel">
          <div className="finance-content">
            <div
              className="scenario-enter"
              key={[
                session.currentDay,
                session.currentScenarioId,
                session.roundType,
                session.roundState,
                session.employmentStage,
                session.employmentAttempt,
                session.billVoteRound,
                session.activeBill?.billId,
                session.scenarioReceipt?.choiceId,
                session.popup?.id,
              ].join(':')}
            >
              {children}
            </div>
          </div>
        </div>
        <aside className="finance-right" aria-label="Group session details">
          <section>
            <h2>Group session</h2>
            <p className="finance-subtitle">
              {session.jobIntroPending
                ? 'Job search'
                : session.roundState === 'voting'
                  ? 'Voting is open'
                  : session.roundState === 'results'
                    ? 'Voting results'
                    : 'Session complete'}
            </p>
            <VotingCountdown session={session} />
            <dl className="group-session-details">
              <div>
                <dt>Participants</dt>
                <dd>{session.participantCount}</dd>
              </div>
              <div>
                <dt>Decision time</dt>
                <dd>{session.decisionDurationSeconds} seconds</dd>
              </div>
              <div>
                <dt>Votes received</dt>
                <dd>
                  <VoteProgress session={session} />
                </dd>
              </div>
            </dl>
            <GroupUpcomingExpenses session={session} />
            <small>
              {role === 'host'
                ? 'End voting to reveal results, then advance when the group is ready.'
                : 'Your facilitator controls when the group moves to the next question.'}
            </small>
          </section>
        </aside>
      </div>
    </div>
  )
}

async function closeHostedSession(sessionId: string) {
  const closed = await groupSessionService.control(sessionId, 'close')
  if (closed?.status !== 'closed')
    throw new Error('Unable to end the session. Please retry.')
  return closed
}

const hostSignOutMessage =
  'You are signed in with an admin account. Log out to host a group session.'

export function HostPage() {
  const navigate = useNavigate()
  const { search } = useLocation()
  const newSessionRequested = useRef(new URLSearchParams(search).has('new'))
  const openSessionId = useRef<string | null>(null)
  const [session, setSession] = useState<GroupSession | null>(null)
  const [busy, setBusy] = useState(true)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [duration, setDuration] = useState<DecisionDuration>(60)
  const [cacSupport, setCacSupport] = useState(false)
  const [replaying, setReplaying] = useState(false)

  useEffect(() => {
    openSessionId.current =
      session?.status === 'open' ? session.sessionId : null
  }, [session])

  useEffect(
    () => () => {
      if (openSessionId.current) {
        void closeHostedSession(openSessionId.current).catch(() => {
          // The next visit from the landing page retries closing this session.
        })
      }
    },
    [],
  )
  async function replay(withAssistance: boolean) {
    if (!session || replaying) return
    setReplaying(true)
    setError('')
    try {
      const fresh = await groupSessionService.create(
        session.decisionDurationSeconds,
        withAssistance,
      )
      if (!fresh)
        throw new Error('Unable to create a new session. Please retry.')
      setSession(fresh)
    } catch {
      setError(
        'Unable to start replay. Your results are still saved. Please retry.',
      )
    } finally {
      setReplaying(false)
    }
  }
  useEffect(() => {
    let active = true
    groupSessionService
      .restore()
      .then(async (value) => {
        if (!active) return
        if (newSessionRequested.current) {
          if (value?.status === 'open')
            await closeHostedSession(value.sessionId)
          if (!active) return
          newSessionRequested.current = false
          void navigate(paths.host, { replace: true })
        } else {
          setSession(value)
        }
      })
      .catch((cause) => {
        if (active)
          setError(
            cause instanceof SignedInParticipantError
              ? hostSignOutMessage
              : 'Unable to restore your session. Please retry.',
          )
      })
      .finally(() => {
        if (active) setBusy(false)
      })
    return () => {
      active = false
    }
  }, [navigate])
  async function load(create: boolean) {
    setBusy(true)
    setError('')
    setNotice('')
    try {
      if (newSessionRequested.current) {
        const previous = await groupSessionService.restore()
        if (previous?.status === 'open')
          await closeHostedSession(previous.sessionId)
        newSessionRequested.current = false
        void navigate(paths.host, { replace: true })
      } else if (!create) {
        setSession(await groupSessionService.restore())
      }
      if (create)
        setSession(await groupSessionService.create(duration, cacSupport))
    } catch (cause) {
      setError(
        cause instanceof SignedInParticipantError
          ? hostSignOutMessage
          : cause instanceof Error
            ? cause.message
            : 'Unable to load session. Please retry.',
      )
    } finally {
      setBusy(false)
    }
  }
  async function copy() {
    if (!session) return
    try {
      await navigator.clipboard.writeText(session.joinCode)
      setNotice('Join code copied.')
    } catch {
      setNotice('Copy unavailable. Select the code above and copy it manually.')
    }
  }
  const sessionId = session?.status === 'open' ? session.sessionId : undefined
  const stale = useGroupPolling(sessionId, busy, setSession)
  async function control(
    action: Parameters<typeof groupSessionService.control>[1],
    exitToHome = false,
  ) {
    if (!session || busy) return
    setBusy(true)
    setError('')
    try {
      const updated = await (action === 'close'
        ? closeHostedSession(session.sessionId)
        : groupSessionService.control(session.sessionId, action))
      if (!updated)
        throw new Error('The session could not be updated. Please retry.')
      if (updated?.status === 'closed') openSessionId.current = null
      setSession(updated)
      if (exitToHome) void navigate(paths.home)
    } catch (cause) {
      setError(
        cause instanceof Error
          ? cause.message
          : 'Unable to update the session.',
      )
    } finally {
      setBusy(false)
    }
  }
  async function controlBill(billId: string, action: BillAction) {
    if (!session || busy) return
    setBusy(true)
    setError('')
    try {
      const updated = await groupSessionService.controlBill(
        session.sessionId,
        billId,
        session.billVoteRound ?? 0,
        action,
      )
      if (!updated) throw new Error('Unable to update this bill. Please retry.')
      setSession(updated)
    } catch (cause) {
      setError(
        cause instanceof Error ? cause.message : 'Unable to update this bill.',
      )
    } finally {
      setBusy(false)
    }
  }
  if (busy && !session) {
    return (
      <PageSection title="Host a Group" eyebrow="Facilitator">
        <p role="status">Loading session…</p>
      </PageSection>
    )
  }

  if (!session) {
    return (
      <section className="group-page" aria-labelledby="page-heading">
        <div className="group-setup-grid">
          <aside className="group-guide" aria-labelledby="group-guide-heading">
            <p className="group-kicker">Facilitator guide</p>
            <h2 id="group-guide-heading">How group play works</h2>
            <ol className="group-steps">
              <li>
                <strong>Share one session code</strong>
                <p>Participants use the code to join this group.</p>
              </li>
              <li>
                <strong>Vote for one shared household</strong>
                <p>
                  Participants vote for the household everyone will play as. The
                  group shares that household’s budget. You set CAC support.
                </p>
              </li>
              <li>
                <strong>Make space to reflect</strong>
                <p>Advance after everyone has reviewed their outcome.</p>
              </li>
            </ol>
          </aside>
          <div className="group-card group-card--setup">
            <span className="group-emblem" aria-hidden="true">
              ✦
            </span>
            <p className="group-kicker">Host a group</p>
            <h1 id="page-heading" tabIndex={-1}>
              Make room for conversation.
            </h1>
            <p className="group-lead">
              Create a session, invite your group, and guide the experience one
              choice at a time.
            </p>
            <form
              className="group-form"
              onSubmit={(event) => {
                event.preventDefault()
                void load(true)
              }}
            >
              <SelectField
                label="Decision duration"
                value={duration}
                onChange={(event) =>
                  setDuration(Number(event.target.value) as DecisionDuration)
                }
              >
                <option value={30}>30 seconds per decision</option>
                <option value={60}>60 seconds per decision</option>
                <option value={90}>90 seconds per decision</option>
                <option value={120}>2 minutes per decision</option>
              </SelectField>
              <SelectField
                label="CAC support"
                value={cacSupport ? 'with' : 'without'}
                onChange={(event) =>
                  setCacSupport(event.target.value === 'with')
                }
              >
                <option value="without">Play without CAC support</option>
                <option value="with">Play with CAC support</option>
              </SelectField>
              <div className="group-callout">
                <strong>Readiness assumption</strong>
                <p>
                  All joined participants must be ready before the facilitator
                  starts. The timer applies to decisions, not outcome reading.
                </p>
              </div>
              {error && <p role="alert">{error}</p>}
              <Button type="submit" loading={busy} fullWidth>
                Create group session →
              </Button>
            </form>
            <div className="group-actions">
              {error && (
                <Button variant="secondary" onClick={() => load(false)}>
                  Retry restoration
                </Button>
              )}
              <ButtonLink to={paths.home} variant="text">
                Back to home
              </ButtonLink>
            </div>
          </div>
        </div>
      </section>
    )
  }

  if (session.roundState === 'completed' || session.status === 'closed') {
    return (
      <>
        <GroupEnding
          key={session.sessionId}
          session={session}
          onReplay={replay}
          busy={replaying}
        />
        {error && <p role="alert">{error}</p>}
      </>
    )
  }

  if (session.jobIntroPending) {
    return (
      <GroupScenarioShell session={session} role="host">
        <JobSearchIntro
          headingId="page-heading"
          busy={busy}
          onContinue={() => void control('start_job_search')}
        />
        {error && <p role="alert">{error}</p>}
        <Button
          variant="secondary"
          disabled={busy}
          onClick={() => control('close')}
        >
          End group session
        </Button>
      </GroupScenarioShell>
    )
  }
  if (session.popup) {
    const popup = session.popup
    return (
      <GroupScenarioShell session={session} role="host">
        <section className="group-scenario-content">
          {session.question ? (
            <GroupScenarioRound session={session} />
          ) : (
            <h1 id="page-heading">Day {session.currentDay}</h1>
          )}
        </section>
        <ConsequenceDialog
          key={popup.id}
          description={popup.description}
          busy={busy}
          disabled={stale}
          onContinue={() => void control(`popup:${popup.id}`)}
        >
          {error && <p role="alert">{error}</p>}
          {stale && <GroupConnectionNotice />}
        </ConsequenceDialog>
      </GroupScenarioShell>
    )
  }
  if (session.roundState !== 'lobby') {
    return (
      <GroupScenarioShell session={session} role="host">
        <section
          className="group-scenario-content"
          aria-labelledby="page-heading"
        >
          <span className="group-badge">
            Host · {session.joinCode} · <VoteProgress session={session} />
          </span>
          {stale && <GroupConnectionNotice />}
          {
            <>
              <p className="placeholder-label">
                {session.roundType !== 'scenario'
                  ? 'Before Day 1 · Employment'
                  : `Day ${session.currentDay} of 30`}
              </p>
              {session.activeBill ? (
                <GroupBillBallot
                  bill={session.activeBill}
                  assistance={session.cacAssistanceBalance}
                  currentDay={session.currentDay}
                  acceptingVotes={false}
                />
              ) : session.isBillDay ? (
                <GroupBillResults
                  bills={session.resolvedBills ?? []}
                  session={session}
                />
              ) : session.roundType !== 'scenario' ? (
                <GroupEmploymentRound session={session} />
              ) : (
                <GroupScenarioRound session={session} />
              )}
              {session.roundState === 'voting' && !session.acceptingVotes && (
                <p role="status">
                  Voting is closed. Reveal the results when you’re ready.
                </p>
              )}
            </>
          }
          {(session.activeBill || !session.isBillDay) && (
            <GroupBillReceipts
              bills={session.resolvedBills ?? []}
              session={session}
            />
          )}
          <GroupRoundDebrief session={session} />
          {!session.activeBill &&
            !session.scenarioReceipt?.endsRun &&
            session.roundType === 'scenario' &&
            session.roundState === 'results' && (
              <GroupOverdueBills
                bills={session.overdueBills ?? []}
                busy={busy}
                onOpen={(billId) => void controlBill(billId, 'open_overdue')}
              />
            )}
          {error && <p role="alert">{error}</p>}
          <GroupScenarioFacts session={session} />
          <div className="employment-actions group-scenario-actions">
            {session.activeBill && session.roundState === 'voting' && (
              <Button
                loading={busy}
                onClick={() => {
                  if (session.activeBill)
                    void controlBill(session.activeBill.billId, 'end_voting')
                }}
              >
                {session.acceptingVotes
                  ? 'End bill voting'
                  : 'Reveal bill results'}
              </Button>
            )}
            {session.activeBill && session.roundState === 'results' && (
              <>
                {session.activeBill.voteCount === 0 ? (
                  <p role="status">
                    No votes were cast. Reopen voting to continue.
                  </p>
                ) : (
                  <Button
                    loading={busy}
                    onClick={() => {
                      if (session.activeBill)
                        void controlBill(session.activeBill.billId, 'confirm')
                    }}
                  >
                    Confirm bill decision
                  </Button>
                )}
                <Button
                  variant="secondary"
                  disabled={busy}
                  onClick={() => {
                    if (session.activeBill)
                      void controlBill(session.activeBill.billId, 'reopen')
                  }}
                >
                  Reopen bill voting
                </Button>
              </>
            )}
            {!session.activeBill && session.roundState === 'voting' && (
              <Button loading={busy} onClick={() => control('end_voting')}>
                {session.acceptingVotes ? 'End voting' : 'Reveal results'}
              </Button>
            )}
            {(session.ballotRetryReason || session.emptyRevealedBallot) && (
              <>
                <p role="status">
                  {session.ballotRetryReason === 'tie'
                    ? session.roundType === 'job'
                      ? 'The job vote ended in a tie. Reopen voting or randomly choose a job that received a vote.'
                      : 'Voting ended in a tie. Reopen voting to continue.'
                    : 'No votes were cast. Reopen voting to continue.'}
                </p>
                <Button loading={busy} onClick={() => control('reopen')}>
                  Reopen voting
                </Button>
                {session.roundType === 'job' &&
                  session.ballotRetryReason === 'tie' && (
                    <Button
                      loading={busy}
                      onClick={() => control('random_job')}
                    >
                      Choose a random job
                    </Button>
                  )}
              </>
            )}
            {!session.activeBill &&
              session.roundState === 'results' &&
              !session.ballotRetryReason &&
              !session.emptyRevealedBallot &&
              (session.roundType === 'scenario' &&
              session.question &&
              !session.isBillDay &&
              !session.scenarioReceipt ? (
                <Button
                  loading={busy}
                  onClick={() => {
                    if (session.question)
                      void control(
                        `confirm_scenario:${session.question.scenarioId}`,
                      )
                  }}
                >
                  Confirm group decision
                </Button>
              ) : (
                <Button loading={busy} onClick={() => control('next')}>
                  {session.roundType === 'job'
                    ? 'Continue to clothing decision'
                    : session.roundType === 'preparation'
                      ? 'Continue to job board'
                      : session.roundType === 'clothing'
                        ? session.employmentStage === 'interview-result'
                          ? session.interviewHired
                            ? 'Start Day 1'
                            : 'Search open jobs'
                          : 'Show interview result'
                        : session.scenarioReceipt?.endsRun
                          ? 'View group results'
                          : session.currentDay === 30
                            ? 'Finish month'
                            : `Continue to Day ${session.currentDay + 1}`}
                </Button>
              ))}
            {
              <Button
                variant="secondary"
                disabled={busy}
                onClick={() => control('close')}
              >
                End group session
              </Button>
            }
          </div>
        </section>
      </GroupScenarioShell>
    )
  }

  const householdVoteTied = session.ballotRetryReason === 'tie'
  const startBlockedReason =
    session.participantCount === 0
      ? 'At least one participant must join before you can start.'
      : session.readyCount !== session.participantCount
        ? 'Wait for every participant to choose a household and mark themselves ready.'
        : householdVoteTied
          ? 'The household vote is tied. Reopen voting to continue.'
          : null
  const householdVoteTotal = countVotes(session.householdVotes ?? [])

  return (
    <section className="group-page" aria-labelledby="page-heading">
      <div className="group-lobby-grid">
        <aside className="group-lobby-stat" aria-label="Session summary">
          <p className="group-kicker">Group session</p>
          <div className="group-stat">
            <span aria-hidden="true">◎</span>
            <p>
              <strong>{session.participantCount}</strong> participants joined
            </p>
          </div>
          <div className="group-stat">
            <span aria-hidden="true">✓</span>
            <p>
              <strong>{session.readyCount}</strong> ready to begin
            </p>
          </div>
        </aside>
        <div className="group-card group-card--lobby">
          {stale && <GroupConnectionNotice />}
          <span className="group-badge">Host lobby · {session.joinCode}</span>
          <h1 id="page-heading" tabIndex={-1}>
            Bring your group together.
          </h1>
          <p className="group-lead">
            Participants enter this code from Join a Group. Everyone will play
            as the household with the most votes and share its budget.
          </p>
          <div className="group-code">
            <div>
              <span>Session code</span>
              <strong>{session.joinCode}</strong>
            </div>
            <Button variant="text" onClick={copy}>
              {notice === 'Join code copied.' ? 'Code copied' : 'Copy code'}
            </Button>
          </div>
          <span className="sr-only" role="status">
            {notice}
          </span>
          <h2>Participants ({session.participantCount})</h2>
          {!session.participants?.length ? (
            <div className="group-empty">
              <span aria-hidden="true">◎</span>
              <p>Your lobby is open.</p>
              <small>Share the session code to invite participants.</small>
            </div>
          ) : (
            <div
              className="group-roster"
              role="table"
              aria-label="Lobby participants"
            >
              <div className="group-row group-row--head" role="row">
                <span role="columnheader">Participant</span>
                <span role="columnheader">Household</span>
                <span role="columnheader">Status</span>
              </div>
              {session.participants.map((participant) => (
                <div
                  className="group-row"
                  role="row"
                  key={participant.participantId}
                >
                  <strong role="cell">{participant.alias}</strong>
                  <span role="cell">
                    {participant.householdName ?? 'Choosing household'}
                  </span>
                  <span
                    role="cell"
                    className={participant.ready ? 'group-status--ready' : ''}
                  >
                    {participant.ready ? 'Ready' : 'Setting up'}
                  </span>
                </div>
              ))}
            </div>
          )}
          {!!session.householdVotes?.length && (
            <div
              className="group-household-tallies"
              aria-label="Household votes"
            >
              <h2>Household vote</h2>
              {session.householdVotes.map((household) => (
                <p
                  key={household.householdId}
                  className="group-vote-fill"
                  style={voteFill(household.voteCount, householdVoteTotal)}
                >
                  <span>{household.householdName}</span>
                  <strong>
                    {formatVoteTally(household.voteCount, householdVoteTotal)}
                  </strong>
                </p>
              ))}
            </div>
          )}
          {startBlockedReason && <p role="status">{startBlockedReason}</p>}
          {error && <p role="alert">{error}</p>}
          <div className="group-actions group-actions--lobby">
            {householdVoteTied ? (
              <Button loading={busy} onClick={() => control('reopen')}>
                Reopen household voting
              </Button>
            ) : (
              <Button
                disabled={busy || startBlockedReason !== null}
                loading={busy}
                onClick={() => control('start')}
              >
                Start session
              </Button>
            )}
            <Button
              variant="secondary"
              disabled={busy}
              onClick={() => load(false)}
            >
              Refresh session
            </Button>
            <Button variant="text" onClick={() => control('close', true)}>
              Back to home
            </Button>
          </div>
        </div>
        <aside className="group-before" aria-labelledby="before-heading">
          <h2 id="before-heading">Before you begin</h2>
          <ol className="group-steps group-steps--compact">
            <li>
              <strong>Join using code</strong>
            </li>
            <li>
              <strong>Choose a household</strong>
            </li>
            <li>
              <strong>Review and wait for host</strong>
            </li>
          </ol>
          <div className="group-timing">
            <h2>Timed decisions</h2>
            <p>
              <strong>{session.decisionDurationSeconds} seconds</strong> per
              decision.
            </p>
            <small>Outcome reading is not timed.</small>
            <p>
              <strong>
                {session.cacSupportEnabled
                  ? 'With CAC support'
                  : 'Standard mode'}
              </strong>
            </p>
          </div>
        </aside>
      </div>
    </section>
  )
}
const groupResumeKey = 'cac.group.participant-session'

export function JoinPage() {
  const [code, setCode] = useState('')
  const [session, setSession] = useState<GroupSession | null>(null)
  const [resumeId] = useState(() => sessionStorage.getItem(groupResumeKey))
  const [busy, setBusy] = useState(Boolean(resumeId))
  const [error, setError] = useState('')
  const { state: households, retry: retryHouseholds } = useHouseholds(
    undefined,
    session?.versionId,
  )
  const endedByHost = session?.status === 'closed' && session.endedByHost
  useEffect(() => {
    if (!resumeId) return
    let active = true
    void groupSessionService
      .get(resumeId)
      .then((saved) => {
        if (!active) return
        if (
          saved?.sessionId !== resumeId ||
          !saved.participantId ||
          saved.isHost
        )
          throw new Error('Participant membership unavailable')
        if (saved.endedByHost) sessionStorage.removeItem(groupResumeKey)
        setSession(saved)
      })
      .catch(() => {
        if (!active) return
        sessionStorage.removeItem(groupResumeKey)
        setError(
          'Unable to reconnect. Enter your facilitator’s code to try again.',
        )
      })
      .finally(() => {
        if (active) setBusy(false)
      })
    return () => {
      active = false
    }
  }, [resumeId])

  async function join() {
    if (busy) return
    setBusy(true)
    setError('')
    try {
      const joined = await groupSessionService.join(code)
      if (joined?.participantId && !joined.isHost)
        sessionStorage.setItem(groupResumeKey, joined.sessionId)
      setSession(joined)
    } catch (cause) {
      setError(
        cause instanceof Error
          ? cause.message
          : 'Unable to join. Please retry.',
      )
    } finally {
      setBusy(false)
    }
  }
  const sessionId = session?.status === 'open' ? session.sessionId : undefined
  const onEndedByHost = useCallback(() => {
    sessionStorage.removeItem(groupResumeKey)
    setCode('')
  }, [])
  const stale = useGroupPolling(sessionId, busy, setSession, onEndedByHost)
  function applyUpdate(value: GroupSession | null) {
    setSession((current) =>
      current?.sessionId === value?.sessionId && current?.status === 'open'
        ? value
        : current,
    )
  }
  async function vote(choiceId: string) {
    if (!session || busy) return
    setBusy(true)
    setError('')
    try {
      applyUpdate(
        session.ballotRevision
          ? await groupSessionService.submitBallot(
              session.sessionId,
              session.ballotRevision,
              'scenario',
              choiceId,
            )
          : await groupSessionService.vote(session.sessionId, choiceId),
      )
    } catch (cause) {
      setError(
        cause instanceof Error ? cause.message : 'Unable to record your vote.',
      )
    } finally {
      setBusy(false)
    }
  }
  async function voteJob(jobId: string) {
    if (!session || busy) return
    setBusy(true)
    setError('')
    try {
      applyUpdate(
        session.ballotRevision
          ? await groupSessionService.submitBallot(
              session.sessionId,
              session.ballotRevision,
              'job',
              jobId,
            )
          : await groupSessionService.voteJob(session.sessionId, jobId),
      )
    } catch (cause) {
      setError(
        cause instanceof Error
          ? cause.message
          : 'Unable to record your job vote.',
      )
    } finally {
      setBusy(false)
    }
  }
  async function voteEmployment(optionId: string) {
    if (!session || busy) return
    setBusy(true)
    setError('')
    try {
      applyUpdate(
        session.ballotRevision
          ? await groupSessionService.submitBallot(
              session.sessionId,
              session.ballotRevision,
              'employment',
              optionId,
            )
          : await groupSessionService.voteEmployment(
              session.sessionId,
              optionId,
            ),
      )
    } catch (cause) {
      setError(
        cause instanceof Error
          ? cause.message
          : 'Unable to record the employment vote.',
      )
    } finally {
      setBusy(false)
    }
  }
  async function voteBill(choice: BillChoice) {
    if (!session?.activeBill || busy) return
    setBusy(true)
    setError('')
    try {
      applyUpdate(
        await groupSessionService.voteBill(
          session.sessionId,
          session.activeBill.billId,
          session.activeBill.round,
          choice,
        ),
      )
    } catch (cause) {
      setError(
        cause instanceof Error
          ? cause.message
          : 'Unable to record your bill vote.',
      )
    } finally {
      setBusy(false)
    }
  }
  async function updateSetup(householdId: string | null, ready: boolean) {
    if (!session || busy) return
    setBusy(true)
    setError('')
    try {
      applyUpdate(
        session.ballotRevision
          ? await groupSessionService.submitBallot(
              session.sessionId,
              session.ballotRevision,
              'household',
              householdId,
              ready,
            )
          : await groupSessionService.updateSetup(
              session.sessionId,
              householdId,
              ready,
            ),
      )
    } catch (cause) {
      setError(
        cause instanceof Error ? cause.message : 'Unable to save your setup.',
      )
    } finally {
      setBusy(false)
    }
  }

  if (session && !endedByHost) {
    if (session.roundState === 'completed' || session.status === 'closed') {
      return (
        <GroupEnding
          key={session.sessionId}
          session={session}
          onJoinAgain={() => {
            sessionStorage.removeItem(groupResumeKey)
            setSession(null)
            setCode('')
            setError('')
          }}
        />
      )
    }
    if (session.jobIntroPending) {
      return (
        <GroupScenarioShell session={session} role="participant">
          <JobSearchIntro headingId="page-heading" />
          {stale && <GroupConnectionNotice />}
        </GroupScenarioShell>
      )
    }
    if (session.popup) {
      return (
        <GroupScenarioShell session={session} role="participant">
          <section className="group-scenario-content">
            {session.question ? (
              <GroupScenarioRound session={session} />
            ) : (
              <h1 id="page-heading">Day {session.currentDay}</h1>
            )}
          </section>
          <ConsequenceDialog
            key={session.popup.id}
            description={session.popup.description}
          >
            <p role="status">Waiting for the host to continue.</p>
            {stale && <GroupConnectionNotice />}
          </ConsequenceDialog>
        </GroupScenarioShell>
      )
    }
    if (session.roundState !== 'lobby') {
      return (
        <GroupScenarioShell session={session} role="participant">
          <section
            className="group-scenario-content"
            aria-labelledby="page-heading"
          >
            <span className="group-badge">Session {session.joinCode}</span>
            {stale && <GroupConnectionNotice />}
            {
              <>
                <p className="placeholder-label">
                  {session.roundType !== 'scenario'
                    ? 'Before Day 1 · Employment'
                    : `Day ${session.currentDay} of 30`}
                </p>
                {session.activeBill ? (
                  <>
                    <GroupBillBallot
                      bill={session.activeBill}
                      assistance={session.cacAssistanceBalance}
                      currentDay={session.currentDay}
                      acceptingVotes={session.acceptingVotes && !busy && !stale}
                      onVote={(choice) => void voteBill(choice)}
                    />
                  </>
                ) : session.isBillDay ? (
                  <GroupBillResults
                    bills={session.resolvedBills ?? []}
                    session={session}
                  />
                ) : session.roundType !== 'scenario' ? (
                  <GroupEmploymentRound
                    session={session}
                    busy={busy || stale}
                    onJobVote={(jobId) => void voteJob(jobId)}
                    onEmploymentVote={(optionId) =>
                      void voteEmployment(optionId)
                    }
                  />
                ) : (
                  <GroupScenarioRound
                    session={session}
                    onVote={
                      busy || stale
                        ? undefined
                        : (choiceId) => void vote(choiceId)
                    }
                  />
                )}
                {(session.activeBill || !session.isBillDay) && (
                  <GroupBillReceipts
                    bills={session.resolvedBills ?? []}
                    session={session}
                  />
                )}
                {session.roundState === 'voting' && (
                  <p role="status">
                    {session.acceptingVotes
                      ? session.roundType !== 'scenario'
                        ? session.selectedJobId ||
                          session.selectedEmploymentOption
                          ? 'Vote recorded. You can change it until voting ends.'
                          : 'Choose the group’s preferred option.'
                        : (
                              session.activeBill
                                ? session.activeBill.selectedChoice
                                : session.selectedChoiceId
                            )
                          ? 'Vote recorded. You can change it until voting ends.'
                          : 'Choose your preferred option.'
                      : 'Voting is closed. Waiting for the facilitator to reveal the results.'}
                  </p>
                )}
                {session.roundState === 'results' && (
                  <p role="status">
                    {session.ballotRetryReason === 'tie'
                      ? session.roundType === 'job'
                        ? 'The job vote ended in a tie. Waiting for the facilitator to continue.'
                        : 'Voting ended in a tie. Waiting for the facilitator to reopen voting.'
                      : session.ballotRetryReason === 'empty' ||
                          session.emptyRevealedBallot ||
                          session.activeBill?.voteCount === 0
                        ? 'No votes were cast. Waiting for the facilitator to reopen voting.'
                        : session.activeBill
                          ? 'Waiting for your facilitator to confirm the bill decision.'
                          : session.question &&
                              !session.isBillDay &&
                              !session.scenarioReceipt
                            ? 'Waiting for the facilitator to confirm the group decision.'
                            : 'Results are in. Waiting for the facilitator to continue.'}
                  </p>
                )}
                <GroupScenarioFacts session={session} />
              </>
            }
            {error && <p role="alert">{error}</p>}
          </section>
        </GroupScenarioShell>
      )
    }
    if (!session.ready) {
      return (
        <section className="group-page" aria-labelledby="page-heading">
          <div className="group-card group-card--household">
            {stale && <GroupConnectionNotice />}
            <span className="group-badge">Group mode · {session.joinCode}</span>
            <h1 id="page-heading">Vote for a household</h1>
            <p className="group-lead">
              You’re voting for the household everyone will play as. The group
              will share the budget of the household with the most votes.
            </p>
            {households.status === 'loading' && <p>Loading households…</p>}
            {households.status === 'error' && (
              <div>
                <p role="alert">{households.message}</p>
                <Button variant="secondary" onClick={retryHouseholds}>
                  Retry loading households
                </Button>
              </div>
            )}
            {households.status === 'empty' && (
              <p>No households have been published yet.</p>
            )}
            {households.status === 'ready' && (
              <HouseholdCarousel
                personas={households.households.personas}
                selectedId={session.householdId}
                onSelect={(id) => void updateSetup(id, false)}
              />
            )}
            {error && <p role="alert">{error}</p>}
            <div className="group-actions">
              <Button
                loading={busy}
                disabled={!session.householdId}
                onClick={() => void updateSetup(session.householdId, true)}
              >
                Confirm household vote and mark ready
              </Button>
            </div>
          </div>
        </section>
      )
    }
    return (
      <section className="group-page" aria-labelledby="page-heading">
        <div className="group-confirmation-grid">
          <aside className="group-confirmation-side">
            <p className="group-kicker">Your group</p>
            <h2>{session.joinCode}</h2>
          </aside>
          <div className="group-card group-card--confirmation" role="status">
            {stale && <GroupConnectionNotice />}
            <span
              className="group-emblem group-emblem--ready"
              aria-hidden="true"
            >
              ✓
            </span>
            <p className="group-kicker">Session joined</p>
            <h1 id="page-heading" tabIndex={-1}>
              You’re in. Take a breath.
            </h1>
            <p className="group-lead">
              {session.ballotRetryReason === 'tie'
                ? 'The household vote is tied. Waiting for your facilitator to reopen voting.'
                : 'Waiting for your facilitator to continue the group session.'}
            </p>
            <p>
              You voted for <strong>{session.householdName}</strong>. The
              household with the most votes will be revealed when the
              facilitator starts. Everyone will play as that household and share
              its budget.
            </p>
            <div className="group-joined-details">
              <p>
                <span>Session code</span>
                <strong>{session.joinCode}</strong>
              </p>
              <p>
                <span>Decision time</span>
                <strong>{session.decisionDurationSeconds} seconds</strong>
              </p>
            </div>
            <ButtonLink to={paths.home} variant="text">
              Back to home
            </ButtonLink>
            <Button
              variant="text"
              onClick={() => void updateSetup(session.householdId, false)}
            >
              Review or change household
            </Button>
          </div>
          <aside className="group-confirmation-side">
            <h2>A little time to settle in.</h2>
            <p>
              There’s no single right answer. Make space for your household’s
              needs, then reflect on the trade-offs.
            </p>
          </aside>
        </div>
      </section>
    )
  }

  return (
    <section className="group-page" aria-labelledby="page-heading">
      <div className="group-entry-grid">
        <div className="group-card group-card--join">
          <span className="group-emblem" aria-hidden="true">
            ✦
          </span>
          <p className="group-kicker">Join a group</p>
          <h1 id="page-heading" tabIndex={-1}>
            Play with a group!
          </h1>
          {endedByHost && (
            <p role="status">Your facilitator ended the group session.</p>
          )}
          <p className="group-lead">
            Enter your facilitator’s code to vote for the group’s household.
            Your facilitator sets CAC support.
          </p>
          <form
            className="group-form"
            onSubmit={(event) => {
              event.preventDefault()
              void join()
            }}
          >
            <TextField
              label="Session code"
              hint="Enter the session code shown by your facilitator."
              value={code}
              required
              maxLength={12}
              placeholder="Enter CAC code"
              autoCapitalize="characters"
              autoComplete="off"
              spellCheck={false}
              aria-invalid={error ? true : undefined}
              aria-describedby={error ? 'group-join-error' : undefined}
              onChange={(event) => setCode(event.target.value.toUpperCase())}
            />
            {error && (
              <p
                id="group-join-error"
                className="group-form-alert"
                role="alert"
              >
                {error}
              </p>
            )}
            <Button
              type="submit"
              loading={busy}
              disabled={!code.trim()}
              fullWidth
            >
              Join session →
            </Button>
          </form>
          <div className="group-actions">
            <ButtonLink to={paths.home} variant="text">
              Back to home
            </ButtonLink>
          </div>
        </div>
        <aside
          className="group-entry-side"
          aria-labelledby="join-before-heading"
        >
          <h2 id="join-before-heading">Before you begin</h2>
          <ol className="group-steps">
            <li>
              <strong>Use the code shared by your facilitator.</strong>
            </li>
            <li>
              <strong>Vote for the household the group will play.</strong>
            </li>
            <li>
              <strong>
                Your facilitator guides the group after each outcome.
              </strong>
            </li>
          </ol>
        </aside>
      </div>
    </section>
  )
}
