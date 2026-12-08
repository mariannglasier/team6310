import type { CmsPopupEvent } from '../../../services/cms'
import { Button } from '../../../components/ui/Button'

export function PopupLinks({
  events,
  onOpen,
}: {
  events: CmsPopupEvent[]
  onOpen?: (id: string) => void
}) {
  if (!onOpen || !events.length) return null

  if (events.length > 1) {
    return (
      <details className="cms-popup-links">
        <summary
          className="cms-choice-popup"
          aria-label={`${events.length} connected popups`}
        >
          {events.length}
        </summary>
        <div className="cms-popup-options">
          {events.map((event) => {
            const description = Array.from(
              event.description?.trim() || 'No description',
            )
            const preview = description.slice(0, 20).join('').trimEnd()
            return (
              <button
                key={event.popup_event_id}
                type="button"
                title={event.description || undefined}
                onClick={(click) => {
                  click.currentTarget
                    .closest('details')
                    ?.removeAttribute('open')
                  onOpen(event.popup_event_id)
                }}
              >
                {preview}
                {description.length > 20 ? '...' : ''}
              </button>
            )
          })}
        </div>
      </details>
    )
  }

  const [popup] = events
  const days = popup.delay_in_days
  const hint = `${popup.visible ? 'Popup appears' : 'Hidden popup triggers'} after ${days} ${days === 1 ? 'day' : 'days'}`
  return (
    <Button
      variant="text"
      inspection
      className="cms-choice-popup"
      title={hint}
      aria-label={`${hint}. Open popup event`}
      onClick={() => onOpen(popup.popup_event_id)}
    >
      <svg
        aria-hidden="true"
        viewBox="0 0 24 24"
        width="20"
        height="20"
        fill="none"
        stroke="currentColor"
        strokeWidth="1.8"
        strokeLinejoin="round"
      >
        <path d="M5.5 4h13A2.5 2.5 0 0 1 21 6.5v8a2.5 2.5 0 0 1-2.5 2.5H12l-5 4v-4H5.5A2.5 2.5 0 0 1 3 14.5v-8A2.5 2.5 0 0 1 5.5 4Z" />
      </svg>
    </Button>
  )
}
