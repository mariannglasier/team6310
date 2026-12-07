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
    main.getByRole('link', { name: 'Explore Data' }),
  ).toHaveAttribute('href', '/data')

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
