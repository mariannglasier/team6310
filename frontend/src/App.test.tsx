import { render, screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { MemoryRouter, useLocation, useNavigate } from 'react-router'
import { expect, test, vi } from 'vitest'
import App from './App'

// No staff session: protected admin routes must fail closed without network.
vi.mock('./services/staffAuth', async (importOriginal) => ({
  ...(await importOriginal<typeof import('./services/staffAuth')>()),
  restoreStaffSession: vi.fn().mockResolvedValue(null),
  onStaffSignedOut: vi.fn(() => () => {}),
}))

// The public Explore page reads published statistics; tests never use the network.
vi.mock('./services/explorerService', async (importOriginal) => ({
  ...(await importOriginal<typeof import('./services/explorerService')>()),
  loadExplorerCategories: vi.fn().mockResolvedValue([]),
  loadExplorerStatistics: vi.fn().mockResolvedValue([]),
}))

function HistoryControls() {
  const navigate = useNavigate()
  const { pathname } = useLocation()
  return (
    <>
      <output aria-label="Current path">{pathname}</output>
      <button onClick={() => navigate(-1)}>History back</button>
      <button onClick={() => navigate(1)}>History forward</button>
    </>
  )
}
function renderRoute(path = '/') {
  return render(
    <MemoryRouter initialEntries={[path]}>
      <App />
      <HistoryControls />
    </MemoryRouter>,
  )
}

test('legacy introduction URL redirects to the individual placeholder without the removed screen', () => {
  renderRoute('/simulation/introduction')
  expect(screen.getByLabelText('Current path')).toHaveTextContent(
    '/simulation/individual',
  )
  expect(
    screen.getByRole('heading', { name: 'Every household has a story.' }),
  ).toBeInTheDocument()
  expect(
    screen.queryByText(/introduction and mode selection experience/i),
  ).not.toBeInTheDocument()
  // Setup begins at household selection; there is no Introduction step.
  expect(screen.queryByRole('list', { name: 'Setup step 1 of 2' })).toBeNull()
  expect(screen.queryByText('Introduction')).not.toBeInTheDocument()
})
test.each([
  ['/', 'Financial hardship can happen to anyone. How would you respond?'],
  ['/learn', 'Learn About CAC'],
  ['/donate', 'Donate'],
  ['/data', 'Explore our community'],
  ['/simulation/introduction', 'Every household has a story.'],
  ['/simulation/individual', 'Every household has a story.'],
  ['/dev/integration-test', 'Temporary Supabase integration test'],
  ['/simulation/results', 'Simulation results'],
  ['/group/host', 'Host a Group'],
  ['/group/join', 'Play with a group!'],
  ['/admin/login', 'Employee sign-in'],
  ['/unknown/path', 'Page not found'],
])('loads %s directly', (path, heading) => {
  renderRoute(path)
  expect(
    screen.getByRole('heading', { level: 1, name: heading }),
  ).toBeInTheDocument()
  expect(document.title).toBe(`${heading} | CAC Poverty Simulation`)
})
test('Play navigation and browser history restore pages and move focus', async () => {
  const user = userEvent.setup()
  renderRoute()
  await user.click(
    within(screen.getByRole('main')).getByRole('link', {
      name: 'Start simulation',
    }),
  )
  expect(
    screen.getByRole('heading', { name: 'Every household has a story.' }),
  ).toHaveFocus()
  await user.click(screen.getByRole('button', { name: 'History back' }))
  expect(
    screen.getByRole('heading', {
      name: 'Financial hardship can happen to anyone. How would you respond?',
    }),
  ).toHaveFocus()
  await user.click(screen.getByRole('button', { name: 'History forward' }))
  expect(
    screen.getByRole('heading', { name: 'Every household has a story.' }),
  ).toBeInTheDocument()
  expect(
    screen.getByRole('heading', { name: 'Every household has a story.' }),
  ).toBeInTheDocument()
})
test.each([
  ['Learn About CAC', 'https://ourcac.org/'],
  ['Donate', 'https://ourcac.org/donate-online/'],
])(
  'landing %s action links to the approved external destination',
  (label, href) => {
    renderRoute()
    expect(
      within(screen.getByRole('navigation')).getByRole('link', { name: label }),
    ).toHaveAttribute('href', href)
    expect(
      within(screen.getByRole('navigation')).getByRole('link', { name: label }),
    ).toHaveAttribute('href', href)
  },
)
test.each([
  ['Host a group', 'Make room for conversation.'],
  ['Join a group', 'Play with a group!'],
])('mode navigation opens %s', async (label, heading) => {
  const user = userEvent.setup()
  renderRoute()
  await user.click(screen.getByRole('link', { name: label }))
  expect(
    await screen.findByRole('heading', { name: heading }),
  ).toBeInTheDocument()
})
test('admin dashboard fails closed, including with untrusted browser role flags', async () => {
  localStorage.setItem('role', 'staff')
  try {
    renderRoute('/admin/dashboard')
    expect(
      await screen.findByRole('heading', { name: 'Employee sign-in' }),
    ).toBeInTheDocument()
    expect(screen.getByLabelText('Current path')).toHaveTextContent(
      '/admin/login',
    )
    expect(
      screen.queryByRole('heading', { name: 'Employee dashboard' }),
    ).not.toBeInTheDocument()
  } finally {
    localStorage.removeItem('role')
  }
})
test('keyboard navigation reaches the skip link and page navigation', async () => {
  const user = userEvent.setup()
  renderRoute()
  await user.tab()
  expect(screen.getByRole('link', { name: 'Skip to content' })).toHaveFocus()
  await user.tab()
  expect(
    screen.getByRole('link', { name: 'CAC Poverty Simulation' }),
  ).toHaveFocus()
  await user.tab()
  // jsdom does not apply the viewport rule that hides this control on desktop.
  if (
    document.activeElement === screen.getByRole('button', { name: 'Open menu' })
  )
    await user.tab()
  expect(
    within(screen.getByRole('navigation')).getByRole('link', {
      name: 'Learn About CAC',
    }),
  ).toHaveFocus()
  await user.tab()
  await user.tab()
  await user.tab()
  expect(
    within(screen.getByRole('main')).getByRole('link', {
      name: 'Start simulation',
    }),
  ).toHaveFocus()
  await user.keyboard('{Enter}')
  expect(
    screen.getByRole('heading', { name: 'Every household has a story.' }),
  ).toHaveFocus()
})

test('landing header and hero reflect the revised actions and photo', () => {
  renderRoute()
  const nav = within(screen.getByRole('navigation'))
  expect(nav.getAllByRole('link').map((link) => link.textContent)).toEqual([
    'Learn About CAC',
    'Explore Data',
    'Donate',
  ])
  expect(nav.getByRole('link', { name: 'Explore Data' })).toHaveAttribute(
    'href',
    '/data',
  )
  expect(
    screen.getByRole('img', { name: /looking at a box of food/ }),
  ).toHaveAttribute('src', expect.stringContaining('cac-home-pantry'))
  expect(screen.queryByText('Your month at a glance')).not.toBeInTheDocument()
  expect(
    screen.queryByText(/Fictional households\. An exercise/),
  ).not.toBeInTheDocument()
  expect(document.querySelector('figcaption')).toBeNull()
  expect(document.querySelectorAll('.landing-step__icon svg')).toHaveLength(3)
})

test('homepage instructions explain choices in a numbered list', () => {
  renderRoute()
  const instructions = within(
    screen.getByRole('region', { name: 'How the simulation works' }),
  )
  const steps = within(instructions.getByRole('list')).getAllByRole('listitem')
  expect(steps).toHaveLength(3)
  expect(steps[0]).toHaveTextContent('Selecting an option confirms your choice')
  expect(steps[1]).toHaveTextContent('Spending lowers it, income raises it')
  expect(steps[2]).toHaveTextContent('continue to the next day')
  expect(instructions.queryByRole('link')).not.toBeInTheDocument()
  expect(instructions.queryByRole('button')).not.toBeInTheDocument()
})

test('footer provides the CAC logo, contact links, and unavailable future resources', () => {
  renderRoute()
  const footer = within(screen.getByRole('contentinfo'))
  expect(
    footer.getByRole('link', { name: 'Return to landing page' }),
  ).toHaveAttribute('href', '/')
  expect(
    footer.getByRole('img', { name: 'Community Assistance Center' }),
  ).toBeInTheDocument()
  expect(
    footer.getByText('Helping neighbors in Sandy Springs and Dunwoody.'),
  ).toBeInTheDocument()
  expect(footer.getByRole('link', { name: '(770) 552-4889' })).toHaveAttribute(
    'href',
    'tel:+17705524889',
  )
  expect(footer.getByRole('link', { name: 'info@ourcac.org' })).toHaveAttribute(
    'href',
    'mailto:info@ourcac.org',
  )
  for (const label of [/Privacy/, /Sources/]) {
    const resource = footer.getByRole('link', { name: label })
    expect(resource).toHaveAttribute('aria-disabled', 'true')
    expect(resource).not.toHaveAttribute('href')
  }
  expect(footer.getByText('Tax ID #: 58-1825565')).toBeInTheDocument()
})

test.each([
  '/simulation/individual',
  '/group/host',
  '/group/join',
  '/simulation/results',
  '/admin/login',
  '/missing-page',
])(
  'shared footer on %s includes the same content and navigates home',
  async (path) => {
    const user = userEvent.setup()
    renderRoute(path)
    const footer = within(screen.getByRole('contentinfo'))
    expect(
      footer.getByRole('heading', { name: 'Contact CAC' }),
    ).toBeInTheDocument()
    expect(
      footer.getByRole('heading', { name: 'Resources' }),
    ).toBeInTheDocument()
    expect(
      footer.getByText('Helping neighbors in Sandy Springs and Dunwoody.'),
    ).toBeInTheDocument()
    expect(footer.getByText('Tax ID #: 58-1825565')).toBeInTheDocument()
    expect(
      footer.getByRole('link', { name: 'info@ourcac.org' }),
    ).toHaveAttribute('href', 'mailto:info@ourcac.org')
    await user.click(
      footer.getByRole('link', { name: 'Return to landing page' }),
    )
    expect(screen.getByLabelText('Current path')).toHaveTextContent('/')
  },
)

test.each([
  '/simulation/individual',
  '/group/host',
  '/group/join',
  '/simulation/results',
  '/admin/login',
  '/missing-page',
])(
  'shared header on %s keeps the landing navigation and logo home link',
  async (path) => {
    const user = userEvent.setup()
    renderRoute(path)
    const header = within(screen.getByRole('banner'))
    expect(header.getAllByRole('link').map((link) => link.textContent)).toEqual(
      ['', 'Learn About CAC', 'Explore Data', 'Donate'],
    )
    expect(
      header.getByRole('img', { name: 'Community Assistance Center' }),
    ).toBeInTheDocument()
    expect(
      header.getByRole('link', { name: 'Learn About CAC' }),
    ).toHaveAttribute('href', 'https://ourcac.org/')
    expect(header.getByRole('link', { name: 'Donate' })).toHaveAttribute(
      'href',
      'https://ourcac.org/donate-online/',
    )
    await user.click(
      header.getByRole('link', { name: 'CAC Poverty Simulation' }),
    )
    expect(screen.getByLabelText('Current path')).toHaveTextContent('/')
    expect(
      screen.getByRole('link', { name: 'Return to landing page' }),
    ).toHaveAttribute('href', '/')
  },
)

test('review without a selected household returns to household selection', () => {
  renderRoute('/simulation/review')
  expect(screen.getByLabelText('Current path')).toHaveTextContent(
    '/simulation/individual',
  )
})
test.each(['/simulation/individual', '/simulation/results', '/data'])(
  'page %s sits on the scenic stage between the header and footer',
  (path) => {
    const { container } = renderRoute(path)
    const stage = container.querySelector('main.stage')
    expect(stage).not.toBeNull()
    expect(stage?.querySelector(':scope > .stage__panel')).not.toBeNull()
    expect(screen.getByRole('banner')).not.toContainElement(
      stage as HTMLElement,
    )
    expect(screen.getByRole('contentinfo')).not.toContainElement(
      stage as HTMLElement,
    )
  },
)
test('group pages use the scenic gameplay stage without an outer content panel', () => {
  const { container } = renderRoute('/group/host')
  const stage = container.querySelector('main.stage')
  expect(stage).not.toBeNull()
  expect(stage?.querySelector(':scope > .stage__panel')).toBeNull()
  expect(container.querySelector('.app-shell--gameplay')).not.toBeNull()
})

test.each(['/', '/learn', '/unknown/path'])(
  'non-simulation page %s does not use the scenic stage',
  (path) => {
    const { container } = renderRoute(path)
    expect(container.querySelector('.stage, .stage__panel')).toBeNull()
  },
)

test('simulation direct entry has no redundant page title', () => {
  renderRoute('/simulation')
  expect(
    screen.queryByRole('heading', { name: 'Individual simulation' }),
  ).not.toBeInTheDocument()
  expect(
    screen.getByRole('region', { name: 'Individual simulation' }),
  ).toBeInTheDocument()
  expect(document.title).toBe('Individual simulation | CAC Poverty Simulation')
})
