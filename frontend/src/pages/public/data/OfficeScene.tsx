import type { CSSProperties } from 'react'
import { OfficeDesk } from './OfficeDesk'
import type { ResolvedHotspot } from './sceneHotspots'

function Clipboard() {
  return (
    <svg viewBox="0 0 40 50" aria-hidden="true">
      <rect
        x="4"
        y="6"
        width="32"
        height="42"
        rx="3"
        fill="#fff"
        stroke="currentColor"
        strokeWidth="2.5"
      />
      <rect
        x="13"
        y="2"
        width="14"
        height="8"
        rx="2"
        fill="#fff"
        stroke="currentColor"
        strokeWidth="2.5"
      />
      <path
        d="M10 18h20M10 24h20M10 30h20M10 36h12"
        stroke="currentColor"
        strokeWidth="2.5"
        strokeLinecap="round"
      />
    </svg>
  )
}

export function OfficeScene({
  hotspots,
  reviewed,
  onOpen,
  registerButton,
}: {
  hotspots: readonly ResolvedHotspot[]
  reviewed: ReadonlySet<string>
  onOpen: (id: string) => void
  registerButton: (id: string, node: HTMLButtonElement | null) => void
}) {
  const done = hotspots.filter((hotspot) => reviewed.has(hotspot.id)).length
  // Cap the list at three rows so long labels like "Empowerment center"
  // stay inside the monitor bezel.
  const columns = Math.min(
    5,
    Math.max(3, Math.ceil(hotspots.length / 3) || 3),
  )
  const complete = hotspots.length > 0 && done === hotspots.length

  return (
    <div className="office">
      <div className="office-monitor">
        <div className="office-monitor__bezel">
          <div className="office-monitor__screen">
            <div className="office-browser-bar" aria-hidden="true">
              <span className="office-browser-bar__dot" />
              <span className="office-browser-bar__dot" />
              <span className="office-browser-bar__dot" />
              <span className="office-browser-bar__address" />
            </div>
            <div className="office-todo__header">
              <h3 className="office-todo__title" id="office-todo-title">
                To-do list
              </h3>
              {hotspots.length > 0 && (
                <p className="office-todo__count">
                  {complete
                    ? `All ${done} done!`
                    : `${done} of ${hotspots.length} done`}
                </p>
              )}
            </div>
            <ul
              className="office-todo__list"
              aria-labelledby="office-todo-title"
              data-columns={columns}
              style={{ '--columns': columns } as CSSProperties}
            >
              {hotspots.map((hotspot) => {
                const isReviewed = reviewed.has(hotspot.id)
                const kindLabel =
                  hotspot.kind === 'cac' ? 'CAC outcome' : 'community statistic'
                return (
                  <li key={hotspot.id}>
                    <button
                      ref={(node) => registerButton(hotspot.id, node)}
                      type="button"
                      className="office-doc"
                      data-kind={hotspot.kind}
                      data-reviewed={isReviewed ? 'true' : 'false'}
                      aria-label={`${hotspot.objectLabel}, ${kindLabel}${isReviewed ? ', reviewed' : ''}`}
                      onClick={() => onOpen(hotspot.id)}
                    >
                      <span className="office-doc__icon">
                        <Clipboard />
                        <span className="office-doc__mark" aria-hidden="true">
                          {isReviewed
                            ? '✓'
                            : hotspot.kind === 'cac'
                              ? 'CAC'
                              : ''}
                        </span>
                      </span>
                      <span className="office-doc__label" aria-hidden="true">
                        {hotspot.objectLabel}
                      </span>
                    </button>
                  </li>
                )
              })}
            </ul>
          </div>
        </div>
        <div className="office-monitor__chin" aria-hidden="true">
          <span />
        </div>
        <div className="office-monitor__neck" aria-hidden="true" />
        <div className="office-monitor__base" aria-hidden="true" />
      </div>
      <OfficeDesk complete={complete} />
    </div>
  )
}
