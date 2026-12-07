// BLS ingestion for the Explore Data page (pure logic, no Deno/Node globals).
//
// A statistic whose `source_reference` has `provider: "bls"` is refreshed here
// from the BLS Public Data API v2. Only `yoy_percent_change` is supported. The
// calculation is shared with FRED (computeObservation in explorer-fred.mjs), so
// both sources compute a percent change the same way.
//
// BLS returns HTTP 200 even when a request fails, so the `status` field is
// checked. Values that are not numbers (BLS uses "-" for no value) are skipped,
// never filled. Annual and half-year averages (periods M13, S01, S02) are not
// months and are ignored. Errors never include the registration key.

import { computeObservation, redact } from './explorer-fred.mjs'

export const BLS_TIMESERIES_URL = 'https://api.bls.gov/publicAPI/v2/timeseries/data/'
const REQUEST_TIMEOUT_MS = 15000
const MONTH_PERIOD = /^M(0[1-9]|1[0-2])$/
const VALUE = /^-?\d+(\.\d+)?$/
const YEAR = /^\d{4}$/

/** Parse one BLS series response into a Map of 'YYYY-MM' to a finite number. */
export function parseBlsSeries(payload, seriesId) {
  if (!payload || typeof payload !== 'object') {
    throw new Error(`${seriesId}: BLS response is not an object`)
  }
  if (payload.status !== 'REQUEST_SUCCEEDED') {
    const detail = Array.isArray(payload.message) ? payload.message.join('; ') : ''
    throw new Error(`${seriesId}: BLS request did not succeed${detail ? `: ${detail}` : ''}`)
  }
  const series = payload.Results?.series
  if (!Array.isArray(series) || series.length !== 1 || series[0]?.seriesID !== seriesId) {
    throw new Error(`${seriesId}: BLS response does not contain exactly this series`)
  }
  if (!Array.isArray(series[0].data)) {
    throw new Error(`${seriesId}: BLS response has no data array`)
  }

  const byMonth = new Map()
  for (const row of series[0].data) {
    if (
      !row ||
      typeof row.year !== 'string' ||
      !YEAR.test(row.year) ||
      typeof row.period !== 'string'
    ) {
      throw new Error(`${seriesId}: BLS observation has an unexpected shape`)
    }
    if (!MONTH_PERIOD.test(row.period)) continue
    if (typeof row.value !== 'string' || !VALUE.test(row.value.trim())) continue
    const value = Number(row.value)
    if (Number.isFinite(value)) byMonth.set(`${row.year}-${row.period.slice(1)}`, value)
  }
  return byMonth
}

/**
 * Fetch monthly observations for one series. The request covers the last three
 * calendar years so a year-over-year pair exists for every recent month.
 * `fetchImpl` and `year` are injected for testing.
 */
export async function fetchBlsObservations({ seriesId, apiKey = '', fetchImpl, year }) {
  const endYear = year ?? new Date().getUTCFullYear()
  const body = {
    seriesid: [seriesId],
    startyear: String(endYear - 2),
    endyear: String(endYear),
  }
  // The key is optional: BLS accepts keyless requests with lower daily limits.
  if (apiKey) body.registrationkey = apiKey

  let response
  try {
    response = await fetchImpl(BLS_TIMESERIES_URL, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
    })
  } catch (error) {
    throw new Error(`BLS request failed: ${redact(error?.message ?? error, apiKey)}`)
  }
  if (!response.ok) {
    throw new Error(`BLS responded with HTTP ${response.status} for ${seriesId}`)
  }
  let payload
  try {
    payload = await response.json()
  } catch {
    throw new Error(`BLS returned a non-JSON response for ${seriesId}`)
  }
  return parseBlsSeries(payload, seriesId)
}

/**
 * Refresh every BLS statistic. Same contract as refreshFredStatistics: one
 * failing statistic does not stop the others, and a failure records nothing.
 */
export async function refreshBlsStatistics({ statistics, apiKey = '', fetchImpl, record, year }) {
  const results = []
  for (const statistic of statistics) {
    const ref = statistic.source_reference ?? {}
    try {
      if (ref.provider !== 'bls' || typeof ref.series_id !== 'string') {
        throw new Error('source_reference is not a BLS series binding')
      }
      if (ref.transform !== 'yoy_percent_change') {
        throw new Error(`${ref.series_id}: unsupported transform "${ref.transform}"`)
      }
      const byMonth = await fetchBlsObservations({
        seriesId: ref.series_id,
        apiKey,
        fetchImpl,
        year,
      })
      const observation = computeObservation(byMonth, 'yoy_percent_change', ref.series_id)
      const recorded = await record({
        statistic_key: statistic.statistic_key,
        value: observation.value,
        value_high: null,
        period_label: observation.periodLabel,
        period_start: observation.periodStart,
        period_end: observation.periodEnd,
        // computeObservation labels revisions "fred:"; keep the BLS source explicit.
        revision_key: observation.revisionKey.replace(/^fred:/, 'bls:'),
        retrieval_method: 'api',
      })
      results.push({
        statistic_key: statistic.statistic_key,
        outcome: recorded.status,
        period: observation.periodLabel,
        value: observation.value,
      })
    } catch (error) {
      results.push({
        statistic_key: statistic.statistic_key,
        outcome: 'error',
        message: redact(error?.message ?? error, apiKey),
      })
    }
  }
  return results
}
