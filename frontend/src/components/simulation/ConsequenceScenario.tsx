import { useEffect, useState } from 'react'
import { scenarioDescription } from '../../lib/gameplayText'
import { loadConsequenceScenario } from '../../services/scenarioContent'
import type { Scenario } from '../../types/domain'
import type { LoadedPlaythrough } from '../../types/playthrough'
import { DecisionRecap } from './DecisionRecap'

export function ConsequenceScenario({
  run,
  popupId,
}: {
  run: LoadedPlaythrough
  popupId: string
}) {
  const { id, versionId, currentDay, supportEnabled } = run
  const dayKey = `${id}:${versionId}:${currentDay}`
  const [preview, setPreview] = useState<{
    dayKey: string
    scenario: Scenario
  } | null>(null)
  useEffect(() => {
    if (!versionId) return
    let active = true
    void loadConsequenceScenario(id, popupId, versionId)
      .then((scenario) => {
        if (active && scenario) setPreview({ dayKey, scenario })
      })
      .catch(() => {
        // The day heading remains available if the visual preview cannot load.
      })
    return () => {
      active = false
    }
  }, [dayKey, id, popupId, versionId])

  if (preview?.dayKey !== dayKey) return <h2>Day {currentDay}</h2>
  return (
    <DecisionRecap
      title={preview.scenario.title}
      description={scenarioDescription(
        preview.scenario.description,
        supportEnabled === true,
      )}
      day={currentDay ?? 1}
    />
  )
}
