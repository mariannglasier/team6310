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
  useEffect(() => {
    if (!imagePath || previewUrl) return
    let active = true
    void personaImageUrl(imagePath)
      .then((url) => {
        if (active) setResolved({ path: imagePath, url })
      })
      .catch(() => {
        if (active) setResolved(undefined)
      })
    return () => {
      active = false
    }
  }, [imagePath, previewUrl])

  const key = avatarKey(name)
  const custom =
    previewUrl ?? (resolved?.path === imagePath ? resolved?.url : undefined)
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
