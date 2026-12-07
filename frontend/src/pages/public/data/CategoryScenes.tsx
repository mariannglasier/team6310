import foodArt from '../../../assets/explorer/food-shelf.png'
import { ClosetScene } from './ClosetScene'
import { MoneyJarScene } from './MoneyJarScene'
import { NeighborhoodScene } from './NeighborhoodScene'
import { PlayroomScene } from './PlayroomScene'
import type { CategoryId } from './dataExplorerContent'
import type { ResolvedHotspot } from './sceneHotspots'

const SCENE_ART: Partial<Record<CategoryId, { src: string; alt: string }>> = {
  food: {
    src: foodArt,
    alt: 'A woman with a shopping cart beside stocked grocery shelves',
  },
}
export function CategoryIllustration({
  category,
  hotspots,
  opened,
}: {
  category: CategoryId
  hotspots: readonly ResolvedHotspot[]
  opened: number
}) {
  const complete = hotspots.length > 0 && opened === hotspots.length
  const art = SCENE_ART[category]
  if (art) {
    return (
      <img
        className="scene-art"
        src={art.src}
        alt={art.alt}
        width={1280}
        height={720}
      />
    )
  }
  switch (category) {
    case 'housing':
      return <NeighborhoodScene arrived={complete} />
    case 'food':
    case 'employment':
      return null
    case 'clothing':
      return <ClosetScene complete={complete} />
    case 'youth':
      return <PlayroomScene complete={complete} />
    case 'finances':
      return <MoneyJarScene opened={opened} total={hotspots.length} />
  }
}
