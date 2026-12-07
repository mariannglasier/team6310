import type { CSSProperties } from 'react'
import banana from '../../../assets/explorer/food-items/banana.png'
import bread from '../../../assets/explorer/food-items/bread.png'
import cereal from '../../../assets/explorer/food-items/cereal.png'
import eggs from '../../../assets/explorer/food-items/eggs.png'
import juice from '../../../assets/explorer/food-items/juice.png'
import milk from '../../../assets/explorer/food-items/milk.png'
import pasta from '../../../assets/explorer/food-items/pasta.png'
import { FoodShopper } from './FoodShopper'
import type { ResolvedHotspot } from './sceneHotspots'

/** Pixel geometry of `food-shelf.png` (1280 × 720) and its cut-out items. */
const ART_WIDTH = 1280
const ART_HEIGHT = 720
const CART_SCALE = 0.7
const ARC_PEAK_Y = 110
/** Area the shopper and cart occupy, as [left, top, right, bottom]. */
/**
 * Artwork bounds for the shopper SVG. Extra space above the hair keeps her
 * head clear of the rounded scene corner without distorting the figure.
 */
const SHOPPER_BOX = [57, 70, 586, 633] as const

/** The cart basket's top rim runs from (301, 344) to (583, 361). */
function rimY(x: number) {
  return 361 - (583 - x) * 0.06
}

type ShelfItem = {
  src: string
  /** Shelf position as [left, top, right, bottom] in artwork pixels. */
  box: [number, number, number, number]
  /** Horizontal center of the item once it sits in the basket. */
  cartX: number
}

/** Back-to-front order, so shorter items sit in front of taller ones. */
const SHELF_ITEMS: Record<string, ShelfItem> = {
  'cac-households': { src: cereal, box: [611, 289, 718, 420], cartX: 535 },
  'cac-visits': { src: milk, box: [735, 284, 808, 420], cartX: 488 },
  'cac-meals': { src: juice, box: [617, 457, 675, 588], cartX: 450 },
  snap: { src: pasta, box: [791, 131, 880, 244], cartX: 412 },
  'cac-pounds': { src: bread, box: [1016, 168, 1140, 244], cartX: 355 },
  'us-food': { src: banana, box: [664, 139, 780, 244], cartX: 380 },
  'atl-food': { src: eggs, box: [891, 190, 1009, 244], cartX: 490 },
}

const pctX = (px: number) => `${(px / ART_WIDTH) * 100}%`
const pctY = (px: number) => `${(px / ART_HEIGHT) * 100}%`
/** `cqi` is 1% of the frame width, so it works for both axes. */
const cqi = (px: number) => `${(px / ART_WIDTH) * 100}cqi`

export function FoodCart({
  hotspots,
  reviewed,
  landingId,
  onLanded,
}: {
  hotspots: readonly ResolvedHotspot[]
  reviewed: ReadonlySet<string>
  landingId: string | null
  onLanded: () => void
}) {
  const present = new Map(hotspots.map((hotspot) => [hotspot.slotId, hotspot]))
  const inCart = Object.entries(SHELF_ITEMS).filter(([slotId]) => {
    const hotspot = present.get(slotId)
    return hotspot !== undefined && reviewed.has(hotspot.id)
  })

  const complete =
    hotspots.length > 0 && hotspots.every((hotspot) => reviewed.has(hotspot.id))

  return (
    <div className="food-cart" aria-hidden="true">
      <div className="food-shopper" data-leaving={complete ? 'true' : 'false'}>
        <FoodShopper
          box={SHOPPER_BOX}
          style={{
            left: pctX(SHOPPER_BOX[0]),
            top: pctY(SHOPPER_BOX[1]),
            width: pctX(SHOPPER_BOX[2] - SHOPPER_BOX[0]),
            height: pctY(SHOPPER_BOX[3] - SHOPPER_BOX[1]),
          }}
        />
        {inCart.map(([slotId, item]) => {
          const [left, top, right, bottom] = item.box
          const width = (right - left) * CART_SCALE
          const height = (bottom - top) * CART_SCALE
          const cartTop = rimY(item.cartX) + height * 0.4 - height
          const flying = present.get(slotId)?.id === landingId
          const motion = {
            '--dx': cqi((left + right) / 2 - item.cartX),
            '--dy': cqi((top + bottom) / 2 - (cartTop + height / 2)),
            '--peak': cqi(ARC_PEAK_Y - (cartTop + height / 2)),
            '--s0': String(1 / CART_SCALE),
          } as CSSProperties
          return (
            <span
              key={`item-${slotId}`}
              className={flying ? 'food-flyer is-flying' : 'food-flyer'}
              data-slot={slotId}
              onAnimationEnd={(event) => {
                if (event.target === event.currentTarget) onLanded()
              }}
            >
              <span
                className="food-flyer__x"
                style={{
                  ...motion,
                  left: pctX(item.cartX - width / 2),
                  top: pctY(cartTop),
                  width: pctX(width),
                  height: pctY(height),
                }}
              >
                <img className="food-flyer__item" src={item.src} alt="" />
              </span>
            </span>
          )
        })}
      </div>
    </div>
  )
}
