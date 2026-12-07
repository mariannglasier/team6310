import { useRef, useState } from 'react'
import { Button } from '../../../components/ui/Button'
import { Dialog } from '../../../components/ui/Dialog'
import { Form, SelectField, TextField } from '../../../components/ui/FormFields'
import { formatFactValue, MISSING } from '../../../components/admin/format'
import {
  readCmsDraft,
  removeCmsCacFactYear,
  saveCmsCacFacts,
  type CmsCacFact,
  type CmsContent,
} from '../../../services/cms'

const VALUE_PATTERN = /^[0-9]{1,12}(\.[0-9]{1,6})?$/
const NEW_YEAR = 'new'
const valueError =
  'Use a number of zero or more with at most six decimal places.'

interface Family {
  key: string
  service_key: string
  fact_key: string
  title: string
  unit: string
  years: Map<number, CmsCacFact>
}

const familyKey = (fact: { service_key: string; fact_key: string }) =>
  `${fact.service_key}|${fact.fact_key}`

function formatStamp(value: string | null | undefined) {
  if (!value) return 'Original import'
  const date = new Date(value)
  return Number.isNaN(date.getTime())
    ? 'Original import'
    : date.toLocaleString('en-US', { dateStyle: 'medium', timeStyle: 'short' })
}

// Decimal comparison without floating point: strip trailing zeros.
function normalize(value: string | number) {
  const text = String(value).trim()
  if (!text.includes('.')) return text.replace(/^0+(?=\d)/, '')
  return text.replace(/^0+(?=\d)/, '').replace(/\.?0+$/, '')
}

export function CacFactsEditor({
  content,
  busy,
  navigate,
  perform,
  onDirtyChange,
  onSaved,
}: {
  content: CmsContent
  busy: boolean
  navigate: (action: () => void) => void
  perform: (action: () => Promise<void>) => Promise<void>
  onDirtyChange: (dirty: boolean) => void
  onSaved: (content: CmsContent) => Promise<void>
}) {
  const facts = content.cac_facts
  const services = new Map(
    (content.cac_services ?? []).map((s) => [s.service_key, s.service_name]),
  )
  const readOnly =
    content.edition?.status === 'published' || !!content.edition?.published_at
  const years = [...new Set((facts ?? []).map((f) => f.reporting_year))].sort(
    (a, b) => b - a,
  )
  const [selectedYear, setSelectedYear] = useState<string>(
    String(years[0] ?? new Date().getFullYear()),
  )
  const [newYear, setNewYear] = useState('')
  const [edits, setEdits] = useState<Record<string, string>>({})
  const [query, setQuery] = useState('')
  const [reviewing, setReviewing] = useState(false)
  const [showErrors, setShowErrors] = useState(false)
  const request = useRef<{ payload: string; id: string } | null>(null)
  const [removing, setRemoving] = useState(false)
  const removeRequest = useRef<string | null>(null)

  if (!facts) {
    return (
      <section className="admin-card" aria-label="CAC facts">
        <h3>CAC facts</h3>
        <p role="status">
          CAC fact editing is not available for this draft yet. The CAC facts
          database update has not been installed.
        </p>
      </section>
    )
  }

  const families = new Map<string, Family>()
  for (const fact of facts) {
    const key = familyKey(fact)
    const family = families.get(key) ?? {
      key,
      service_key: fact.service_key,
      fact_key: fact.fact_key,
      title: fact.fact_title,
      unit: fact.unit,
      years: new Map<number, CmsCacFact>(),
    }
    family.years.set(fact.reporting_year, fact)
    families.set(key, family)
  }
  const serviceName = (family: Family) =>
    services.get(family.service_key) ?? family.service_key
  const rows = [...families.values()].sort(
    (a, b) =>
      serviceName(a).localeCompare(serviceName(b)) ||
      a.title.localeCompare(b.title),
  )

  const creating = selectedYear === NEW_YEAR
  const maxYear = new Date().getFullYear() + 1
  const parsedYear = creating
    ? /^\d{4}$/.test(newYear.trim())
      ? Number(newYear.trim())
      : null
    : Number(selectedYear)
  const yearValid =
    parsedYear !== null && parsedYear >= 2000 && parsedYear <= maxYear
  const yearError =
    creating && newYear.trim() && !yearValid
      ? `Enter a reporting year from 2000 to ${maxYear}.`
      : ''

  const savedValue = (family: Family) =>
    parsedYear === null ? undefined : family.years.get(parsedYear)?.value
  const typed = (family: Family) => edits[family.key]
  const isChanged = (family: Family) => {
    const text = typed(family)
    if (text === undefined || text.trim() === '') return false
    const saved = savedValue(family)
    return saved === undefined || normalize(text) !== normalize(saved)
  }
  const invalid = (family: Family) => {
    const text = typed(family)
    return (
      text !== undefined &&
      text.trim() !== '' &&
      !VALUE_PATTERN.test(text.trim())
    )
  }
  const changed = rows.filter(isChanged)
  const hasInvalid = rows.some(invalid)
  const dirty = changed.length > 0 || rows.some(invalid)

  function edit(next: Record<string, string>) {
    setEdits(next)
    onDirtyChange(
      Object.entries(next).some(([key, text]) => {
        const family = families.get(key)
        if (!family || text.trim() === '') return false
        const saved = savedValue(family)
        return (
          !VALUE_PATTERN.test(text.trim()) ||
          saved === undefined ||
          normalize(text) !== normalize(saved)
        )
      }),
    )
  }
  function changeYear(next: string) {
    navigate(() => {
      setSelectedYear(next)
      setNewYear('')
      setEdits({})
      onDirtyChange(false)
      setShowErrors(false)
    })
  }
  const filtered = rows.filter((family) =>
    `${serviceName(family)} ${family.title}`
      .toLowerCase()
      .includes(query.trim().toLowerCase()),
  )
  // Not-yet-valid text and unchanged values never reach the database.
  const entries = changed.map((family) => ({
    service_key: family.service_key,
    fact_key: family.fact_key,
    value: typed(family).trim(),
  }))

  async function save() {
    if (parsedYear === null) return
    const { version_id: version, revision } = content.workspace
    const payload = JSON.stringify([parsedYear, entries, revision])
    if (request.current?.payload !== payload) {
      request.current = { payload, id: crypto.randomUUID() }
    }
    await saveCmsCacFacts(
      version,
      revision,
      request.current.id,
      parsedYear,
      entries,
    )
    const loaded = await readCmsDraft(version).catch(() => {
      throw new Error(
        'The CAC facts were saved. Reload the draft to check them before saving again.',
      )
    })
    setReviewing(false)
    setEdits({})
    onDirtyChange(false)
    setShowErrors(false)
    if (creating && parsedYear !== null) {
      setSelectedYear(String(parsedYear))
      setNewYear('')
    }
    await onSaved(loaded)
  }

  async function removeYear() {
    if (parsedYear === null) return
    const { version_id: version, revision } = content.workspace
    removeRequest.current ??= crypto.randomUUID()
    await removeCmsCacFactYear(
      version,
      revision,
      removeRequest.current,
      parsedYear,
    )
    removeRequest.current = null
    const loaded = await readCmsDraft(version).catch(() => {
      throw new Error(
        'The year was removed. Reload the draft to check it before saving again.',
      )
    })
    const remaining = [
      ...new Set((loaded.cac_facts ?? []).map((f) => f.reporting_year)),
    ].sort((a, b) => b - a)
    setRemoving(false)
    setEdits({})
    onDirtyChange(false)
    setSelectedYear(String(remaining[0] ?? NEW_YEAR))
    await onSaved(loaded)
  }

  return (
    <section className="admin-card cms-cac-facts" aria-label="CAC facts">
      <div className="cms-draft-heading">
        <h3>CAC facts</h3>
        {!readOnly && (
          <span
            className={dirty ? 'cms-unsaved' : 'admin-muted'}
            aria-live="polite"
          >
            {dirty ? 'Unsaved changes' : 'No unsaved changes'}
          </span>
        )}
      </div>
      <p className="admin-muted">
        {content.cac_facts_baseline
          ? readOnly
            ? 'Shared baseline. This edition uses the current registry for this view.'
            : 'Shared baseline. Your first save stores a copy with this draft.'
          : readOnly
            ? 'This edition is published. Its CAC facts are frozen.'
            : 'These CAC facts belong to this draft. Publishing freezes them with the edition, and connected scenario facts use the latest year for each statistic.'}
      </p>
      <Form
        requiredIndicator="asterisk"
        onSubmit={(event) => {
          event.preventDefault()
          setShowErrors(true)
          if (readOnly || !yearValid || hasInvalid || changed.length === 0)
            return
          setReviewing(true)
        }}
      >
        <fieldset className="cms-editor-fields" disabled={busy}>
          <div className="cms-cac-facts__controls">
            <SelectField
              label="Reporting year"
              value={selectedYear}
              onChange={(event) => changeYear(event.target.value)}
            >
              {years.map((year) => (
                <option key={year} value={year}>
                  {year}
                </option>
              ))}
              {!readOnly && <option value={NEW_YEAR}>Add a new year…</option>}
            </SelectField>
            {creating && (
              <TextField
                label="New reporting year"
                inputMode="numeric"
                maxLength={4}
                value={newYear}
                error={yearError || undefined}
                hint="Enter any subset of the statistics. Facts you leave blank keep their latest earlier year."
                onChange={(event) => setNewYear(event.target.value)}
              />
            )}
            <TextField
              label="Search CAC facts"
              type="search"
              value={query}
              onChange={(event) => setQuery(event.target.value)}
            />
          </div>
        </fieldset>
        <p className="admin-muted">
          Showing {filtered.length} of {rows.length} statistics
          {parsedYear !== null && yearValid ? ` for ${parsedYear}` : ''}.
        </p>
        <div className="admin-table-wrap">
          <table className="admin-table">
            <thead>
              <tr>
                <th scope="col">Statistic</th>
                <th scope="col">Unit</th>
                <th scope="col">Latest earlier value</th>
                <th scope="col">
                  {parsedYear !== null && yearValid
                    ? `${parsedYear} value`
                    : 'Value'}
                </th>
                <th scope="col">Last updated</th>
              </tr>
            </thead>
            <tbody>
              {filtered.map((family) => {
                const saved = family.years.get(parsedYear ?? -1)
                const earlier = [...family.years.keys()]
                  .filter((year) => parsedYear === null || year < parsedYear)
                  .sort((a, b) => b - a)[0]
                const earlierFact =
                  earlier === undefined ? undefined : family.years.get(earlier)
                const text = typed(family)
                const bad = invalid(family)
                const label = `${serviceName(family)}, ${family.title}, ${parsedYear ?? ''} value`
                return (
                  <tr
                    key={family.key}
                    data-changed={isChanged(family) || undefined}
                  >
                    <th scope="row">
                      <span>{family.title}</span>
                      <br />
                      <small className="admin-muted">
                        {serviceName(family)}
                      </small>
                    </th>
                    <td>{family.unit}</td>
                    <td>
                      {earlierFact
                        ? `${formatFactValue(Number(earlierFact.value), family.unit)} (${earlier})`
                        : MISSING}
                    </td>
                    <td>
                      <input
                        type="text"
                        inputMode="decimal"
                        aria-label={label}
                        aria-invalid={bad || undefined}
                        aria-describedby={
                          bad && showErrors ? `${family.key}-error` : undefined
                        }
                        readOnly={readOnly}
                        disabled={busy || !yearValid}
                        placeholder={saved ? undefined : 'No value'}
                        value={text ?? (saved ? String(saved.value) : '')}
                        onChange={(event) =>
                          edit({ ...edits, [family.key]: event.target.value })
                        }
                      />
                      {bad && (
                        <small id={`${family.key}-error`} role="alert">
                          {valueError}
                        </small>
                      )}
                    </td>
                    <td>{saved ? formatStamp(saved.last_updated_at) : '—'}</td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>
        {!filtered.length && <p>No CAC facts match this search.</p>}
        {showErrors && !readOnly && (
          <p role="alert">
            {!yearValid
              ? 'Choose a valid reporting year before saving.'
              : hasInvalid
                ? 'Correct the highlighted values before saving.'
                : changed.length === 0
                  ? 'Change at least one value before saving.'
                  : ''}
          </p>
        )}
        {!readOnly && (
          <div className="cms-save-controls">
            <Button type="submit" loading={busy}>
              Review changes
            </Button>
            {!creating && years.includes(parsedYear ?? -1) && (
              <Button
                type="button"
                variant="secondary"
                disabled={busy || changed.length > 0}
                onClick={() => setRemoving(true)}
              >
                Remove {parsedYear} from this draft
              </Button>
            )}
          </div>
        )}
      </Form>
      <Dialog
        open={removing}
        title={`Remove ${parsedYear} CAC facts`}
        description={`Remove every ${parsedYear} statistic from this draft. Connected scenario text will use the latest remaining year. Nothing reaches players until the draft is published, and earlier editions keep their values.`}
        onDismiss={() => setRemoving(false)}
        dismissLabel="Keep the year"
        dismissDisabled={busy}
      >
        <Button
          disabled={busy}
          loading={busy}
          onClick={() =>
            void perform(async () => {
              try {
                await removeYear()
              } catch (failure) {
                setRemoving(false)
                throw failure
              }
            })
          }
        >
          Remove {parsedYear}
        </Button>
      </Dialog>
      <Dialog
        open={reviewing}
        title="Review CAC fact changes"
        description={`Save ${changed.length} ${changed.length === 1 ? 'statistic' : 'statistics'} for ${parsedYear ?? ''} to this draft? New games use these values after the edition is published and made Live.`}
        onDismiss={() => setReviewing(false)}
        dismissLabel="Keep editing"
        dismissDisabled={busy}
        content={
          <ul className="cms-cac-facts__review">
            {changed.map((family) => {
              const saved = savedValue(family)
              return (
                <li key={family.key}>
                  <strong>{family.title}</strong>:{' '}
                  {saved === undefined
                    ? 'new value'
                    : formatFactValue(Number(saved), family.unit)}{' '}
                  → {formatFactValue(Number(typed(family).trim()), family.unit)}
                </li>
              )
            })}
          </ul>
        }
      >
        <Button
          disabled={busy}
          loading={busy}
          onClick={() =>
            void perform(async () => {
              try {
                await save()
              } catch (failure) {
                setReviewing(false)
                throw failure
              }
            })
          }
        >
          Save CAC facts
        </Button>
      </Dialog>
    </section>
  )
}
