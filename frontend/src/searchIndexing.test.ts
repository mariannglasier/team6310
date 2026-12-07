import { expect, test } from 'vitest'
import headers from '../public/_headers?raw'
import html from '../index.html?raw'

test('search engines are told not to index the site', () => {
  expect(html).toMatch(
    /<meta\s+name="robots"\s+content="noindex,\s*nofollow"\s*\/?>/i,
  )
  expect(headers).toMatch(/^\/\*/m)
  expect(headers).toMatch(/X-Robots-Tag:\s*noindex,\s*nofollow/i)
})
