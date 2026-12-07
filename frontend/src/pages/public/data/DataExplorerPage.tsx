import { useRef, useState, type KeyboardEvent } from 'react'
import { PageSection } from '../../../components/ui/PageSection'
import { CategoryScene } from './CategoryScene'
import type { CategoryId } from './dataExplorerContent'
import { useCacFacts } from './useCacFacts'
import { useExplorerCategories } from './useExplorerCategories'
import { useExplorerStatistics } from './useExplorerStatistics'
import { ExplorerIcon } from './ExplorerIcon'
import './DataExplorer.css'

export function DataExplorerPage() {
  const categories = useExplorerCategories()
  const [activeId, setActiveId] = useState<CategoryId>('housing')
  const [reviewed, setReviewed] = useState<ReadonlySet<string>>(() => new Set())
  const { state: live, retry: retryLive } = useExplorerStatistics(activeId)
  const { state: cac, retry: retryCac } = useCacFacts()
  const tabRefs = useRef<Partial<Record<CategoryId, HTMLButtonElement | null>>>(
    {},
  )

  const activeIndex = categories.findIndex(
    (category) => category.id === activeId,
  )
  const active = categories[activeIndex]
  const next = categories[activeIndex + 1] ?? categories[0]
  const lastTopic = activeIndex === categories.length - 1

  function onTabKeyDown(
    event: KeyboardEvent<HTMLButtonElement>,
    index: number,
  ) {
    const last = categories.length - 1
    const target =
      event.key === 'ArrowRight'
        ? (index + 1) % categories.length
        : event.key === 'ArrowLeft'
          ? (index - 1 + categories.length) % categories.length
          : event.key === 'Home'
            ? 0
            : event.key === 'End'
              ? last
              : null
    if (target === null) return
    event.preventDefault()
    const nextId = categories[target].id
    setActiveId(nextId)
    tabRefs.current[nextId]?.focus()
  }

  function goToNext() {
    setActiveId(next.id)
    tabRefs.current[next.id]?.focus()
  }

  return (
    <div className="data-explorer">
      <PageSection title="Explore our community" eyebrow="Explore data" />
      <div
        className="topic-path"
        role="tablist"
        aria-label="Topics"
        aria-orientation="horizontal"
      >
        <div className="topic-path__track" aria-hidden="true" />
        {categories.map((category, index) => (
          <button
            key={category.id}
            ref={(node) => {
              tabRefs.current[category.id] = node
            }}
            type="button"
            role="tab"
            id={`explorer-tab-${category.id}`}
            className="topic-stop"
            aria-selected={category.id === activeId}
            aria-controls="explorer-panel"
            tabIndex={category.id === activeId ? 0 : -1}
            onClick={() => setActiveId(category.id)}
            onKeyDown={(event) => onTabKeyDown(event, index)}
          >
            <span className="topic-stop__medallion">
              <ExplorerIcon kind={category.id} size={26} />
            </span>
            <span className="topic-stop__label">{category.label}</span>
          </button>
        ))}
      </div>
      <div
        className="explorer-panel"
        role="tabpanel"
        id="explorer-panel"
        aria-labelledby={`explorer-tab-${activeId}`}
        aria-describedby="explorer-description"
      >
        <CategoryScene
          category={active}
          live={live}
          onRetryLive={retryLive}
          cac={cac}
          onRetryCac={retryCac}
          reviewed={reviewed}
          onReview={(id) =>
            setReviewed((current) =>
              current.has(id) ? current : new Set(current).add(id),
            )
          }
        />
      </div>
      <button
        type="button"
        className="ui-button ui-button--primary topic-next"
        onClick={goToNext}
      >
        {lastTopic ? `Back to ${next.label}` : `Next: ${next.label}`}
        <ExplorerIcon kind="arrow" size={18} />
      </button>
    </div>
  )
}
