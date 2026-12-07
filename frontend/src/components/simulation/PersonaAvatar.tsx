import { useEffect, useState } from 'react'
import { personaImageUrl } from '../../services/personaImages'
import { personaIllustrations, avatarKey } from './avatars'

// Decorative artwork: the adjacent persona name carries the meaning.
export function PersonaAvatar({
  name,
  imagePath,
  previewUrl,
  variant = 'household',
}: {
  name: string
  imagePath?: string | null
  previewUrl?: string
  variant?: 'household' | 'profile'
}) {
  const [resolved, setResolved] = useState<{ path: string; url: string }>()
  const [failedPath, setFailedPath] = useState<string | null>(null)

  useEffect(() => {
    if (!imagePath || previewUrl) return
    let active = true
    void personaImageUrl(imagePath)
      .then((url) => {
        if (!active) return
        setResolved({ path: imagePath, url })
      })
      .catch(() => {
        if (!active) return
        setFailedPath(imagePath)
      })
    return () => {
      active = false
    }
  }, [imagePath, previewUrl])

  const key = avatarKey(name)
  const custom =
    previewUrl ??
    (resolved && resolved.path === imagePath ? resolved.url : undefined)
  // Keep the tone background while a custom upload resolves so the bundled
  // SVG does not flash before the published photo appears.
  if (imagePath && !previewUrl && !custom && failedPath !== imagePath) {
    return (
      <span
        className="persona-avatar persona-avatar--pending"
        aria-hidden="true"
      />
    )
  }

  return (
    <img
      className={`persona-avatar persona-avatar--${custom ? 'custom' : key}`}
      src={
        custom ||
        `${personaIllustrations[key].src}${variant === 'profile' ? '#profile' : ''}`
      }
      onError={
        custom && !previewUrl && imagePath
          ? () => {
              setResolved(undefined)
              setFailedPath(imagePath)
            }
          : undefined
      }
      alt=""
      aria-hidden="true"
      draggable={false}
    />
  )
}
