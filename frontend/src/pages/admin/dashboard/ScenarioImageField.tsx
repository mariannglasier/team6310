import { useEffect, useState } from 'react'
import { Button } from '../../../components/ui/Button'
import { imageTypes, validateImage } from '../../../services/imageStorage'
import { scenarioImageUrl } from '../../../services/scenarioImages'

export function ScenarioImageField({
  path,
  file,
  onChange,
  onRemove,
  readOnly = false,
}: {
  path?: string | null
  file?: File
  onChange: (file: File) => void
  onRemove: () => void
  readOnly?: boolean
}) {
  const [preview, setPreview] = useState<{
    source: string | File
    url: string
  }>()
  const [error, setError] = useState('')
  const localUrl = preview?.source instanceof File ? preview.url : undefined
  useEffect(() => {
    if (localUrl) return () => URL.revokeObjectURL(localUrl)
  }, [localUrl])
  useEffect(() => {
    if (file || !path) return
    let active = true
    void scenarioImageUrl(path).then(
      (url) => {
        if (active) setPreview({ source: path, url })
      },
      () => undefined,
    )
    return () => {
      active = false
    }
  }, [file, path])
  const url =
    preview && preview.source === (file ?? path) ? preview.url : undefined

  return (
    <div className="cms-scenario-image">
      <label className="ui-field">
        <span>Scenario image (optional)</span>
        <input
          type="file"
          disabled={readOnly}
          accept={imageTypes}
          onChange={(event) => {
            const next = event.currentTarget.files?.[0]
            event.currentTarget.value = ''
            if (!next) return
            try {
              validateImage(next)
              setPreview({ source: next, url: URL.createObjectURL(next) })
              onChange(next)
              setError('')
            } catch (cause) {
              setError(
                cause instanceof Error
                  ? cause.message
                  : 'Unable to select the image.',
              )
            }
          }}
        />
        <span className="ui-field__hint">PNG, JPEG, or WebP, up to 5 MB.</span>
      </label>
      {error && <p role="alert">{error}</p>}
      {url && (
        <img
          className="cms-scenario-image__preview"
          src={url}
          alt="Scenario image preview"
        />
      )}
      {!readOnly && (file || path) && (
        <Button
          variant="secondary"
          onClick={() => {
            setError('')
            onRemove()
          }}
        >
          Remove scenario image
        </Button>
      )}
    </div>
  )
}
