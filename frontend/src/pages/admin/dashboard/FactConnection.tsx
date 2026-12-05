import { useId, useLayoutEffect, useRef, useState } from 'react'
import { Button } from '../../../components/ui/Button'
import { FieldInfo } from '../../../components/ui/FieldInfo'
import {
  SelectField,
  TextAreaField,
  TextField,
} from '../../../components/ui/FormFields'
import {
  listFactServiceOptions,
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
      'Choose a published statistic from the CAC service facts registry.',
    initial: { kind: 'cac', id: '' },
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
      'Choose a preset or enter Census ACS five-year table cells for Sandy Springs.',
    initial: acs('', [], []),
  },
  {
    label: 'EIA',
    description:
      'Uses Georgia residential electricity revenue and customer counts to estimate the monthly amount per customer.',
    initial: { kind: 'eia' },
  },
] satisfies { label: string; description: string; initial: FactSource }[]

function keywords(source: FactSource) {
  switch (source.kind) {
    case 'cac':
      return ['value', 'unit', 'period']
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
  children,
}: {
  fact: CmsFact
  onChange: (patch: Partial<CmsFact>) => void
  children: (wrench: React.ReactNode) => React.ReactNode
}) {
  const panel = useId()
  const [expanded, setExpanded] = useState(false)
  const containerRef = useRef<HTMLDivElement>(null)
  const wrenchRef = useRef<HTMLButtonElement>(null)
  const panelRef = useRef<HTMLDivElement>(null)
  const [options, setOptions] =
    useState<Awaited<ReturnType<typeof listFactServiceOptions>>>()
  const [optionsError, setOptionsError] = useState(false)
  const [preview, setPreview] =
    useState<Awaited<ReturnType<typeof previewFactTemplate>>>()
  const [previewKey, setPreviewKey] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const source = fact.fact_source
  const key = JSON.stringify([source, fact.text_template])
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
    void listFactServiceOptions()
      .then(setOptions)
      .catch(() => setOptionsError(true))
  }
  async function loadPreview() {
    if (!source) return
    setBusy(true)
    setError('')
    setPreview(undefined)
    setPreviewKey(key)
    try {
      setPreview(await previewFactTemplate(source, fact.text_template ?? ''))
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
                  value={source.id}
                  onChange={(event) =>
                    onChange({
                      fact_source: { kind: 'cac', id: event.target.value },
                    })
                  }
                >
                  <option value="">Choose a service fact</option>
                  {options?.map((option) => (
                    <option value={option.id} key={option.id}>
                      {option.title}
                      {option.year ? ' · ' + option.year : ''}
                    </option>
                  ))}
                </SelectField>
                {optionsError && (
                  <Button variant="text" onClick={loadOptions}>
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
                    if (preset) onChange({ fact_source: preset[1] })
                  }}
                >
                  <option value="-1">Custom binding</option>
                  {presets.map(([name], index) => (
                    <option value={index} key={name}>
                      {name}
                    </option>
                  ))}
                </SelectField>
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
              {keywords(source).map((word) => (
                <code key={word}>{'{' + word + '} '}</code>
              ))}
            </p>
            <TextAreaField
              label="Fact text template"
              value={fact.text_template ?? ''}
              maxLength={20000}
              onChange={(event) =>
                onChange({ text_template: event.target.value })
              }
            />
            <Button
              variant="secondary"
              onClick={() =>
                onChange({ fact_source: null, text_template: null })
              }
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
