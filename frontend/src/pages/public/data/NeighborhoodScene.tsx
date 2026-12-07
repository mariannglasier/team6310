const LINE = '#2b2b2b'
const SKIN = '#e3a77f'
const HAIR = '#2b211c'
const PANE = '#cfe8f0'
const MUSTARD = '#e8b04b'
const LEAF = '#7fb069'
const LEAF_DARK = '#5e9150'

type HouseStyle = {
  x: number
  base: number
  width: number
  wall: number
  roof: number
  wallFill: string
  roofFill: string
  door: string
  chimney?: boolean
  round?: boolean
}

/** Back row: community statistics. Front row: CAC outcomes. */
const BACK_ROW: HouseStyle[] = [
  {
    x: 70,
    base: 176,
    width: 96,
    wall: 66,
    roof: 40,
    wallFill: '#f6c453',
    roofFill: '#c98f2e',
    door: '#a84b4c',
    chimney: true,
  },
  {
    x: 195,
    base: 176,
    width: 96,
    wall: 70,
    roof: 36,
    wallFill: '#f4b183',
    roofFill: '#a84b4c',
    door: '#5fafa3',
    round: true,
  },
  {
    x: 320,
    base: 176,
    width: 96,
    wall: 64,
    roof: 44,
    wallFill: '#e07a5f',
    roofFill: '#8a3b2e',
    door: '#f4efe4',
    chimney: true,
  },
  {
    x: 445,
    base: 176,
    width: 96,
    wall: 70,
    roof: 36,
    wallFill: '#7eb6d9',
    roofFill: '#4f6d8f',
    door: '#e8b04b',
  },
  {
    x: 570,
    base: 176,
    width: 96,
    wall: 66,
    roof: 40,
    wallFill: '#7dcea0',
    roofFill: '#3f8a7f',
    door: '#a84b4c',
    round: true,
  },
]

const FRONT_ROW: HouseStyle[] = [
  {
    x: 160,
    base: 282,
    width: 120,
    wall: 74,
    roof: 44,
    wallFill: '#faf7f2',
    roofFill: '#a84b4c',
    door: '#5fafa3',
    chimney: true,
  },
  {
    x: 320,
    base: 282,
    width: 120,
    wall: 74,
    roof: 44,
    wallFill: '#c4a484',
    roofFill: '#7a4a32',
    door: '#f4efe4',
    round: true,
  },
  {
    x: 480,
    base: 282,
    width: 120,
    wall: 74,
    roof: 44,
    wallFill: '#b0b7c3',
    roofFill: '#5d6b7a',
    door: '#e8b04b',
    chimney: true,
  },
]

function House({ style }: { style: HouseStyle }) {
  const { x, base, width, wall, roof, wallFill, roofFill, door } = style
  const half = width / 2
  const top = base - wall
  const pane = width * 0.17
  const doorWidth = width * 0.2
  const doorHeight = wall * 0.48
  return (
    <g>
      {style.chimney && (
        <rect
          x={x + half * 0.42}
          y={top - roof * 0.9}
          width={width * 0.1}
          height={roof * 0.7}
          fill={roofFill}
        />
      )}
      <rect
        x={x - half}
        y={top}
        width={width}
        height={wall}
        rx="2"
        fill={wallFill}
      />
      <rect
        x={x - half}
        y={base - 6}
        width={width}
        height="6"
        fill="#000"
        opacity="0.08"
      />
      <path
        d={`M${x - half - 8} ${top + 2} L${x} ${top - roof} L${x + half + 8} ${top + 2} Z`}
        fill={roofFill}
        strokeLinejoin="round"
      />
      <path
        d={`M${x - half - 8} ${top + 2} h${width + 16}`}
        stroke="#000"
        strokeWidth="3"
        opacity="0.12"
      />
      {style.round ? (
        <circle
          cx={x}
          cy={top - roof * 0.42}
          r={roof * 0.2}
          fill={PANE}
          stroke="#fff"
          strokeWidth="3"
        />
      ) : (
        <rect
          x={x - roof * 0.18}
          y={top - roof * 0.58}
          width={roof * 0.36}
          height={roof * 0.32}
          fill={PANE}
          stroke="#fff"
          strokeWidth="3"
        />
      )}
      {[-1, 1].map((side) => {
        const cx = x + side * half * 0.56
        const cy = top + wall * 0.34
        return (
          <g key={side}>
            <rect
              x={cx - pane / 2}
              y={cy - pane / 2}
              width={pane}
              height={pane}
              fill={PANE}
              stroke="#fff"
              strokeWidth="3"
            />
            <path
              d={`M${cx} ${cy - pane / 2} V${cy + pane / 2} M${cx - pane / 2} ${cy} H${cx + pane / 2}`}
              stroke="#fff"
              strokeWidth="2"
            />
          </g>
        )
      })}
      <rect
        x={x - doorWidth / 2}
        y={base - doorHeight}
        width={doorWidth}
        height={doorHeight}
        rx="3"
        fill={door}
      />
      <circle
        cx={x + doorWidth * 0.25}
        cy={base - doorHeight / 2}
        r="1.8"
        fill={MUSTARD}
      />
      <rect
        x={x - doorWidth * 0.8}
        y={base - 3}
        width={doorWidth * 1.6}
        height="5"
        rx="2"
        fill="#d9cfbf"
      />
      {[-1, 1].map((side) => (
        <g key={`bush-${side}`}>
          <circle
            cx={x + side * half * 0.72}
            cy={base - 4}
            r={width * 0.09}
            fill={LEAF}
          />
          <circle
            cx={x + side * half * 0.92}
            cy={base - 2}
            r={width * 0.07}
            fill={LEAF_DARK}
          />
        </g>
      ))}
    </g>
  )
}

function Tree({
  x,
  base,
  size = 1,
}: {
  x: number
  base: number
  size?: number
}) {
  return (
    <g transform={`translate(${x} ${base}) scale(${size})`}>
      <rect x="-4" y="-30" width="8" height="30" fill="#8d5a3b" />
      <circle cy="-44" r="22" fill={LEAF} />
      <circle cx="-14" cy="-34" r="14" fill={LEAF_DARK} />
      <circle cx="14" cy="-36" r="15" fill={LEAF} />
    </g>
  )
}

function Fence({ from, to, base }: { from: number; to: number; base: number }) {
  const posts = []
  for (let x = from; x <= to; x += 12) posts.push(x)
  return (
    <g fill="#fff">
      <rect x={from} y={base - 14} width={to - from + 6} height="3" />
      <rect x={from} y={base - 7} width={to - from + 6} height="3" />
      {posts.map((x) => (
        <path key={x} d={`M${x} ${base} v-18 l3 -4 l3 4 v18 Z`} />
      ))}
    </g>
  )
}

function Car() {
  return (
    <g>
      <path d="M18 2 L32 -18 H70 L86 2 Z" fill="#e25b4a" />
      <path d="M26 0 L36 -14 H50 V0 Z" fill={PANE} />
      <path d="M54 0 V-14 H67 L78 0 Z" fill={PANE} />
      <circle cx="61" cy="-6" r="5" fill={SKIN} />
      <path d="M56 -8 q5 -7 10 0" fill={HAIR} />
      <rect x="0" y="0" width="104" height="26" rx="10" fill="#e25b4a" />
      <rect x="96" y="6" width="8" height="6" rx="2" fill="#fbe3a0" />
      <rect x="0" y="8" width="6" height="5" rx="2" fill="#b8402f" />
      <path d="M46 4 v18" stroke="#b8402f" strokeWidth="2" />
      <circle cx="24" cy="26" r="11" fill={LINE} />
      <circle cx="80" cy="26" r="11" fill={LINE} />
      <circle cx="24" cy="26" r="4.5" fill="#d9d9d9" />
      <circle cx="80" cy="26" r="4.5" fill="#d9d9d9" />
    </g>
  )
}

export function NeighborhoodScene({ arrived }: { arrived: boolean }) {
  return (
    <svg
      viewBox="0 0 640 360"
      role="img"
      aria-label="A neighborhood street lined with houses"
    >
      <circle cx="590" cy="44" r="22" fill={MUSTARD} opacity="0.9" />
      <path
        d="M70 46 q10 -16 26 -8 q10 -14 26 -2 q16 0 14 12 Z"
        fill="#fff"
        opacity="0.85"
      />
      <path
        d="M380 34 q8 -12 20 -6 q8 -10 20 -2 q12 0 10 8 Z"
        fill="#fff"
        opacity="0.85"
      />
      <path
        d="M0 150 Q120 110 240 140 T480 132 T640 140 V200 H0 Z"
        fill="#b9d8a6"
        opacity="0.72"
      />
      <rect y="170" width="640" height="190" fill="#a9cf8e" opacity="0.55" />
      <rect y="176" width="640" height="8" fill="#d9cfbf" />
      <Tree x={132} base={176} size={0.8} />
      <Tree x={382} base={176} size={0.8} />
      <Tree x={612} base={176} size={0.7} />
      {BACK_ROW.map((style) => (
        <House key={`back-${style.x}`} style={style} />
      ))}
      <Fence from={20} to={86} base={282} />
      <Fence from={554} to={620} base={282} />
      <Tree x={240} base={284} />
      <Tree x={400} base={284} />
      {FRONT_ROW.map((style) => (
        <House key={`front-${style.x}`} style={style} />
      ))}
      <rect y="286" width="640" height="8" fill="#d9cfbf" />
      <rect y="294" width="640" height="66" fill="#8a8f96" />
      <path
        d="M0 327 H640"
        stroke="#fff"
        strokeWidth="4"
        strokeDasharray="26 18"
      />
      <g className="housing-car" data-arrived={arrived ? 'true' : 'false'}>
        <g transform="translate(-120 300)">
          <Car />
        </g>
      </g>
    </svg>
  )
}
