import { useEffect, useState } from 'react'
import { scenarioDescription, scenarioProse } from '../lib/gameplayText'
import { loadInterviewDescription } from '../services/scenarioContent'

export function useInterviewDescription(
  versionId: string | null | undefined,
  personaId: string | null | undefined,
  followUp: boolean,
  supportEnabled: boolean,
) {
  const key =
    versionId && personaId ? [versionId, personaId, followUp].join(':') : null
  const [saved, setSaved] = useState<{
    key: string
    content: Awaited<ReturnType<typeof loadInterviewDescription>>
  }>()
  useEffect(() => {
    if (!key || !versionId || !personaId) return
    let active = true
    void loadInterviewDescription(versionId, personaId, followUp).then(
      (content) => {
        if (active) setSaved({ key, content })
      },
      () => {
        if (active) setSaved({ key, content: null })
      },
    )
    return () => {
      active = false
    }
  }, [key, versionId, personaId, followUp])

  const content = saved?.key === key ? saved?.content : null
  return {
    description: content?.description
      ? scenarioProse(scenarioDescription(content.description, supportEnabled))
      : undefined,
    imageSource:
      content && versionId
        ? { scenarioId: content.scenarioId, versionId }
        : undefined,
  }
}
