import { useState } from 'react'
import { Button } from '../../../components/ui/Button'
import {
  readFactObservation,
  type CmsFact,
  type CmsFactObservation,
} from '../../../services/cms'

export function FactObservationPreview({
  version,
  scenario,
  fact,
}: {
  version: string
  scenario: string
  fact: CmsFact
}) {
  const [preview, setPreview] = useState<CmsFactObservation>()
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(false)
  async function load() {
    setBusy(true)
    setError(false)
    try {
      setPreview(await readFactObservation(version, scenario, fact.fact_role))
    } catch {
      setError(true)
    } finally {
      setBusy(false)
    }
  }
  return (
    <details className="cms-numerical">
      <summary>Preview source evidence</summary>
      <div className="cms-numerical__fields">
        <p>
          Review the observation and edit the draft fact manually if needed.
        </p>
        <Button variant="secondary" loading={busy} onClick={() => void load()}>
          Load observation preview
        </Button>
        {error && (
          <p role="alert">
            The observation preview could not be loaded. Try again.
          </p>
        )}
        {preview && (
          <>
            <p>
              <strong>Published source edition</strong> ·{' '}
              {preview.published_text ?? 'No corresponding published fact'}
            </p>
            <p>
              <strong>Draft wording</strong> · {fact.display_text}
            </p>
            {preview.sample && (
              <>
                <p>
                  <strong>Observed value</strong> ·{' '}
                  {preview.sample.value.toLocaleString('en-US', {
                    maximumFractionDigits: 2,
                  })}{' '}
                  {preview.sample.unit} · {preview.sample.geography}
                </p>
                <p>
                  <strong>Reporting period</strong> · {preview.sample.period}
                </p>
                <p>
                  <a
                    href={preview.sample.citation}
                    target="_blank"
                    rel="noreferrer"
                  >
                    Open observation citation
                  </a>
                </p>
                <details>
                  <summary>Source evidence</summary>
                  <pre>{JSON.stringify(preview.sample.evidence, null, 2)}</pre>
                </details>
              </>
            )}
            <p role="status">{preview.warning}</p>
          </>
        )}
      </div>
    </details>
  )
}
