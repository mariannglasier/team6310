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
  const [ready, setReady] = useState(() => !imagePath || Boolean(previewUrl))

  useEffect(() => {
    if (!imagePath || previewUrl) {
      setResolved(undefined)
      setReady(true)
      return
    }
    let active = true
    setReady(false)
    void personaImageUrl(imagePath)
      .then((url) => {
        if (!active) return
        setResolved({ path: imagePath, url })
        setReady(true)
      })
      .catch(() => {
        if (!active) return
        setResolved(undefined)
        setReady(true)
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
  if (imagePath && !custom && !ready) {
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
      onError={custom && !previewUrl ? () => setResolved(undefined) : undefined}
      alt=""
      aria-hidden="true"
      draggable={false}
    />
  )
}
