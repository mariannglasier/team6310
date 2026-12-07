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
    description: string | null
  }>()
  useEffect(() => {
    if (!key || !versionId || !personaId) return
    let active = true
    void loadInterviewDescription(versionId, personaId, followUp).then(
      (description) => {
        if (active) setSaved({ key, description })
      },
      () => {
        if (active) setSaved({ key, description: null })
      },
    )
    return () => {
      active = false
    }
  }, [key, versionId, personaId, followUp])

  return saved?.key === key && saved.description
    ? scenarioProse(scenarioDescription(saved.description, supportEnabled))
    : undefined
}
