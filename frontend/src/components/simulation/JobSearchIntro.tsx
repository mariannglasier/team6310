import { Button } from '../ui/Button'
import './employment.css'

export function JobSearchIntro({
  onContinue,
  busy = false,
  headingId,
}: {
  onContinue?: () => void
  busy?: boolean
  headingId?: string
}) {
  return (
    <div className="employment-intro">
      <h2 id={headingId}>It's time to start your job search!</h2>
      {onContinue ? (
        <Button loading={busy} onClick={onContinue}>
          See who's hiring
        </Button>
      ) : (
        <p role="status">Waiting for the facilitator to continue.</p>
      )}
    </div>
  )
}
