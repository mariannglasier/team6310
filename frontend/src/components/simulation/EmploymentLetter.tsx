export function EmploymentLetter({
  kind,
  job,
  persona,
  day,
  weeklyPay,
}: {
  kind: 'invitation' | 'rejection' | 'offer'
  job?: string
  persona?: string | null
  day?: number
  weeklyPay?: string
}) {
  const address = (name: string) => name.toLowerCase().replace(/[^a-z0-9]/g, '')
  const position = job ?? 'the position'
  const subject = {
    invitation: 'Interview invitation',
    rejection: 'Interview follow-up',
    offer: 'Job offer',
  }[kind]
  const sender = job ? address(job) : ''
  const recipient = persona ? address(persona) : ''
  return (
    <aside className="employment-letter" aria-label={subject}>
      <div className="employment-letter__toolbar">
        <svg
          aria-hidden="true"
          viewBox="0 0 24 24"
          width="18"
          height="18"
          fill="none"
          stroke="currentColor"
          strokeWidth="1.5"
        >
          <rect x="3" y="5" width="18" height="14" rx="2" />
          <path d="m4 7 8 6 8-6" />
        </svg>
        <span>Mail</span>
        <span className="employment-letter__window-controls" aria-hidden="true">
          <i />
          <i />
          <i />
        </span>
      </div>
      <header className="employment-letter__header">
        <h3>{subject}</h3>
        <dl>
          {sender && (
            <div>
              <dt>From</dt>
              <dd>jobs@{sender}.com</dd>
            </div>
          )}
          {recipient && (
            <div>
              <dt>To</dt>
              <dd>{recipient}@email.com</dd>
            </div>
          )}
        </dl>
      </header>
      <div className="employment-letter__body">
        <p>Hello{persona ? ' ' + persona : ''},</p>
        {kind === 'invitation' && (
          <p>
            Thank you for applying for {position}. We would like to invite you
            to an in-person interview{day === undefined ? '' : ` on Day ${day}`}
            . We look forward to meeting you.
          </p>
        )}
        {kind === 'rejection' && (
          <p>
            Thank you for taking the time to interview for {position}. We
            appreciated meeting you. We are unable to offer you the position and
            wish you well in your search.
          </p>
        )}
        {kind === 'offer' && (
          <p>
            Congratulations! We are pleased to offer you{' '}
            {job ? 'the ' + job + ' job' : 'the position'}
            {weeklyPay ? ' at ' + weeklyPay + ' per week' : ''}. We look forward
            to welcoming you to the team.
          </p>
        )}
        <p>Hiring team</p>
      </div>
    </aside>
  )
}
