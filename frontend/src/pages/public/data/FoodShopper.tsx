import type { CSSProperties } from 'react'

const SKIN = '#c98a5e'
const HAIR = '#2f1f17'
const LINE = '#2b2b2b'
const MUSTARD = '#e8b04b'
const MUSTARD_DARK = '#c98f2e'
const PANTS = '#4f6d8f'
const TEAL = '#5fafa3'
const TEAL_DARK = '#3f8a7e'

const ART_WIDTH = 1280

/**
 * Drawn facing left, then mirrored so she pushes the cart to the right. After
 * mirroring, the rim runs from (301, 344) to (583, 361), as `FoodCart` expects.
 */
const RIM: [number, number, number, number] = [697, 361, 979, 344]
const BASE: [number, number, number, number] = [735, 490, 962, 480]

function lerp(a: number, b: number, t: number) {
  return a + (b - a) * t
}

function Cart() {
  const [tlx, tly, trx, try_] = RIM
  const [blx, bly, brx, bry] = BASE
  const columns = Array.from({ length: 11 }, (_, i) => (i + 1) / 12)
  const rows = [0.25, 0.5, 0.75]
  return (
    <g>
      <path
        d="M950 482 L986 586 M880 488 L900 586"
        stroke={TEAL_DARK}
        strokeWidth="9"
        strokeLinecap="round"
      />
      <path
        d="M786 586 H1004"
        stroke={TEAL_DARK}
        strokeWidth="12"
        strokeLinecap="round"
      />
      {[800, 986].map((cx) => (
        <g key={cx}>
          <circle cx={cx} cy="606" r="16" fill={LINE} />
          <circle cx={cx} cy="606" r="5" fill="#9aa3ad" />
        </g>
      ))}
      <path
        d={`M${tlx} ${tly} L${trx} ${try_} L${brx} ${bry} L${blx} ${bly} Z`}
        fill={TEAL}
        fillOpacity="0.35"
        stroke={TEAL_DARK}
        strokeWidth="6"
        strokeLinejoin="round"
      />
      <g stroke={TEAL_DARK} strokeWidth="3.5">
        {columns.map((t) => (
          <path
            key={`c${t}`}
            d={`M${lerp(tlx, trx, t)} ${lerp(tly, try_, t)} L${lerp(blx, brx, t)} ${lerp(bly, bry, t)}`}
          />
        ))}
        {rows.map((t) => (
          <path
            key={`r${t}`}
            d={`M${lerp(tlx, blx, t)} ${lerp(tly, bly, t)} L${lerp(trx, brx, t)} ${lerp(try_, bry, t)}`}
          />
        ))}
      </g>
      <path
        d={`M${tlx - 4} ${tly + 1} L${trx + 4} ${try_ - 1}`}
        stroke={TEAL}
        strokeWidth="12"
        strokeLinecap="round"
      />
      <path
        d={`M${trx} ${try_} L1000 312`}
        stroke={TEAL_DARK}
        strokeWidth="9"
        strokeLinecap="round"
      />
      <path
        d="M992 300 L1010 324"
        stroke={LINE}
        strokeWidth="14"
        strokeLinecap="round"
      />
    </g>
  )
}

function Shopper() {
  return (
    <g>
      <ellipse cx="1110" cy="624" rx="96" ry="10" fill="#000" opacity="0.08" />
      <path
        d="M1092 410 L1060 598 M1128 410 L1168 598"
        stroke={PANTS}
        strokeWidth="38"
        strokeLinecap="round"
      />
      <ellipse cx="1050" cy="610" rx="28" ry="13" fill={LINE} />
      <ellipse cx="1180" cy="610" rx="28" ry="13" fill={LINE} />
      <path
        d="M1068 296 Q1036 336 1004 322"
        fill="none"
        stroke={MUSTARD_DARK}
        strokeWidth="26"
        strokeLinecap="round"
      />
      <path
        d="M1046 196 Q1036 286 1062 312 L1160 312 Q1186 286 1176 196 Z"
        fill={HAIR}
      />
      <rect x="1096" y="236" width="28" height="42" rx="8" fill={SKIN} />
      <path
        d="M1060 286 Q1110 256 1160 286 Q1172 352 1162 420 L1058 420 Q1048 352 1060 286 Z"
        fill={MUSTARD}
      />
      <path d="M1096 272 L1110 292 L1124 272 Z" fill={SKIN} />
      <path
        d="M1058 420 H1162"
        stroke={MUSTARD_DARK}
        strokeWidth="8"
        strokeLinecap="round"
      />
      <path
        d="M1150 296 Q1086 352 1012 320"
        fill="none"
        stroke={MUSTARD}
        strokeWidth="26"
        strokeLinecap="round"
      />
      <circle cx="1000" cy="314" r="14" fill={SKIN} />
      <ellipse cx="1110" cy="194" rx="70" ry="72" fill={HAIR} />
      <ellipse cx="1110" cy="206" rx="50" ry="54" fill={SKIN} />
      <path
        d="M1058 200 Q1056 146 1112 146 Q1166 148 1162 202 Q1146 172 1120 172 Q1100 184 1076 180 Q1062 186 1058 200 Z"
        fill={HAIR}
      />
      <path
        d="M1080 196 q10 -6 20 -1 M1120 195 q10 -5 20 1"
        fill="none"
        stroke={HAIR}
        strokeWidth="4"
        strokeLinecap="round"
      />
      <ellipse cx="1092" cy="210" rx="5.5" ry="7" fill={LINE} />
      <ellipse cx="1128" cy="210" rx="5.5" ry="7" fill={LINE} />
      <circle cx="1094" cy="207.5" r="2" fill="#fff" />
      <circle cx="1130" cy="207.5" r="2" fill="#fff" />
      <path
        d="M1106 220 q4 5 8 0"
        fill="none"
        stroke="#9a6440"
        strokeWidth="2.5"
        strokeLinecap="round"
      />
      <path
        d="M1096 232 q14 14 28 0"
        fill="none"
        stroke={LINE}
        strokeWidth="3.5"
        strokeLinecap="round"
      />
      <circle cx="1078" cy="228" r="8" fill="#f29b8c" opacity="0.55" />
      <circle cx="1142" cy="228" r="8" fill="#f29b8c" opacity="0.55" />
    </g>
  )
}

/**
 * A woman pushing a shopping cart, in artwork pixels so the cart lines up
 * with the items `FoodCart` tosses into it.
 */
export function FoodShopper({
  box,
  style,
}: {
  box: readonly [number, number, number, number]
  style: CSSProperties
}) {
  const [left, top, right, bottom] = box
  return (
    <svg
      className="food-shopper__art"
      viewBox={`${left} ${top} ${right - left} ${bottom - top}`}
      style={style}
    >
      <g transform={`translate(${ART_WIDTH} 0) scale(-1 1)`}>
        <Cart />
        <Shopper />
      </g>
    </svg>
  )
}
