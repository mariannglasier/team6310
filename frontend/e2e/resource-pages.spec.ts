import { expect, test } from '@playwright/test'

test('footer links open the public Sources and Privacy pages', async ({
  page,
}) => {
  await page.goto('/')
  const footer = page.getByRole('contentinfo')
  const main = page.getByRole('main')

  await footer.getByRole('link', { name: 'Sources', exact: true }).click()
  await expect(page).toHaveURL(/\/sources$/)
  await expect(
    main.getByRole('heading', { name: 'Sources', level: 1 }),
  ).toBeVisible()
  await expect(
    main.getByRole('heading', {
      name: 'Simulation wages, bills, and prices',
      level: 2,
    }),
  ).toBeVisible()
  await expect(
    main.getByRole('heading', {
      name: 'Simulation community and CAC facts',
      level: 2,
    }),
  ).toBeVisible()
  await expect(
    main.getByRole('link', { name: 'Explore Data' }),
  ).toHaveAttribute('href', '/data')
  await expect(
    main.getByRole('link', { name: 'RentCast' }),
  ).toHaveAttribute('href', 'https://www.rentcast.io/')
  await expect(
    main.getByRole('link', {
      name: 'Small Area Income and Poverty Estimates',
    }),
  ).toHaveAttribute(
    'href',
    'https://www.census.gov/programs-surveys/saipe/',
  )
  await expect(
    main.getByRole('heading', {
      name: 'Additional catalog sources',
      level: 2,
    }),
  ).toBeVisible()
  await expect(
    main.getByRole('link', { name: 'HUD Fair Market Rents' }),
  ).toHaveAttribute(
    'href',
    'https://www.huduser.gov/portal/datasets/fmr/smallarea/index.html',
  )
  await expect(
    main.getByRole('link', { name: 'USDA Food Plans' }),
  ).toHaveAttribute(
    'href',
    'https://www.fns.usda.gov/research/cnpp/usda-food-plans/cost-food-monthly-reports',
  )
  await expect(
    main.getByRole('link', { name: 'Eviction Lab' }),
  ).toHaveAttribute(
    'href',
    'https://evictionlab.org/eviction-tracking/get-the-data/',
  )
  await expect(
    main.getByRole('link', {
      name: 'FINRA National Financial Capability Study',
    }),
  ).toHaveAttribute(
    'href',
    'https://www.finrafoundation.org/nfcs-data-and-downloads',
  )

  await footer.getByRole('link', { name: 'Privacy', exact: true }).click()
  await expect(page).toHaveURL(/\/privacy$/)
  await page.reload()
  await expect(
    main.getByRole('heading', { name: 'Privacy', level: 1 }),
  ).toBeVisible()
  await expect(
    main.getByRole('link', { name: 'info@ourcac.org' }),
  ).toHaveAttribute('href', 'mailto:info@ourcac.org')
})
