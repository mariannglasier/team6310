import { CashRain } from './Celebration'

const SKIN = '#e3a77f'
const HAIR = '#5a3a24'
const LINE = '#2b2b2b'
const TEAL = '#5fafa3'
const TEAL_DARK = '#4a968a'
const CREAM = '#f4efe4'
const MUSTARD = '#e8b04b'
const MUSTARD_DARK = '#c98f2e'
const CASH = '#7dcea0'
const CASH_DARK = '#4f9e74'

/** Jar interior, in scene units. */
const JAR_TOP = 108
const JAR_BOTTOM = 318
const JAR_DEPTH = JAR_BOTTOM - JAR_TOP

/** Bills, matching the marker positions in `sceneHotspots.ts`. */
const TABLE_BILLS = [
  { x: 428, y: 100, angle: -3, amount: '1' },
  { x: 562, y: 100, angle: 2, amount: '5' },
  { x: 428, y: 190, angle: 2, amount: '10' },
  { x: 562, y: 190, angle: -2, amount: '20' },
  { x: 428, y: 280, angle: -2, amount: '50' },
  { x: 562, y: 280, angle: 3, amount: '100' },
] as const

function Cash({
  x,
  y,
  angle = 0,
  scale = 1,
  amount,
}: {
  x: number
  y: number
  angle?: number
  scale?: number
  amount?: string
}) {
  return (
    <g transform={`translate(${x} ${y}) rotate(${angle}) scale(${scale})`}>
      <rect x="-36" y="-18" width="72" height="36" rx="3" fill={CASH} />
      <rect
        x="-31"
        y="-13"
        width="62"
        height="26"
        rx="2"
        fill="none"
        stroke={CASH_DARK}
        strokeWidth="1.5"
      />
      <circle r="9" fill="#e8f6ee" stroke={CASH_DARK} strokeWidth="1.5" />
      <text
        y="4.5"
        textAnchor="middle"
        fontSize="12"
        fontWeight="700"
        fill={CASH_DARK}
      >
        $
      </text>
      {amount && (
        <g fontSize="7" fontWeight="700" fill={CASH_DARK}>
          <text x="-27" y="-4.5">
            {amount}
          </text>
          <text x="27" y="10" textAnchor="end">
            {amount}
          </text>
        </g>
      )}
    </g>
  )
}

function Table() {
  return (
    <g>
      <rect x="0" y="206" width="640" height="154" fill="#e8c39e" />
      <rect x="0" y="200" width="640" height="12" fill="#d4a77a" />
      <path
        d="M0 270 h640 M0 334 h640"
        stroke="#dcb38a"
        strokeWidth="2"
        opacity="0.6"
      />
    </g>
  )
}

function Jar({ fill }: { fill: number }) {
  const drop = JAR_DEPTH * (1 - fill)
  return (
    <g>
      <clipPath id="money-jar-inside">
        <rect x="183" y={JAR_TOP} width="144" height={JAR_DEPTH} rx="24" />
      </clipPath>
      <ellipse cx="255" cy="328" rx="82" ry="7" fill="#d4a77a" />
      <rect x="180" y="100" width="150" height="224" rx="28" fill="#eef7fa" />
      <g clipPath="url(#money-jar-inside)">
        <g className="jar-money" style={{ transform: `translateY(${drop}px)` }}>
          <rect
            x="170"
            y={JAR_TOP + 10}
            width="170"
            height={JAR_DEPTH}
            fill={CASH}
          />
          <path
            d={`M170 ${JAR_TOP + 14} q21 -12 42 0 t42 0 t42 0 t42 0 v12 h-168 Z`}
            fill={CASH}
          />
          {[
            [214, 136, -18],
            [282, 154, 12],
            [226, 196, 8],
            [288, 222, -10],
            [212, 256, 16],
            [276, 292, -6],
          ].map(([x, y, angle]) => (
            <rect
              key={`${x}-${y}`}
              x={x - 30}
              y={y - 14}
              width="60"
              height="28"
              rx="2"
              fill="#9ddcb8"
              stroke={CASH_DARK}
              strokeWidth="1.5"
              transform={`rotate(${angle} ${x} ${y})`}
            />
          ))}
          {[
            [250, 126],
            [196, 176],
            [304, 190],
            [252, 240],
            [300, 270],
          ].map(([cx, cy]) => (
            <circle
              key={`${cx}-${cy}`}
              cx={cx}
              cy={cy}
              r="9"
              fill={MUSTARD}
              stroke={MUSTARD_DARK}
              strokeWidth="2"
            />
          ))}
        </g>
      </g>
      <rect
        x="180"
        y="100"
        width="150"
        height="224"
        rx="28"
        fill="none"
        stroke="#9cc9d6"
        strokeWidth="5"
      />
      <path
        d="M198 130 V290"
        stroke="#fff"
        strokeWidth="8"
        strokeLinecap="round"
        opacity="0.8"
      />
      <rect x="196" y="82" width="118" height="22" rx="6" fill="#9cc9d6" />
      <rect x="188" y="64" width="134" height="22" rx="7" fill={MUSTARD} />
      <rect x="235" y="71" width="40" height="7" rx="3.5" fill={LINE} />
      <rect x="225" y="196" width="60" height="34" rx="6" fill={CREAM} />
      <text
        x="255"
        y="220"
        textAnchor="middle"
        fontSize="20"
        fontWeight="700"
        fill={MUSTARD_DARK}
      >
        $
      </text>
    </g>
  )
}

function Saver() {
  return (
    <g>
      <ellipse cx="95" cy="346" rx="48" ry="6" fill="#d4a77a" />
      <path
        d="M68 222 L66 334 L90 334 L95 254 L100 334 L124 334 L122 222 Z"
        fill="#4f6d8f"
      />
      <path d="M95 236 V252" stroke="#3f5a78" strokeWidth="2" />
      <ellipse cx="76" cy="338" rx="17" ry="8" fill={LINE} />
      <ellipse cx="114" cy="338" rx="17" ry="8" fill={LINE} />
      <path
        d="M70 148 Q54 182 56 214"
        fill="none"
        stroke={TEAL_DARK}
        strokeWidth="18"
        strokeLinecap="round"
      />
      <circle cx="56" cy="220" r="9" fill={SKIN} />
      <rect x="87" y="112" width="16" height="22" rx="5" fill={SKIN} />
      <path
        d="M64 142 Q95 126 126 142 Q134 182 128 230 L62 230 Q56 182 64 142 Z"
        fill={TEAL}
      />
      <path d="M86 132 L95 146 L104 132 Z" fill={SKIN} />
      <rect x="104" y="164" width="14" height="14" rx="2" fill={TEAL_DARK} />
      <path
        d="M120 150 Q150 128 178 92"
        fill="none"
        stroke={TEAL}
        strokeWidth="18"
        strokeLinecap="round"
      />
      <Cash x={232} y={48} angle={-12} scale={0.95} />
      <circle cx="184" cy="84" r="9" fill={SKIN} />
      <circle cx="64" cy="96" r="7" fill={SKIN} />
      <circle cx="126" cy="96" r="7" fill={SKIN} />
      <ellipse cx="95" cy="92" rx="31" ry="33" fill={SKIN} />
      <path
        d="M63 92 Q58 52 95 52 Q132 52 127 92 Q122 72 106 72 Q99 62 88 70 Q72 72 63 92 Z"
        fill={HAIR}
      />
      <circle cx="96" cy="54" r="8" fill={HAIR} />
      <path
        d="M78 84 q6 -4 12 -1 M100 83 q6 -3 12 1"
        fill="none"
        stroke={HAIR}
        strokeWidth="2.6"
        strokeLinecap="round"
      />
      <ellipse cx="84" cy="95" rx="3.6" ry="4.6" fill={LINE} />
      <ellipse cx="106" cy="95" rx="3.6" ry="4.6" fill={LINE} />
      <circle cx="85.2" cy="93.4" r="1.3" fill="#fff" />
      <circle cx="107.2" cy="93.4" r="1.3" fill="#fff" />
      <path
        d="M93 101 q2 3 4 0"
        fill="none"
        stroke="#b87a58"
        strokeWidth="1.6"
        strokeLinecap="round"
      />
      <path d="M84 107 q11 13 22 0 Z" fill="#8a2f2f" />
      <circle cx="74" cy="106" r="5" fill="#f29b8c" opacity="0.6" />
      <circle cx="116" cy="106" r="5" fill="#f29b8c" opacity="0.6" />
    </g>
  )
}

export function MoneyJarScene({
  opened,
  total,
}: {
  opened: number
  total: number
}) {
  const fill = total === 0 ? 0 : opened / total
  return (
    <svg
      viewBox="0 0 640 360"
      role="img"
      aria-label="A person drops cash into a money jar beside a spread of bills"
    >
      <Table />
      <Jar fill={fill} />
      <Saver />
      {TABLE_BILLS.map((bill) => (
        <Cash key={bill.amount} {...bill} scale={1.7} />
      ))}
      {total > 0 && opened === total && <CashRain />}
    </svg>
  )
}
