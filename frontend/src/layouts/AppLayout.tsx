import { useEffect, useRef, useState, type MouseEvent } from 'react'
import { Link, Outlet, useLocation, useNavigate } from 'react-router'
import { useSetup } from '../state/setupContext'
import { Navigation } from '../components/ui/Navigation'
import { isStagePath, paths } from '../app/paths'
import { externalLinks } from '../app/externalLinks'
import cacLogo from '../assets/cac-logo.png'
import './AppLayout.css'

export function AppLayout() {
  const { pathname } = useLocation()
  const navigate = useNavigate()
  const { prepareHomeNavigation } = useSetup()
  const [menuOpen, setMenuOpen] = useState(false)
  const [homePending, setHomePending] = useState(false)
  const homeBusy = useRef(false)
  async function goHome(event: MouseEvent<HTMLAnchorElement>) {
    // Retain native new-tab behavior; the current tab keeps its selected run.
    if (
      event.button !== 0 ||
      event.metaKey ||
      event.ctrlKey ||
      event.shiftKey ||
      event.altKey
    )
      return
    event.preventDefault()
    if (homeBusy.current) return
    homeBusy.current = true
    setHomePending(true)
    try {
      await prepareHomeNavigation()
    } catch {
      // Preserve the selected run when its status cannot be verified.
    } finally {
      navigate(paths.home)
      homeBusy.current = false
      setHomePending(false)
    }
  }
  const isIndividualGameplay = pathname === paths.simulation
  const isGameplay = isIndividualGameplay || pathname.startsWith('/group/')
  const isLanding = pathname === paths.home
  // Every simulation page sits on the scenic stage between header and footer.
  const isStage = isStagePath(pathname)
  const previousPath = useRef(pathname)
  useEffect(() => {
    const heading = document.querySelector<HTMLHeadingElement>('#page-heading')
    document.title = `${isIndividualGameplay ? 'Individual simulation' : (heading?.textContent ?? 'Page')} | CAC Poverty Simulation`
    if (previousPath.current !== pathname)
      (heading ?? document.querySelector<HTMLElement>('#main-content'))?.focus()
    previousPath.current = pathname
  }, [pathname, isIndividualGameplay])

  return (
    <div
      className={[
        'app-shell',
        isLanding && 'landing-shell',
        isStage && 'app-shell--stage',
        isGameplay && 'app-shell--gameplay',
      ]
        .filter(Boolean)
        .join(' ')}
    >
      <a className="skip-link" href="#main-content">
        Skip to content
      </a>
      <div className="app-viewport">
        <header className="site-header">
          <Link
            className="site-title landing-brand"
            to={paths.home}
            aria-label="CAC Poverty Simulation"
            onClick={(event) => void goHome(event)}
            aria-busy={homePending}
          >
            <img
              src={cacLogo}
              width="128"
              height="64"
              alt="Community Assistance Center"
            />
          </Link>
          <button
            className="site-menu-toggle"
            type="button"
            aria-label={menuOpen ? 'Close menu' : 'Open menu'}
            aria-expanded={menuOpen}
            aria-controls="site-menu"
            onClick={() => setMenuOpen(!menuOpen)}
          >
            ☰
          </button>
          <div
            id="site-menu"
            className={menuOpen ? 'site-menu is-open' : 'site-menu'}
            onClick={(event) => {
              if (event.target instanceof Element && event.target.closest('a'))
                setMenuOpen(false)
            }}
          >
            <Navigation
              label="Main navigation"
              items={[
                {
                  to: externalLinks.learn,
                  label: 'Learn About CAC',
                  external: true,
                },
                { to: paths.data, label: 'Explore Data' },
                { to: externalLinks.donate, label: 'Donate', external: true },
              ]}
            />
          </div>
        </header>
        <main
          id="main-content"
          tabIndex={-1}
          className={isStage ? 'stage' : undefined}
        >
          {isStage && !isGameplay ? (
            <div className="stage__panel">
              <Outlet />
            </div>
          ) : (
            <Outlet />
          )}
        </main>
      </div>
      <footer className="site-footer landing-footer">
        <div className="landing-footer__brand">
          <Link
            to={paths.home}
            aria-label="Return to landing page"
            onClick={(event) => void goHome(event)}
            aria-busy={homePending}
          >
            <img
              src={cacLogo}
              width="150"
              height="75"
              alt="Community Assistance Center"
            />
          </Link>
          <p>Helping neighbors in Sandy Springs and Dunwoody.</p>
        </div>
        <section aria-labelledby="footer-contact">
          <h2 id="footer-contact">Contact CAC</h2>
          <address>
            <a href="tel:+17705524889">(770) 552-4889</a>
            <a href="mailto:info@ourcac.org">info@ourcac.org</a>
          </address>
        </section>
        <section aria-labelledby="footer-resources">
          <h2 id="footer-resources">Resources</h2>
          <div className="landing-footer__resources">
            <span role="link" aria-disabled="true">
              Privacy <small>(coming soon)</small>
            </span>
            <span role="link" aria-disabled="true">
              Sources <small>(coming soon)</small>
            </span>
            {isLanding && (
              <small>
                <Link to={paths.adminLogin}>Admin login</Link>
              </small>
            )}
          </div>
        </section>
        <p className="landing-footer__tax">Tax ID #: 58-1825565</p>
      </footer>
    </div>
  )
}
