import { useId, useRef, useState, useSyncExternalStore } from 'react'
import { NavLink } from 'react-router'

const phoneNavQuery = '(max-width: 40rem)'

function phoneNavMatches() {
  return (
    typeof window.matchMedia === 'function' &&
    window.matchMedia(phoneNavQuery).matches
  )
}

function subscribePhoneNav(onStoreChange: () => void) {
  if (typeof window.matchMedia !== 'function') return () => {}
  const media = window.matchMedia(phoneNavQuery)
  media.addEventListener('change', onStoreChange)
  return () => media.removeEventListener('change', onStoreChange)
}

function usePhoneNavigation() {
  return useSyncExternalStore(subscribePhoneNav, phoneNavMatches, () => false)
}

export function Navigation({
  label,
  items,
}: {
  label: string
  items: readonly { to: string; label: string; external?: boolean }[]
}) {
  const [open, setOpen] = useState(false)
  const phone = usePhoneNavigation()
  const navigationId = useId()
  const menuButton = useRef<HTMLButtonElement>(null)
  const menuOpen = phone && open

  function close() {
    setOpen(false)
  }

  return (
    <div
      className="site-nav"
      onKeyDown={(event) => {
        if (event.key === 'Escape' && menuOpen) {
          close()
          menuButton.current?.focus()
        }
      }}
      onBlur={(event) => {
        if (!event.currentTarget.contains(event.relatedTarget as Node | null))
          close()
      }}
    >
      {phone && (
        <button
          ref={menuButton}
          type="button"
          className="site-nav__menu"
          aria-label={
            menuOpen ? 'Close navigation menu' : 'Open navigation menu'
          }
          aria-expanded={menuOpen}
          aria-controls={navigationId}
          onClick={() => setOpen((value) => !value)}
        >
          <span aria-hidden="true" />
          <span aria-hidden="true" />
          <span aria-hidden="true" />
        </button>
      )}
      <nav
        id={navigationId}
        aria-label={label}
        className={menuOpen ? 'is-open' : undefined}
      >
        {items.map((item) =>
          item.external ? (
            <a
              key={item.to}
              href={item.to}
              target="_blank"
              rel="noopener noreferrer"
              onClick={close}
            >
              {item.label}
            </a>
          ) : (
            <NavLink key={item.to} to={item.to} end onClick={close}>
              {item.label}
            </NavLink>
          ),
        )}
      </nav>
    </div>
  )
}
