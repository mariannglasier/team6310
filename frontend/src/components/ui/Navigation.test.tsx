import { render, screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter } from 'react-router'
import { afterEach, expect, test, vi } from 'vitest'
import { Navigation } from './Navigation'

const items = [
  { to: 'https://ourcac.org/', label: 'Learn About CAC', external: true },
  { to: '/data', label: 'Explore Data' },
  {
    to: 'https://ourcac.org/donate-online/',
    label: 'Donate',
    external: true,
  },
] as const

function mockPhoneViewport(matches: boolean) {
  const listeners = new Set<() => void>()
  vi.stubGlobal(
    'matchMedia',
    vi.fn((query: string) => ({
      matches: query === '(max-width: 40rem)' ? matches : false,
      media: query,
      addEventListener: (_event: string, listener: () => void) => {
        listeners.add(listener)
      },
      removeEventListener: (_event: string, listener: () => void) => {
        listeners.delete(listener)
      },
      dispatchEvent: () => false,
    })),
  )
}

afterEach(() => {
  vi.unstubAllGlobals()
})

function renderNav() {
  return render(
    <MemoryRouter>
      <Navigation label="Main navigation" items={items} />
    </MemoryRouter>,
  )
}

test('external Learn and Donate links open in a new tab', () => {
  mockPhoneViewport(false)
  renderNav()
  const nav = within(screen.getByRole('navigation'))
  for (const label of ['Learn About CAC', 'Donate'] as const) {
    const link = nav.getByRole('link', { name: label })
    expect(link).toHaveAttribute('target', '_blank')
    expect(link).toHaveAttribute('rel', 'noopener noreferrer')
  }
  expect(nav.getByRole('link', { name: 'Explore Data' })).not.toHaveAttribute(
    'target',
  )
  expect(
    screen.queryByRole('button', { name: /navigation menu/ }),
  ).not.toBeInTheDocument()
})

test('sandwich menu toggles, closes on Escape, and restores focus', async () => {
  mockPhoneViewport(true)
  const user = userEvent.setup()
  renderNav()
  const menu = screen.getByRole('button', { name: 'Open navigation menu' })
  expect(menu).toHaveAttribute('aria-expanded', 'false')
  await user.click(menu)
  expect(
    screen.getByRole('button', { name: 'Close navigation menu' }),
  ).toHaveAttribute('aria-expanded', 'true')
  expect(screen.getByRole('navigation')).toHaveClass('is-open')
  await user.keyboard('{Escape}')
  expect(
    screen.getByRole('button', { name: 'Open navigation menu' }),
  ).toHaveAttribute('aria-expanded', 'false')
  expect(menu).toHaveFocus()
})
