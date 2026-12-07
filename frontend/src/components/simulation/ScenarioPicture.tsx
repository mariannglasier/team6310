import { useEffect, useState } from 'react'
import {
  loadScenarioImage,
  scenarioImageUrl,
} from '../../services/scenarioImages'

export function ScenarioPicture({
  scenarioId,
  versionId,
  imagePath,
}: {
  scenarioId?: string
  versionId?: string
  imagePath?: string | null
}) {
  const key = JSON.stringify([scenarioId, versionId, imagePath])
  const [image, setImage] = useState<{ key: string; url: string }>()
  useEffect(() => {
    const request = imagePath
      ? scenarioImageUrl(imagePath)
      : scenarioId && versionId
        ? loadScenarioImage(scenarioId, versionId)
        : null
    if (!request) return
    let active = true
    void request.then(
      (url) => {
        if (active && url) setImage({ key, url })
      },
      () => undefined,
    )
    return () => {
      active = false
    }
  }, [key, scenarioId, versionId, imagePath])
  if (image?.key !== key) return null
  return (
    <img
      className="scenario-picture"
      src={image.url}
      alt=""
      onError={() => setImage(undefined)}
    />
  )
}
