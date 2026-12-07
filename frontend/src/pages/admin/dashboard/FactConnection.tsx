import { useContext } from 'react'
import { FieldInspection } from '../../../components/ui/fieldInspection'
import { useEffect, useId, useLayoutEffect, useRef, useState } from 'react'
import { Button } from '../../../components/ui/Button'
import { FieldInfo } from '../../../components/ui/FieldInfo'
import {
  SelectField,
  TextAreaField,
  TextField,
} from '../../../components/ui/FormFields'
import {
  listAcsGeographies,
  listCacFactOptions,
  previewFactTemplate,
  type CmsFact,
  type FactSource,
} from '../../../services/cms'

type AcsSource = Extract<FactSource, { kind: 'acs' }>
const acs = (
  table: string,
  numerator: number[],
  denominator: number[],
  subtract: number[] = [],
  average = false,
): AcsSource => ({
  kind: 'acs',
  table,
  numerator,
  denominator,
  subtract,
  average,
})

const presets = [
  ['Unemployment', acs('B23025', [5], [3])],
  ['Outside the labor force', acs('B23025', [7], [1])],
  ['Long commutes', acs('B08303', [12, 13], [1])],
  ['Rent burden', acs('B25070', [7, 8, 9, 10], [1], [11])],
  [
    'Without health insurance',
    acs(
      'B27001',
      [5, 8, 11, 14, 17, 20, 23, 26, 29, 33, 36, 39, 42, 45, 48, 51, 54, 57],
      [1],
    ),
  ],
  ['Housing without complete plumbing', acs('B25048', [3], [1])],
  ['Average renter household size', acs('B25010', [3], [], [], true)],
  ['Households without a vehicle', acs('B08201', [2], [1])],
  ['Family poverty', acs('B17010', [2], [1])],
] as const

const sources = [
  {
    label: 'CAC fact',
    description:
      'Choose a CAC statistic. The fact uses the latest year saved in this draft’s CAC facts.',
    initial: { kind: 'cac', service_key: '', fact_key: '' },
  },
  {
    label: 'CPI',
    description:
      'Enter a BLS U.S. city average CPI series ID. The fact compares the same month in two consecutive years.',
    initial: { kind: 'cpi', series: '' },
  },
  {
    label: 'ACS',
    description:
      'Choose a preset or enter Census ACS five-year table cells for the selected place.',
    initial: acs('', [], []),
  },
  {
    label: 'EIA',
    description:
      'Uses Georgia residential electricity revenue and customer counts to estimate the monthly amount per customer.',
    initial: { kind: 'eia' },
  },
] satisfies { label: string; description: string; initial: FactSource }[]

const defaultGeography = { state: '13', place: '68516' }
type AcsGeography = NonNullable<AcsSource['geography']>
type GeographyOptions = Awaited<ReturnType<typeof listAcsGeographies>>

function AcsLocation({
  geography,
  onChange,
}: {
  geography: AcsGeography
  onChange: (geography: AcsGeography) => void
}) {
  const { state, place } = geography
  const [attempt, setAttempt] = useState(0)
  const [states, setStates] = useState<GeographyOptions>()
  const [places, setPlaces] = useState<{
    state: string
    options: GeographyOptions
  }>()
  const [statesFailed, setStatesFailed] = useState(false)
  const [placesFailed, setPlacesFailed] = useState<string>()

  useEffect(() => {
    let active = true
    void listAcsGeographies()
      .then((options) => {
        if (active) {
          setStates(options)
          setStatesFailed(false)
        }
      })
      .catch(() => {
        if (active) setStatesFailed(true)
      })
    return () => {
      active = false
    }
  }, [attempt])

  useEffect(() => {
    let active = true
    void listAcsGeographies(state)
      .then((options) => {
        if (active) {
          setPlaces({ state, options })
          setPlacesFailed(undefined)
        }
      })
      .catch(() => {
        if (active) setPlacesFailed(state)
      })
    return () => {
      active = false
    }
  }, [state, attempt])

  const stateOptions = states ?? [{ code: '13', name: 'Georgia' }]
  const placeOptions =
    places?.state === state
      ? places.options
      : state === '13'
        ? [{ code: '68516', name: 'Sandy Springs city, Georgia' }]
        : []
  const unavailable = statesFailed || placesFailed === state
  return (
    <div>
      <div className="cms-acs-location">
        <SelectField
          label="State"
          value={state}
          onChange={(event) => {
            onChange({ state: event.target.value, place: '' })
          }}
        >
          {!stateOptions.some((option) => option.code === state) && (
            <option value={state}>Census state {state}</option>
          )}
          {stateOptions.map((option) => (
            <option key={option.code} value={option.code}>
              {option.name}
            </option>
          ))}
        </SelectField>
        <SelectField
          label="Place"
          value={place}
          onChange={(event) => onChange({ state, place: event.target.value })}
        >
          <option value="">Choose a place</option>
          {place && !placeOptions.some((option) => option.code === place) && (
            <option value={place}>Census place {place}</option>
          )}
          {placeOptions.map((option) => (
            <option key={option.code} value={option.code}>
              {option.name}
            </option>
          ))}
        </SelectField>
      </div>
      {unavailable ? (
        <p role="status">
          Census locations could not be loaded.{' '}
          <Button variant="text" onClick={() => setAttempt(attempt + 1)}>
            Retry locations
          </Button>
        </p>
      ) : (
        (!states || places?.state !== state) && (
          <p role="status">Loading Census locations…</p>
        )
      )}
    </div>
  )
}

function keywords(source: FactSource) {
  switch (source.kind) {
    case 'cac':
      return 'service_key' in source
        ? ['value', 'unit', 'period', 'display_value']
        : ['value', 'unit', 'period']
    case 'cpi':
      return ['period', 'prior_period', 'percentage', 'direction']
    case 'acs':
      return ['period', source.average ? 'persons' : 'percentage']
    case 'eia':
      return ['period', 'dollars']
  }
}

function AcsCells({
  label,
  cells,
  onChange,
}: {
  label: string
  cells: number[]
  onChange: (cells: number[]) => void
}) {
  const [text, setText] = useState(cells.join(', '))
  const [last, setLast] = useState(cells)
  if (cells !== last) {
    setLast(cells)
    setText(cells.join(', '))
  }
  return (
    <TextField
      label={label}
      value={text}
      onChange={(event) => {
        const next = event.target.value
          .split(/[\s,]+/)
          .filter(Boolean)
          .map(Number)
        setText(event.target.value)
        setLast(next)
        onChange(next)
      }}
    />
  )
}

export function FactConnection({
  fact,
  onChange,
  version,
  children,
}: {
  fact: CmsFact
  version?: string | null
  onChange: (patch: Partial<CmsFact>) => void
  children: (wrench: React.ReactNode) => React.ReactNode
}) {
  const panel = useId()
  const readOnly = useContext(FieldInspection)
  const [expanded, setExpanded] = useState(false)
  const containerRef = useRef<HTMLDivElement>(null)
  const wrenchRef = useRef<HTMLButtonElement>(null)
  const panelRef = useRef<HTMLDivElement>(null)
  const templateRef = useRef<HTMLTextAreaElement>(null)
  const [showTemplateError, setShowTemplateError] = useState(false)
  const [options, setOptions] =
    useState<Awaited<ReturnType<typeof listCacFactOptions>>>()
  const [optionsError, setOptionsError] = useState(false)
  const [preview, setPreview] =
    useState<Awaited<ReturnType<typeof previewFactTemplate>>>()
  const [previewKey, setPreviewKey] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const source = fact.fact_source
  const template = fact.text_template ?? ''
  const supported = source ? keywords(source) : []
  const tokens = [...template.matchAll(/\{([a-z_]+)\}/g)]
  const invalidKeywords =
    /[{}]/.test(template.replace(/\{[a-z_]+\}/g, '')) ||
    tokens.some((token) => !supported.includes(token[1]))
  const templateError = !template.trim()
    ? 'Enter a fact text template.'
    : invalidKeywords
      ? 'Invalid keywords present. Use the supported keywords listed above.'
      : tokens.length === 0
        ? 'Include at least one supported keyword.'
        : ''
  const key = JSON.stringify([source, fact.text_template])
  useLayoutEffect(() => {
    templateRef.current?.setCustomValidity(source ? templateError : '')
  }, [source, templateError])
  useLayoutEffect(() => {
    const container = containerRef.current
    const wrench = wrenchRef.current
    const settings = panelRef.current
    if (!expanded || !container || !wrench || !settings) return

    function align() {
      if (!container || !wrench || !settings) return
      settings.style.top = `${wrench.getBoundingClientRect().bottom - container.getBoundingClientRect().top}px`
    }

    align()
    const observer = new ResizeObserver(align)
    observer.observe(container)
    observer.observe(wrench)
    return () => observer.disconnect()
  }, [expanded, source?.kind])
  function loadOptions() {
    setOptionsError(false)
    void listCacFactOptions(version ?? null)
      .then(setOptions)
      .catch(() => setOptionsError(true))
  }
  async function loadPreview() {
    if (!source) return
    if (templateError) {
      templateRef.current?.reportValidity()
      return
    }
    setBusy(true)
    setError('')
    setPreview(undefined)
    setPreviewKey(key)
    try {
      setPreview(
        await previewFactTemplate(source, fact.text_template ?? '', version),
      )
    } catch (failure) {
      setError(
        failure instanceof Error
          ? failure.message
          : 'Could not resolve the fact.',
      )
    } finally {
      setBusy(false)
    }
  }
  const wrench = (
    <button
      ref={wrenchRef}
      type="button"
      className="cms-connection-wrench"
      aria-controls={panel}
      aria-expanded={expanded}
      data-state={source ? 'active' : 'unconnected'}
      aria-label={fact.fact_role + ' fact connection'}
      onClick={() => {
        if (!expanded && source?.kind === 'cac' && !options) loadOptions()
        setExpanded(!expanded)
      }}
    >
      <svg width="36" height="36" viewBox="0 0 24 24" aria-hidden="true">
        <path d="M14.7 6.3a5 5 0 0 0-6.2 6.2l-5 5a2.1 2.1 0 0 0 3 3l5-5a5 5 0 0 0 6.2-6.2l-3 3-3-3z" />
      </svg>
    </button>
  )
  return (
    <div ref={containerRef} className="cms-fact-connection">
      {source ? (
        <div className="ui-field-label">
          <span>Connected fact text</span>
          {wrench}
        </div>
      ) : (
        children(wrench)
      )}
      <div
        ref={panelRef}
        id={panel}
        hidden={!expanded}
        className="admin-card cms-fact-connection-panel"
        aria-label="Fact connection settings"
      >
        {!source ? (
          sources.map((option) => (
            <div className="ui-field-label" key={option.initial.kind}>
              <Button
                variant="secondary"
                onClick={() => {
                  if (option.initial.kind === 'cac' && !options) loadOptions()
                  onChange({ fact_source: option.initial, text_template: '' })
                }}
              >
                Connect {option.label}
              </Button>
              <FieldInfo label={option.label} text={option.description} />
            </div>
          ))
        ) : (
          <>
            {source.kind === 'cac' && (
              <>
                <SelectField
                  label="CAC service fact"
                  value={
                    'service_key' in source
                      ? source.service_key
                        ? source.service_key + '|' + source.fact_key
                        : ''
                      : '|legacy'
                  }
                  onChange={(event) => {
                    const [service_key, fact_key] = event.target.value
                      .split('|')
                      .map((part) => part ?? '')
                    if (!service_key || fact_key === 'legacy') return
                    onChange({
                      fact_source: { kind: 'cac', service_key, fact_key },
                    })
                  }}
                >
                  <option value="">Choose a service fact</option>
                  {!('service_key' in source) && (
                    <option value="|legacy">
                      Pinned statistic (choose a fact to follow the latest year)
                    </option>
                  )}
                  {options?.map((option) => (
                    <option
                      value={option.service_key + '|' + option.fact_key}
                      key={option.service_key + '|' + option.fact_key}
                    >
                      {option.title}
                      {option.year ? ' · ' + option.year : ''}
                    </option>
                  ))}
                </SelectField>
                {optionsError && (
                  <Button variant="text" inspection onClick={loadOptions}>
                    Retry loading CAC facts
                  </Button>
                )}
                {options?.length === 0 && (
                  <p>No CAC service facts are available.</p>
                )}
              </>
            )}
            {source.kind === 'cpi' && (
              <TextField
                label="BLS CPI series ID"
                labelAction={
                  <a
                    href="https://download.bls.gov/pub/time.series/cu/cu.series"
                    target="_blank"
                    rel="noreferrer"
                  >
                    (BLS series list)
                  </a>
                }
                placeholder="ex. CUUR0000SA0"
                value={source.series}
                onChange={(event) =>
                  onChange({
                    fact_source: {
                      kind: 'cpi',
                      series: event.target.value.toUpperCase().trim(),
                    },
                  })
                }
              />
            )}
            {source.kind === 'eia' && (
              <p>Georgia residential monthly electricity amount per customer</p>
            )}
            {source.kind === 'acs' && (
              <>
                <SelectField
                  label="Predefined ACS binding"
                  value={String(
                    presets.findIndex(
                      ([, preset]) =>
                        preset.table === source.table &&
                        preset.average === source.average &&
                        preset.numerator.join(',') ===
                          source.numerator.join(',') &&
                        preset.denominator.join(',') ===
                          source.denominator.join(',') &&
                        preset.subtract.join(',') === source.subtract.join(','),
                    ),
                  )}
                  onChange={(event) => {
                    const preset = presets[Number(event.target.value)]
                    if (preset)
                      onChange({
                        fact_source: {
                          ...preset[1],
                          geography: source.geography,
                        },
                      })
                  }}
                >
                  <option value="-1">Custom binding</option>
                  {presets.map(([name], index) => (
                    <option value={index} key={name}>
                      {name}
                    </option>
                  ))}
                </SelectField>
                {expanded && (
                  <AcsLocation
                    geography={source.geography ?? defaultGeography}
                    onChange={(geography) =>
                      onChange({ fact_source: { ...source, geography } })
                    }
                  />
                )}
                <TextField
                  label="ACS table"
                  labelAction={
                    <a
                      href="https://api.census.gov/data/2024/acs/acs5/groups.html"
                      target="_blank"
                      rel="noreferrer"
                    >
                      (Census table list)
                    </a>
                  }
                  placeholder="ex. B25070"
                  hint="Open a table’s selected variables list to find the estimate cells. For B25070_007E, enter 7 in the cell list."
                  value={source.table}
                  onChange={(event) =>
                    onChange({
                      fact_source: {
                        ...source,
                        table: event.target.value.trim().toUpperCase(),
                      },
                    })
                  }
                />
                <label>
                  <input
                    type="checkbox"
                    disabled={readOnly}
                    checked={source.average}
                    onChange={(event) =>
                      onChange({
                        fact_source: {
                          ...source,
                          average: event.target.checked,
                          ...(event.target.checked && {
                            denominator: [],
                            subtract: [],
                          }),
                        },
                      })
                    }
                  />{' '}
                  Use published average
                </label>
                <div className="cms-acs-fraction">
                  <AcsCells
                    label={source.average ? 'Estimate cell' : 'Numerator cells'}
                    cells={source.numerator}
                    onChange={(numerator) =>
                      onChange({ fact_source: { ...source, numerator } })
                    }
                  />
                  {!source.average && (
                    <div className="cms-acs-denominator">
                      <AcsCells
                        label="Denominator cells"
                        cells={source.denominator}
                        onChange={(denominator) =>
                          onChange({ fact_source: { ...source, denominator } })
                        }
                      />
                      <span aria-hidden="true">−</span>
                      <AcsCells
                        label="Exclusion cells"
                        cells={source.subtract}
                        onChange={(subtract) =>
                          onChange({ fact_source: { ...source, subtract } })
                        }
                      />
                    </div>
                  )}
                </div>
              </>
            )}
            <p>
              Supported keywords{' '}
              {supported.map((word) => (
                <code key={word}>{'{' + word + '} '}</code>
              ))}
            </p>
            <TextAreaField
              label="Fact text template"
              labelAction={
                invalidKeywords && (
                  <span
                    className="cms-template-keyword-warning"
                    role="img"
                    aria-label="Invalid keywords present"
                    tabIndex={0}
                  >
                    <span aria-hidden="true">!</span>
                    <span
                      className="cms-template-keyword-tooltip"
                      aria-hidden="true"
                    >
                      Invalid keywords present
                    </span>
                  </span>
                )
              }
              ref={templateRef}
              required
              aria-invalid={invalidKeywords || undefined}
              error={showTemplateError ? templateError : undefined}
              value={template}
              maxLength={20000}
              onInvalid={(event) => {
                event.preventDefault()
                setShowTemplateError(true)
                setExpanded(true)
                requestAnimationFrame(() => templateRef.current?.focus())
              }}
              onChange={(event) =>
                onChange({ text_template: event.target.value })
              }
            />
            <Button
              variant="secondary"
              onClick={() => {
                setShowTemplateError(false)
                onChange({ fact_source: null, text_template: null })
              }}
            >
              Disconnect
            </Button>
          </>
        )}
      </div>
      {source ? (
        <>
          <Button
            variant="secondary"
            loading={busy}
            onClick={() => void loadPreview()}
          >
            Preview resolved text
          </Button>
          {previewKey === key &&
            (error ? (
              <p role="alert">{error}</p>
            ) : preview === null ? (
              <p role="status">
                No usable reading is available for this source.
              </p>
            ) : (
              preview && (
                <div role="status">
                  <p>{preview.display_text}</p>
                  {source.kind === 'acs' && preview.evidence?.geography && (
                    <p>{preview.evidence.geography}</p>
                  )}
                  <a href={preview.source_url}>
                    Source · {preview.reporting_period}
                  </a>
                </div>
              )
            ))}
        </>
      ) : null}
    </div>
  )
}
