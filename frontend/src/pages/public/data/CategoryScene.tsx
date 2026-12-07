import {
  useEffect,
  useId,
  useRef,
  useState,
  type KeyboardEvent as ReactKeyboardEvent,
} from 'react'
import type { CategoryContent } from './dataExplorerContent'
import type { CacFactsState } from './useCacFacts'
import type { LiveStatisticsState } from './useExplorerStatistics'
import { CategoryIllustration } from './CategoryScenes'
import { FoodCart } from './FoodCart'
import { OfficeScene } from './OfficeScene'
import { SceneBackdrop } from './SceneBackdrops'
import {
  openedCount,
  resolveHotspots,
  type PopupColumn,
  type ResolvedHotspot,
} from './sceneHotspots'

function columnText(column: PopupColumn) {
  return (
    <>
      <p className="stat-popup__value">{column.value}</p>
      {column.period ? (
        <p className="stat-popup__period">{column.period}</p>
      ) : null}
      <p>{column.detail}</p>
      <p className="stat-popup__meta">
        Source:{' '}
        <a href={column.sourceUrl} target="_blank" rel="noopener noreferrer">
          {column.sourceName}
          <span className="explorer-sr"> (opens in a new tab)</span>
        </a>
        <span> — {column.sourceTitle}</span>
      </p>
    </>
  )
}

function StatisticPopup({
  hotspot,
  confirmLabel,
  onConfirm,
  onDismiss,
}: {
  hotspot: ResolvedHotspot
  confirmLabel: string
  onConfirm: () => void
  onDismiss: () => void
}) {
  const titleId = useId()
  const confirmRef = useRef<HTMLButtonElement>(null)
  const dialogRef = useRef<HTMLDivElement>(null)
  const split = hotspot.places.length > 1

  useEffect(() => {
    confirmRef.current?.focus()
  }, [])

  function onKeyDown(event: ReactKeyboardEvent<HTMLDivElement>) {
    if (event.key === 'Escape') {
      event.preventDefault()
      onDismiss()
      return
    }
    if (event.key !== 'Tab') return
    const dialog = dialogRef.current
    if (!dialog) return
    const items = [
      ...dialog.querySelectorAll<HTMLElement>('button, a[href]'),
    ].filter((item) => !item.hasAttribute('disabled'))
    if (items.length === 0) return
    const first = items[0]
    const last = items[items.length - 1]
    if (event.shiftKey && document.activeElement === first) {
      event.preventDefault()
      last.focus()
    } else if (!event.shiftKey && document.activeElement === last) {
      event.preventDefault()
      first.focus()
    }
  }

  return (
    <div
      className="stat-popup"
      onMouseDown={(event) => {
        if (event.target === event.currentTarget) onDismiss()
      }}
    >
      <div
        ref={dialogRef}
        className="stat-popup__card"
        role="dialog"
        aria-modal="true"
        aria-labelledby={titleId}
        onKeyDown={onKeyDown}
      >
        <h2 id={titleId} className="stat-popup__title">
          {hotspot.title}
        </h2>
        {hotspot.caption ? (
          <p className="stat-popup__caption">{hotspot.caption}</p>
        ) : null}
        <div
          className={
            split ? 'stat-popup__columns' : 'stat-popup__columns is-single'
          }
          data-count={hotspot.places.length}
        >
          {hotspot.places.map((column) => (
            <section key={column.label} aria-label={column.label}>
              <h3>{column.label}</h3>
              {columnText(column)}
            </section>
          ))}
        </div>
        <div className="stat-popup__actions">
          <button
            ref={confirmRef}
            type="button"
            className="ui-button ui-button--primary"
            onClick={onConfirm}
          >
            {confirmLabel}
          </button>
          <button
            type="button"
            className="ui-button ui-button--secondary"
            onClick={onDismiss}
          >
            Close
          </button>
        </div>
      </div>
    </div>
  )
}

export function CategoryScene({
  category,
  live,
  onRetryLive,
  cac,
  onRetryCac,
  reviewed,
  onReview,
}: {
  category: CategoryContent
  live: LiveStatisticsState
  onRetryLive: () => void
  cac: CacFactsState
  onRetryCac: () => void
  reviewed: ReadonlySet<string>
  onReview: (id: string) => void
}) {
  const [openId, setOpenId] = useState<{
    category: CategoryContent['id']
    id: string
  } | null>(null)
  const [landingId, setLandingId] = useState<string | null>(null)
  const buttonRefs = useRef<Record<string, HTMLButtonElement | null>>({})
  const statistics = live.status === 'ready' ? live.statistics : []
  const facts = cac.status === 'ready' ? cac.facts : []
  const hotspots = resolveHotspots(category.id, statistics, facts)
  const opened = openedCount(hotspots, reviewed)
  const open =
    openId?.category === category.id
      ? (hotspots.find((hotspot) => hotspot.id === openId.id) ?? null)
      : null
  const confirmLabel = category.id === 'food' ? 'Add to cart' : 'Done'
  const waiting = live.status === 'loading' || cac.status === 'loading'
  const showEmpty =
    !waiting &&
    live.status !== 'error' &&
    cac.status !== 'error' &&
    hotspots.length === 0

  function close(review: boolean) {
    if (review && open) {
      if (category.id === 'food' && !reviewed.has(open.id)) {
        setLandingId(open.id)
      }
      onReview(open.id)
    }
    const returnId = open?.id
    setOpenId(null)
    if (returnId) buttonRefs.current[returnId]?.focus()
  }

  return (
    <div className="scene-panel">
      <header className="scene-intro">
        <div className="scene-intro__copy">
          <h2 className="scene-headline" id="explorer-heading">
            {category.heading}
          </h2>
          <p className="explorer-description" id="explorer-description">
            {category.description}
          </p>
        </div>
        <div className="scene-key" aria-label="Marker key">
          <p className="scene-key__line">
            <span
              className="scene-key__mark scene-key__mark--community"
              aria-hidden="true"
            />
            <span>
              <span className="explorer-sr">Blue marks a </span>
              Community
            </span>
          </p>
          <p className="scene-key__line">
            <span
              className="scene-key__mark scene-key__mark--cac"
              aria-hidden="true"
            />
            <span>
              <span className="explorer-sr">Red marks </span>
              CAC impact
            </span>
          </p>
        </div>
      </header>
      {live.status === 'error' && (
        <div className="scene-alert" role="alert">
          <p>Live statistics could not be loaded right now.</p>
          <button
            type="button"
            className="ui-button ui-button--secondary"
            onClick={onRetryLive}
          >
            Retry
          </button>
        </div>
      )}
      {cac.status === 'error' && (
        <div className="scene-alert" role="alert">
          <p>CAC outcomes could not be loaded right now.</p>
          <button
            type="button"
            className="ui-button ui-button--secondary"
            onClick={onRetryCac}
          >
            Retry
          </button>
        </div>
      )}
      {waiting && (
        <p className="scene-status" role="status">
          Loading the latest figures…
        </p>
      )}
      {showEmpty && (
        <p className="scene-status" role="status">
          No published figures are available for this topic yet.
        </p>
      )}
      <div className="scene-card">
        {category.id === 'employment' ? (
          <div className="scene-frame scene-frame--office">
            <SceneBackdrop category="employment" />
            <OfficeScene
              hotspots={hotspots}
              reviewed={reviewed}
              onOpen={(id) => setOpenId({ category: category.id, id })}
              registerButton={(id, node) => {
                buttonRefs.current[id] = node
              }}
            />
          </div>
        ) : (
          <div className="scene-frame">
            <SceneBackdrop category={category.id} />
            <CategoryIllustration
              category={category.id}
              hotspots={hotspots}
              opened={opened}
            />
            {category.id === 'food' && (
              <FoodCart
                hotspots={hotspots}
                reviewed={reviewed}
                landingId={landingId}
                onLanded={() => setLandingId(null)}
              />
            )}
            {hotspots.map((hotspot) => {
              const isReviewed = reviewed.has(hotspot.id)
              const kindLabel =
                hotspot.kind === 'cac' ? 'CAC outcome' : 'community statistic'
              return (
                <button
                  key={hotspot.id}
                  ref={(node) => {
                    buttonRefs.current[hotspot.id] = node
                  }}
                  type="button"
                  className="hotspot"
                  style={{ left: `${hotspot.x}%`, top: `${hotspot.y}%` }}
                  data-kind={hotspot.kind}
                  data-reviewed={isReviewed ? 'true' : 'false'}
                  aria-label={`${hotspot.objectLabel}, ${kindLabel}${isReviewed ? ', reviewed' : ''}`}
                  onClick={() =>
                    setOpenId({ category: category.id, id: hotspot.id })
                  }
                >
                  <span className="hotspot__glyph" aria-hidden="true">
                    {isReviewed ? '✓' : hotspot.kind === 'cac' ? 'CAC' : ''}
                  </span>
                </button>
              )
            })}
          </div>
        )}
        {category.id === 'finances' && (
          <div
            className="scene-meter"
            role="meter"
            aria-label="Money jar"
            aria-valuemin={0}
            aria-valuemax={hotspots.length}
            aria-valuenow={opened}
            aria-valuetext={`${opened} of ${hotspots.length} selected`}
            data-full={
              hotspots.length > 0 && opened === hotspots.length
                ? 'true'
                : 'false'
            }
          />
        )}
      </div>
      {open && (
        <StatisticPopup
          hotspot={open}
          confirmLabel={confirmLabel}
          onConfirm={() => close(true)}
          onDismiss={() => close(false)}
        />
      )}
    </div>
  )
}
