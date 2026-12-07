import { useEffect, useState } from 'react'
import {
  personaImageUrl,
  personaImageUrlTtlSeconds,
} from '../../services/personaImages'

// Decorative artwork: the adjacent persona name carries the meaning.
export function PersonaAvatar({
  imagePath,
  previewUrl,
}: {
  imagePath?: string | null
  previewUrl?: string
}) {
  const [resolved, setResolved] = useState<{ path: string; url: string }>()
  useEffect(() => {
    if (!imagePath || previewUrl) return
    let active = true
    let refresh: number | undefined
    const path = imagePath

    async function renew() {
      let delay = (personaImageUrlTtlSeconds - 300) * 1000
      try {
        const url = await personaImageUrl(path)
        if (active) setResolved({ path, url })
      } catch {
        // Keep any current image while a temporary signing failure recovers.
        delay = 30_000
      }
      if (active) refresh = window.setTimeout(renew, delay)
    }

    void renew()
    return () => {
      active = false
      window.clearTimeout(refresh)
    }
  }, [imagePath, previewUrl])

  const custom =
    previewUrl ?? (resolved?.path === imagePath ? resolved?.url : undefined)
  if (!custom) return null
  return (
    <img
      className="persona-avatar persona-avatar--custom"
      src={custom}
      onError={custom && !previewUrl ? () => setResolved(undefined) : undefined}
      alt=""
      aria-hidden="true"
      draggable={false}
    />
  )
}
