import './employment.css'

export function ScenarioLoading({
  message = 'Loading…',
}: {
  message?: string
}) {
  return (
    <p className="scenario-loading scenario-loading--pending" role="status">
      {message}
    </p>
  )
}
