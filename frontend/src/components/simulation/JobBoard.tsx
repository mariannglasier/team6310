import { useState, type CSSProperties } from 'react'
import { Button } from '../ui/Button'
import { formatUsd } from '../../lib/money'
import { cacPreparationLabel } from '../../lib/gameplayText'
import { EmpowermentCenterDescription } from './EmpowermentCenterDescription'
import type { WalkthroughJob } from '../../state/employmentWalkthrough'
import './employment.css'

export function JobBoard({
  jobs,
  eligibleIds,
  reapplying,
  onApply,
  onPrepare,
}: {
  jobs: readonly WalkthroughJob[]
  eligibleIds: readonly string[]
  reapplying: boolean
  onApply: (id: string) => void
  onPrepare?: () => void
}) {
  const [selected, select] = useState<string | null>(null)
  return (
    <>
      <p>
        {reapplying
          ? 'Choose another job you qualify for.'
          : 'Your household is looking for work. Review the hours, pay, and requirements, then choose a job to apply for.'}
      </p>
      {onPrepare && (
        <section
          className="employment-preparation"
          aria-label="Build skills with CAC"
        >
          <Button variant="secondary" onClick={onPrepare}>
            {cacPreparationLabel}
          </Button>
          <EmpowermentCenterDescription />
        </section>
      )}
      <div
        className="employment-board"
        role="group"
        aria-label="Available jobs"
      >
        <div className="employment-board__postings">
          {jobs.map(({ job }) => {
            const eligible = eligibleIds.includes(job.id)
            return (
              <JobPosting
                key={job.id}
                title={job.title}
                description={job.description}
                hoursPerWeek={job.hoursPerWeek}
                weeklyPay={formatUsd(job.weeklyGrossIncome)}
                needsEnglishSkills={job.needsEnglishSkills}
                needsComputerSkills={job.needsComputerSkills}
                eligible={eligible}
                selected={selected === job.id}
                status={
                  selected === job.id
                    ? 'Selected'
                    : eligible
                      ? 'Now hiring'
                      : reapplying
                        ? 'Unavailable for this application'
                        : 'Qualifications not met'
                }
                onChoose={() => {
                  select(job.id)
                  onApply(job.id)
                }}
              />
            )
          })}
        </div>
      </div>
      {eligibleIds.length === 0 && (
        <p role="alert">
          No eligible jobs are available for this step. Check the household’s
          skills and job requirements.
        </p>
      )}
    </>
  )
}

export function JobPosting({
  title,
  description,
  hoursPerWeek,
  weeklyPay,
  needsEnglishSkills,
  needsComputerSkills,
  eligible,
  selected,
  status,
  onChoose,
  resultStyle,
}: {
  title: string
  description?: string | null
  hoursPerWeek: number
  weeklyPay: string
  needsEnglishSkills?: boolean | null
  needsComputerSkills?: boolean | null
  eligible: boolean
  selected: boolean
  status: string
  resultStyle?: CSSProperties
  onChoose?: () => void
}) {
  return (
    <button
      type="button"
      aria-label={`Choose ${title}`}
      aria-description={[status, description].filter(Boolean).join('. ')}
      title={description ?? undefined}
      aria-pressed={selected}
      disabled={!eligible || !onChoose}
      onClick={onChoose}
      style={resultStyle}
      className={`employment-posting${resultStyle ? ' group-vote-fill' : ''}${eligible ? '' : ' is-locked'}`}
    >
      <span className="employment-posting__pin" aria-hidden="true" />
      <span className="employment-posting__status">{status}</span>
      <strong className="employment-posting__title">{title}</strong>
      <strong className="employment-posting__income">{weeklyPay} / week</strong>
      <span>{hoursPerWeek} hours per week</span>
      {description && (
        <span className="employment-posting__description">{description}</span>
      )}
      {(needsEnglishSkills || needsComputerSkills) && (
        <span>
          {[
            needsEnglishSkills && 'English skills required',
            needsComputerSkills && 'Computer skills required',
          ]
            .filter(Boolean)
            .join(' · ')}
        </span>
      )}
    </button>
  )
}
