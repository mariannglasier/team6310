import { Confetti } from './Celebration'

const SKIN = '#c98b62'
const HAIR = '#2b211c'
const LINE = '#2b2b2b'
const FRAME = '#f7b5a7'
const FRAME_DARK = '#e89a8a'
const BACK = '#a84b4c'
const TEAL = '#5fafa3'
const TEAL_DARK = '#3f8a7f'
const CREAM = '#f4efe4'
const MUSTARD = '#e8b04b'
const MUSTARD_DARK = '#c98f2e'
const RED = '#e25b4a'
const BLUE = '#7eb6d9'
const BROWN = '#8d5a3b'

function Bunting() {
  const colors = [FRAME_DARK, TEAL, MUSTARD, BLUE]
  return (
    <g>
      <path
        d="M0 10 Q320 34 640 10"
        fill="none"
        stroke="#c9b8a6"
        strokeWidth="2"
      />
      {Array.from({ length: 15 }, (_, index) => {
        const x = 20 + index * 43
        const t = x / 640
        const y = 10 + 24 * 4 * t * (1 - t)
        return (
          <path
            key={x}
            d={`M${x - 12} ${y} L${x + 12} ${y} L${x} ${y + 22} Z`}
            fill={colors[index % colors.length]}
          />
        )
      })}
    </g>
  )
}

function Window() {
  return (
    <g>
      <rect x="36" y="52" width="112" height="96" rx="6" fill="#fff" />
      <rect x="44" y="60" width="96" height="80" rx="3" fill="#cfe8f0" />
      <circle cx="118" cy="80" r="12" fill={MUSTARD} />
      <path d="M54 112 q8 -12 18 -6 q6 -10 16 -2 q10 0 8 8 Z" fill="#fff" />
      <path d="M92 60 V140 M44 100 H140" stroke="#fff" strokeWidth="5" />
    </g>
  )
}

function Lunchbox() {
  return (
    <g transform="translate(217 102)">
      <path
        d="M-9 -12 q0 -9 9 -9 q9 0 9 9"
        fill="none"
        stroke={MUSTARD_DARK}
        strokeWidth="3.5"
      />
      <rect x="-19" y="-12" width="38" height="26" rx="5" fill={TEAL} />
      <rect x="-19" y="-12" width="38" height="8" rx="4" fill={TEAL_DARK} />
      <rect x="-4" y="-6" width="8" height="6" rx="1.5" fill={MUSTARD} />
    </g>
  )
}

function Books() {
  return (
    <g transform="translate(270 116)">
      <rect x="-20" y="-34" width="11" height="34" rx="2" fill={RED} />
      <rect x="-8" y="-30" width="11" height="30" rx="2" fill={MUSTARD} />
      <rect
        x="5"
        y="-32"
        width="11"
        height="32"
        rx="2"
        fill={BLUE}
        transform="rotate(14 16 0)"
      />
      <path d="M-18 -26 h7 M-6 -22 h7" stroke="#fff" strokeWidth="2" />
    </g>
  )
}

function Teddy() {
  return (
    <g transform="translate(323 104)">
      <circle cx="-10" cy="-20" r="6" fill={BROWN} />
      <circle cx="10" cy="-20" r="6" fill={BROWN} />
      <circle cy="-10" r="13" fill={BROWN} />
      <ellipse cy="12" rx="15" ry="13" fill={BROWN} />
      <ellipse cy="-6" rx="6" ry="4.5" fill="#d9a77e" />
      <circle cx="-5" cy="-13" r="1.8" fill={LINE} />
      <circle cx="5" cy="-13" r="1.8" fill={LINE} />
      <ellipse cy="14" rx="8" ry="7" fill="#d9a77e" />
    </g>
  )
}

function Truck() {
  return (
    <g transform="translate(217 166)">
      <rect x="-22" y="-14" width="28" height="18" rx="3" fill={RED} />
      <path d="M6 -10 h10 l6 8 v6 h-16 Z" fill={MUSTARD} />
      <rect x="9" y="-8" width="7" height="6" rx="1" fill="#cfe8f0" />
      <circle cx="-12" cy="6" r="6" fill={LINE} />
      <circle cx="13" cy="6" r="6" fill={LINE} />
      <circle cx="-12" cy="6" r="2" fill="#ccc" />
      <circle cx="13" cy="6" r="2" fill="#ccc" />
    </g>
  )
}

function Crayons() {
  const tips = [RED, BLUE, '#7dcea0', '#9b7fd1', TEAL]
  return (
    <g transform="translate(270 168)">
      {tips.map((fill, index) => {
        const x = -14 + index * 7
        return (
          <g key={fill}>
            <rect x={x - 2.5} y="-24" width="5" height="16" fill={fill} />
            <path
              d={`M${x - 2.5} -24 L${x} -30 L${x + 2.5} -24 Z`}
              fill={fill}
            />
          </g>
        )
      })}
      <rect x="-19" y="-12" width="38" height="22" rx="2" fill={MUSTARD} />
      <path d="M-19 -2 h38" stroke={MUSTARD_DARK} strokeWidth="2" />
    </g>
  )
}

function Basket() {
  return (
    <g transform="translate(323 168)">
      <circle cx="-8" cy="-12" r="8" fill={RED} />
      <circle cx="7" cy="-14" r="8" fill={BLUE} />
      <circle cx="0" cy="-18" r="7" fill="#7dcea0" />
      <path d="M-20 -8 h40 l-5 20 h-30 Z" fill="#d9a066" />
      <path d="M-18 -1 h36 M-16 6 h32" stroke="#b47d45" strokeWidth="2" />
    </g>
  )
}

function Cubbies() {
  return (
    <g>
      <rect x="178" y="58" width="194" height="144" rx="8" fill={FRAME} />
      {[0, 1, 2].map((col) =>
        [0, 1].map((row) => (
          <rect
            key={`${col}-${row}`}
            x={190 + col * 55}
            y={70 + row * 62}
            width="50"
            height="56"
            rx="3"
            fill={BACK}
          />
        )),
      )}
      <Lunchbox />
      <Books />
      <Teddy />
      <Truck />
      <Crayons />
      <Basket />
    </g>
  )
}

function Hook({ x }: { x: number }) {
  return (
    <path
      d={`M${x} 74 v8 q0 6 6 6`}
      fill="none"
      stroke={MUSTARD_DARK}
      strokeWidth="3"
      strokeLinecap="round"
    />
  )
}

function CoatRail() {
  return (
    <g>
      <rect x="418" y="66" width="190" height="12" rx="4" fill={FRAME_DARK} />
      <Hook x={450} />
      <Hook x={510} />
      <Hook x={570} />
      <g transform="translate(450 124)">
        <path
          d="M-10 -36 q10 -10 20 0"
          fill="none"
          stroke="#b8402f"
          strokeWidth="4"
        />
        <rect x="-20" y="-36" width="40" height="52" rx="12" fill={RED} />
        <rect x="-14" y="-4" width="28" height="18" rx="5" fill="#b8402f" />
        <path d="M-8 2 h16" stroke={MUSTARD} strokeWidth="2.5" />
      </g>
      <g transform="translate(510 82)">
        <path
          d="M-20 10 L-30 28 L-32 72 L-22 74 L-20 46 L-20 88 L20 88 L20 46 L22 74 L32 72 L30 28 L20 10 L8 6 L0 30 L-8 6 Z"
          fill={BLUE}
          stroke="#4f86ab"
          strokeWidth="1.5"
          strokeLinejoin="round"
        />
        <path d="M0 30 V88" stroke="#4f86ab" strokeWidth="1.5" />
        {[46, 62, 78].map((y) => (
          <circle key={y} cx="5" cy={y} r="2.4" fill={MUSTARD} />
        ))}
      </g>
      <g transform="translate(570 90)">
        <path d="M-6 -4 h12 v54 l-6 6 l-6 -6 Z" fill={MUSTARD} />
        <path d="M-6 40 h12 M-6 46 h12" stroke={MUSTARD_DARK} strokeWidth="2" />
        <path d="M-18 -2 q18 -22 36 0 Z" fill={TEAL} />
        <circle cy="-16" r="4" fill={CREAM} />
      </g>
    </g>
  )
}

function Blocks() {
  const blocks: [number, number, string, string][] = [
    [-20, 0, RED, 'A'],
    [4, 0, BLUE, 'B'],
    [-8, -24, MUSTARD, 'C'],
  ]
  return (
    <g transform="translate(190 288)">
      {blocks.map(([x, y, fill, letter]) => (
        <g key={letter}>
          <rect x={x} y={y - 12} width="24" height="24" rx="3" fill={fill} />
          <text
            x={x + 12}
            y={y + 6}
            textAnchor="middle"
            fontSize="15"
            fontWeight="700"
            fill="#fff"
          >
            {letter}
          </text>
        </g>
      ))}
    </g>
  )
}

function BeachBall() {
  return (
    <g transform="translate(300 300)">
      <circle r="20" fill="#fff" />
      <path d="M0 -20 A20 20 0 0 1 20 0 Q8 -4 0 -20 Z" fill={RED} />
      <path d="M20 0 A20 20 0 0 1 0 20 Q4 8 20 0 Z" fill={MUSTARD} />
      <path d="M0 20 A20 20 0 0 1 -20 0 Q-8 4 0 20 Z" fill={BLUE} />
      <path d="M-20 0 A20 20 0 0 1 0 -20 Q-4 -8 -20 0 Z" fill={TEAL} />
      <circle r="4" fill="#fff" />
    </g>
  )
}

function Gift() {
  return (
    <g transform="translate(580 296)">
      <rect x="-26" y="-20" width="52" height="38" rx="3" fill={FRAME_DARK} />
      <rect x="-30" y="-28" width="60" height="12" rx="3" fill={FRAME} />
      <rect x="-5" y="-28" width="10" height="46" fill={MUSTARD} />
      <path
        d="M0 -28 q-18 -16 -20 -4 q0 6 20 4 q18 2 20 -4 q-2 -12 -20 4 Z"
        fill={MUSTARD}
        stroke={MUSTARD_DARK}
        strokeWidth="1.5"
      />
    </g>
  )
}

function Child({ cheering }: { cheering: boolean }) {
  return (
    <g
      className={
        cheering ? 'playroom-child playroom-child--cheer' : 'playroom-child'
      }
      transform="translate(420 300)"
    >
      <g className={cheering ? 'playroom-child__jump' : undefined}>
        <path
          d="M-6 8 L-34 14 M6 8 L30 16"
          stroke="#4f86ab"
          strokeWidth="11"
          strokeLinecap="round"
        />
        <circle cx="-38" cy="14" r="6" fill={RED} />
        <circle cx="34" cy="16" r="6" fill={RED} />
        <path d="M-16 -36 Q0 -46 16 -36 L18 10 L-18 10 Z" fill={MUSTARD} />
        {cheering ? (
          <g>
            <path
              d="M-14 -30 L-26 -54 L-24 -70 M14 -30 L26 -54 L24 -70"
              fill="none"
              stroke={MUSTARD}
              strokeWidth="9"
              strokeLinecap="round"
              strokeLinejoin="round"
            />
            <circle cx="-24" cy="-74" r="5" fill={SKIN} />
            <circle cx="24" cy="-74" r="5" fill={SKIN} />
          </g>
        ) : (
          <g>
            <path
              d="M-14 -30 L-30 -6 M14 -30 L-6 -10"
              stroke={MUSTARD}
              strokeWidth="9"
              strokeLinecap="round"
            />
            <circle cx="-31" cy="-4" r="5" fill={SKIN} />
            <circle cx="-7" cy="-9" r="5" fill={SKIN} />
          </g>
        )}
        <circle cy="-58" r="17" fill={HAIR} />
        <circle cx="1" cy="-54" r="14" fill={SKIN} />
        <path d="M-14 -58 q12 -16 28 -2 q-10 -6 -28 2 Z" fill={HAIR} />
        {cheering ? (
          <g>
            <path
              d="M-7 -54 q3 -4 6 0 M4 -54 q3 -4 6 0"
              fill="none"
              stroke={LINE}
              strokeWidth="1.8"
              strokeLinecap="round"
            />
            <path d="M-3 -48 q5 8 10 0 Z" fill="#8a2f2f" />
          </g>
        ) : (
          <g>
            <circle cx="-4" cy="-54" r="1.8" fill={LINE} />
            <circle cx="7" cy="-54" r="1.8" fill={LINE} />
            <path
              d="M-1 -47 q3 3 6 0"
              fill="none"
              stroke={LINE}
              strokeWidth="1.6"
              strokeLinecap="round"
            />
          </g>
        )}
        <circle cx="-9" cy="-49" r="3" fill="#f29b8c" opacity="0.6" />
        <circle cx="12" cy="-49" r="3" fill="#f29b8c" opacity="0.6" />
      </g>
    </g>
  )
}

function Balloons() {
  const balloons: [number, number, string][] = [
    [392, 150, RED],
    [420, 136, TEAL],
    [448, 152, MUSTARD],
  ]
  return (
    <g className="playroom-balloons" aria-hidden="true">
      {balloons.map(([x, y, fill]) => (
        <g key={fill}>
          <path
            d={`M${x} ${y + 22} Q${x + 4} ${y + 50} 420 226`}
            fill="none"
            stroke="#9a8f84"
            strokeWidth="1.5"
          />
          <ellipse cx={x} cy={y} rx="16" ry="20" fill={fill} />
          <path d={`M${x - 4} ${y + 20} h8 l-4 6 Z`} fill={fill} />
          <ellipse
            cx={x - 5}
            cy={y - 7}
            rx="4"
            ry="6"
            fill="#fff"
            opacity="0.5"
          />
        </g>
      ))}
    </g>
  )
}

export function PlayroomScene({ complete }: { complete: boolean }) {
  return (
    <svg
      viewBox="0 0 640 360"
      role="img"
      aria-label={
        complete
          ? 'A child cheers with balloons in a daycare playroom'
          : 'A daycare playroom with toys on the shelves and the rug'
      }
      data-complete={complete ? 'true' : 'false'}
    >
      <rect y="232" width="640" height="128" fill="#f2d9b8" opacity="0.78" />
      <rect y="228" width="640" height="8" fill="#e6c49c" />
      <Bunting />
      <Window />
      <Cubbies />
      <CoatRail />
      <ellipse cx="350" cy="302" rx="200" ry="44" fill={FRAME} />
      <ellipse
        cx="350"
        cy="302"
        rx="176"
        ry="34"
        fill="none"
        stroke="#fff"
        strokeWidth="3"
        strokeDasharray="10 8"
      />
      <Blocks />
      <BeachBall />
      <Balloons />
      <Child cheering={false} />
      <Child cheering />
      <Gift />
      {complete && <Confetti />}
    </svg>
  )
}
