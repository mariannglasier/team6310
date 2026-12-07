// Run with: node --test supabase/functions/_shared/explorer-bls.test.mjs
import assert from 'node:assert/strict'
import test from 'node:test'
import {
  fetchBlsObservations,
  parseBlsSeries,
  refreshBlsStatistics,
} from './explorer-bls.mjs'

const KEY = 'SECRETKEY1234567890'

// Shape of the BLS response for CUURS35ASAA (Atlanta apparel). The 2026 values
// were read from the live API on December 7, 2026. Prior-year values are
// test-only numbers, not published data.
const atlantaApparel = (overrides = {}) => ({
  status: 'REQUEST_SUCCEEDED',
  responseTime: 12,
  message: [],
  Results: {
    series: [
      {
        seriesID: 'CUURS35ASAA',
        data: [
          { year: '2026', period: 'M09', periodName: 'September', value: '173.261', footnotes: [{}] },
          { year: '2026', period: 'M07', periodName: 'July', value: '166.279', footnotes: [{}] },
          { year: '2026', period: 'M05', periodName: 'May', value: '171.964', footnotes: [{}] },
          { year: '2026', period: 'M03', periodName: 'March', value: '167.352', footnotes: [{}] },
          { year: '2025', period: 'M13', periodName: 'Annual', value: '160.000', footnotes: [{}] },
          { year: '2025', period: 'M09', periodName: 'September', value: '-', footnotes: [{}] },
          { year: '2025', period: 'M07', periodName: 'July', value: '160.000', footnotes: [{}] },
          { year: '2025', period: 'S01', periodName: 'Half 1', value: '158.000', footnotes: [{}] },
        ],
      },
    ],
  },
  ...overrides,
})

const okResponse = (body) => ({ ok: true, status: 200, json: async () => body })

test('parseBlsSeries keeps real months and skips missing values and averages', () => {
  const map = parseBlsSeries(atlantaApparel(), 'CUURS35ASAA')
  assert.equal(map.get('2026-09'), 173.261)
  assert.equal(map.get('2026-03'), 167.352)
  assert.equal(map.has('2025-09'), false, 'a "-" value is missing, not zero')
  assert.equal(map.has('2025-13'), false, 'M13 is an annual average')
  assert.equal(map.has('2025-S01'), false, 'half-year averages are not months')
  assert.equal(map.size, 5)
})

test('parseBlsSeries rejects a request that did not succeed, with BLS messages', () => {
  assert.throws(
    () =>
      parseBlsSeries(
        { status: 'REQUEST_NOT_PROCESSED', message: ['Daily threshold reached'], Results: {} },
        'CUUR0000SAA',
      ),
    /did not succeed: Daily threshold reached/,
  )
})

test('parseBlsSeries rejects a response for a different series', () => {
  assert.throws(
    () => parseBlsSeries(atlantaApparel(), 'CUUR0000SAA'),
    /does not contain exactly this series/,
  )
})

test('parseBlsSeries rejects an observation with an unexpected shape', () => {
  const payload = atlantaApparel()
  payload.Results.series[0].data.push({ year: 2026, period: 'M01', value: '1' })
  assert.throws(() => parseBlsSeries(payload, 'CUURS35ASAA'), /unexpected shape/)
})

test('fetchBlsObservations posts the series without a key when none is set', async () => {
  let sent
  const fetchImpl = async (url, init) => {
    sent = { url, init, body: JSON.parse(init.body) }
    return okResponse(atlantaApparel())
  }
  const map = await fetchBlsObservations({
    seriesId: 'CUURS35ASAA',
    fetchImpl,
    year: 2026,
  })
  assert.equal(sent.url, 'https://api.bls.gov/publicAPI/v2/timeseries/data/')
  assert.equal(sent.init.method, 'POST')
  assert.deepEqual(sent.body, {
    seriesid: ['CUURS35ASAA'],
    startyear: '2024',
    endyear: '2026',
  })
  assert.equal('registrationkey' in sent.body, false)
  assert.equal(map.get('2026-07'), 166.279)
})

test('fetchBlsObservations sends the registration key only when configured', async () => {
  let body
  const fetchImpl = async (_url, init) => {
    body = JSON.parse(init.body)
    return okResponse(atlantaApparel())
  }
  await fetchBlsObservations({ seriesId: 'CUURS35ASAA', apiKey: KEY, fetchImpl, year: 2026 })
  assert.equal(body.registrationkey, KEY)
})

test('fetchBlsObservations redacts the key from HTTP and network errors', async () => {
  await assert.rejects(
    fetchBlsObservations({
      seriesId: 'CUURS35ASAA',
      apiKey: KEY,
      fetchImpl: async () => {
        throw new Error(`socket closed for key ${KEY}`)
      },
      year: 2026,
    }),
    (error) => {
      assert.match(error.message, /BLS request failed/)
      assert.equal(error.message.includes(KEY), false)
      return true
    },
  )
  await assert.rejects(
    fetchBlsObservations({
      seriesId: 'CUURS35ASAA',
      apiKey: KEY,
      fetchImpl: async () => ({ ok: false, status: 503, json: async () => ({}) }),
      year: 2026,
    }),
    /HTTP 503 for CUURS35ASAA/,
  )
})

// Test-only prior-year values: 2025 September is missing, so the latest month
// with a prior-year pair is July 2026 against July 2025.
const yearOverYearSeries = {
  status: 'REQUEST_SUCCEEDED',
  message: [],
  Results: {
    series: [
      {
        seriesID: 'CUURS35ASAA',
        data: [
          { year: '2026', period: 'M09', value: '173.261' },
          { year: '2026', period: 'M07', value: '166.279' },
          { year: '2025', period: 'M09', value: '-' },
          { year: '2025', period: 'M07', value: '160.000' },
        ],
      },
    ],
  },
}

test('refreshBlsStatistics records the latest comparable year-over-year change', async () => {
  const recorded = []
  const results = await refreshBlsStatistics({
    statistics: [
      {
        statistic_key: 'atl_apparel_price_change',
        source_reference: {
          provider: 'bls',
          series_id: 'CUURS35ASAA',
          transform: 'yoy_percent_change',
        },
      },
    ],
    fetchImpl: async () => okResponse(yearOverYearSeries),
    year: 2026,
    record: async (args) => {
      recorded.push(args)
      return { observation_id: 'obs-1', status: 'published' }
    },
  })
  assert.equal(results[0].outcome, 'published')
  assert.equal(recorded.length, 1)
  // (166.279 / 160 - 1) x 100 = 3.924375, rounded to four places.
  assert.equal(recorded[0].value, 3.9244)
  assert.equal(recorded[0].period_label, 'July 2026 compared with July 2025')
  assert.equal(recorded[0].period_start, '2026-07-01')
  assert.equal(recorded[0].period_end, '2026-07-31')
  assert.equal(recorded[0].revision_key, 'bls:CUURS35ASAA:166.279:160')
  assert.equal(recorded[0].retrieval_method, 'api')
})

test('refreshBlsStatistics keeps going after one failure and records nothing for it', async () => {
  const recorded = []
  const results = await refreshBlsStatistics({
    statistics: [
      {
        statistic_key: 'broken',
        source_reference: { provider: 'bls', series_id: 'CUUR0000SAA', transform: 'level' },
      },
      {
        statistic_key: 'us_apparel_price_change',
        source_reference: {
          provider: 'bls',
          series_id: 'CUURS35ASAA',
          transform: 'yoy_percent_change',
        },
      },
    ],
    fetchImpl: async () => okResponse(yearOverYearSeries),
    year: 2026,
    record: async (args) => {
      recorded.push(args.statistic_key)
      return { observation_id: 'obs-2', status: 'published' }
    },
  })
  assert.equal(results[0].outcome, 'error')
  assert.match(results[0].message, /unsupported transform "level"/)
  assert.equal(results[1].outcome, 'published')
  assert.deepEqual(recorded, ['us_apparel_price_change'])
})

test('refreshBlsStatistics rejects a FRED binding', async () => {
  const results = await refreshBlsStatistics({
    statistics: [
      {
        statistic_key: 'atl_food_beverage_cpi_change',
        source_reference: { provider: 'fred', series_id: 'CUURA319SAF' },
      },
    ],
    fetchImpl: async () => okResponse(yearOverYearSeries),
    year: 2026,
    record: async () => {
      throw new Error('must not record')
    },
  })
  assert.equal(results[0].outcome, 'error')
  assert.match(results[0].message, /not a BLS series binding/)
})
