import { useEffect, useRef, useState, type KeyboardEvent } from 'react'
import { formatUsd } from '../../lib/money'
import type { Persona } from '../../types/domain'
import { avatarTone } from './avatars'
import { householdProfile } from './householdText'
import { PersonaAvatar } from './PersonaAvatar'
import './household.css'

type Position = 'center' | 'previous' | 'next' | 'hidden'

function positionOf(index: number, active: number, total: number): Position {
  const offset = (index - active + total) % total
  if (offset === 0) return 'center'
  if (offset === 1) return 'next'
  if (offset === total - 1) return 'previous'
  return 'hidden'
}

// Temporary UI selection only: choosing a household changes no finances and
// creates no run. No household is selected by default.
export function HouseholdCarousel({
  personas,
  selectedId,
  onSelect,
}: {
  personas: readonly Persona[]
  selectedId: string | null
  onSelect: (personaId: string) => void
}) {
  const total = personas.length
  const [active, setActive] = useState(() =>
    Math.max(
      0,
      personas.findIndex((persona) => persona.id === selectedId),
    ),
  )
  const radios = useRef<(HTMLButtonElement | null)[]>([])
  const refocus = useRef(false)
  const touchStart = useRef<number | null>(null)

  useEffect(() => {
    // A moved slide disables the previously focused radio; keep keyboard focus.
    if (refocus.current) {
      refocus.current = false
      radios.current[active]?.focus()
    }
  }, [active])

  if (total === 0) return <p>No approved households are available yet.</p>
  const show = (index: number) => setActive((index + total) % total)

  function onKeyDown(event: KeyboardEvent<HTMLFieldSetElement>) {
    if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return
    event.preventDefault()
    refocus.current = event.target instanceof HTMLButtonElement
    show(active + (event.key === 'ArrowRight' ? 1 : -1))
  }

  return (
    <fieldset
      className="household-carousel"
      aria-roledescription="carousel"
      onKeyDown={onKeyDown}
      onTouchStart={(event) => {
        touchStart.current = event.touches[0]?.clientX ?? null
      }}
      onTouchEnd={(event) => {
        const start = touchStart.current
        touchStart.current = null
        const end = event.changedTouches[0]?.clientX
        if (start === null || end === undefined || Math.abs(end - start) < 48)
          return
        show(active + (end < start ? 1 : -1))
      }}
    >
      <legend className="sr-only">Choose a household</legend>
      <div className="household-carousel__viewport">
        <div className="household-carousel__track">
          {personas.map((persona, index) => {
            const position = positionOf(index, active, total)
            const selected = selectedId === persona.id
            const { age, housing, household, circumstance } = householdProfile(
              persona.name,
              persona.description,
            )
            return (
              <div
                key={persona.id}
                className={`household-carousel__slide is-${position}`}
                role="group"
                aria-roledescription="slide"
                aria-label={`${index + 1} of ${total}: ${persona.name}`}
                aria-hidden={position === 'center' ? undefined : true}
              >
                <button
                  type="button"
                  aria-pressed={selected}
                  aria-label={`Choose ${persona.name}`}
                  tabIndex={position === 'center' ? 0 : -1}
                  ref={(node) => {
                    radios.current[index] = node
                  }}
                  className={`household-card${selected ? ' is-selected' : ''}`}
                  onClick={(event) => {
                    if (position !== 'center') {
                      event.preventDefault()
                      show(index)
                    } else onSelect(persona.id)
                  }}
                >
                  <span
                    className="household-photo"
                    style={{
                      backgroundColor: persona.tone ?? avatarTone(persona.name),
                    }}
                  >
                    <PersonaAvatar
                      name={persona.name}
                      imagePath={persona.imagePath}
                    />
                  </span>
                  <span className="household-card__content">
                    <strong className="household-name">{persona.name}</strong>
                    {age && (
                      <span className="household-detail">
                        <b>Age:</b> {age}
                      </span>
                    )}
                    {(housing || persona.monthlyRent !== undefined) && (
                      <span className="household-detail">
                        <b>Housing:</b> {housing}
                        {persona.monthlyRent !== undefined &&
                          (housing
                            ? ` (${formatUsd(persona.monthlyRent)}/month)`
                            : `${formatUsd(persona.monthlyRent)}/month`)}
                      </span>
                    )}
                    {household && (
                      <span className="household-detail">
                        <b>Household:</b> {household}
                      </span>
                    )}
                    <span className="household-detail">
                      <b>Starting balance:</b>{' '}
                      {formatUsd(persona.startingBalance)}
                    </span>
                    {circumstance && (
                      <span className="household-bio">
                        <b>Circumstance:</b> {circumstance}
                      </span>
                    )}
                    <span className="household-choice">
                      {selected && (
                        <svg
                          className="household-choice__check"
                          aria-hidden="true"
                          viewBox="0 0 20 20"
                        >
                          <path d="m4 10 4 4 8-8" />
                        </svg>
                      )}
                      {selected ? 'Selected' : 'Choose this household'}
                    </span>
                  </span>
                </button>
              </div>
            )
          })}
        </div>
      </div>
      <div className="household-carousel__controls">
        <button
          type="button"
          className="household-carousel__arrow household-carousel__arrow--previous"
          onClick={() => show(active - 1)}
          aria-label="Show previous household"
        >
          <span aria-hidden="true">‹</span>
        </button>
        <div className="household-carousel__dots">
          {personas.map((persona, index) => (
            <button
              key={persona.id}
              type="button"
              className={`household-carousel__dot${index === active ? ' is-active' : ''}`}
              onClick={() => show(index)}
              aria-label={`Show ${persona.name}`}
              aria-current={index === active ? 'true' : undefined}
            />
          ))}
        </div>
        <button
          type="button"
          className="household-carousel__arrow household-carousel__arrow--next"
          onClick={() => show(active + 1)}
          aria-label="Show next household"
        >
          <span aria-hidden="true">›</span>
        </button>
      </div>
      <span className="sr-only" aria-live="polite">
        {personas[active].name}, household {active + 1} of {total}
      </span>
    </fieldset>
  )
}
