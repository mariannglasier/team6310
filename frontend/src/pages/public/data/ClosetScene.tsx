import { Confetti } from './Celebration'

const SKIN = '#e3a77f'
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
const BROWN = '#7a4a32'

function Hanger() {
  return (
    <g fill="none" stroke="#6b4a2b" strokeWidth="3" strokeLinecap="round">
      <path d="M0 2 q0 -8 5 -8 q5 0 4 6" />
      <path d="M-26 12 L0 2 L26 12" />
    </g>
  )
}

function Sweater({ x }: { x: number }) {
  return (
    <g transform={`translate(${x} 72)`}>
      <Hanger />
      <path
        d="M-26 12 L-40 28 L-46 88 L-34 92 L-30 50 L-30 112 L30 112 L30 50 L34 92 L46 88 L40 28 L26 12 Q0 26 -26 12 Z"
        fill="#f29b8c"
        stroke="#d97b6c"
        strokeWidth="1.5"
        strokeLinejoin="round"
      />
      {[44, 64, 84].map((y) => (
        <rect key={y} x="-30" y={y} width="60" height="7" fill="#fbe3d9" />
      ))}
      <rect x="-30" y="104" width="60" height="8" fill="#d97b6c" />
    </g>
  )
}

function Shirt({ x }: { x: number }) {
  return (
    <g transform={`translate(${x} 72)`}>
      <Hanger />
      <path
        d="M-28 12 L-42 30 L-48 72 L-36 76 L-32 52 L-32 128 L32 128 L32 52 L36 76 L48 72 L42 30 L28 12 L10 8 L0 20 L-10 8 Z"
        fill="#7eb6d9"
        stroke="#4f86ab"
        strokeWidth="1.5"
        strokeLinejoin="round"
      />
      <path d="M-10 8 L0 20 L-6 30 L-16 12 Z" fill="#e8f3fa" />
      <path d="M10 8 L0 20 L6 30 L16 12 Z" fill="#e8f3fa" />
      <path d="M0 20 V128" stroke="#4f86ab" strokeWidth="1.5" />
      {[42, 64, 86, 108].map((y) => (
        <circle key={y} cx="0" cy={y} r="2.2" fill="#fff" />
      ))}
      <rect
        x="-25"
        y="40"
        width="14"
        height="12"
        rx="2"
        fill="none"
        stroke="#4f86ab"
        strokeWidth="1.5"
      />
    </g>
  )
}

function Coat({ x }: { x: number }) {
  return (
    <g transform={`translate(${x} 72)`}>
      <Hanger />
      <path
        d="M-32 12 L-46 34 L-52 128 L-39 131 L-37 62 L-37 172 L37 172 L37 62 L39 131 L52 128 L46 34 L32 12 L12 8 L0 72 L-12 8 Z"
        fill={MUSTARD}
        stroke={MUSTARD_DARK}
        strokeWidth="1.5"
        strokeLinejoin="round"
      />
      <path d="M-12 8 L0 72 L-18 42 L-22 14 Z" fill={MUSTARD_DARK} />
      <path d="M12 8 L0 72 L18 42 L22 14 Z" fill={MUSTARD_DARK} />
      <path d="M0 72 V172" stroke={MUSTARD_DARK} strokeWidth="2" />
      {[92, 118, 144].map((y) => (
        <circle key={y} cx="7" cy={y} r="3" fill={BROWN} />
      ))}
      <path
        d="M-30 136 h16 M14 136 h16"
        stroke={MUSTARD_DARK}
        strokeWidth="2.5"
        strokeLinecap="round"
      />
    </g>
  )
}

function Dress({ x }: { x: number }) {
  return (
    <g transform={`translate(${x} 72)`}>
      <Hanger />
      <path
        d="M-16 12 L-20 52 L-40 152 L40 152 L20 52 L16 12 L6 22 L-6 22 Z"
        fill={TEAL}
        stroke={TEAL_DARK}
        strokeWidth="1.5"
        strokeLinejoin="round"
      />
      <rect x="-21" y="50" width="42" height="7" fill={TEAL_DARK} />
      <path
        d="M-14 82 L-26 148 M0 82 V150 M14 82 L26 148"
        stroke={TEAL_DARK}
        strokeWidth="1.2"
        opacity="0.6"
      />
    </g>
  )
}

function Shoe({ x, fill, sole }: { x: number; fill: string; sole: string }) {
  return (
    <g transform={`translate(${x} 0)`}>
      <path
        d="M-22 0 Q-22 -14 -9 -14 L1 -12 Q5 -5 15 -3 Q25 -1 25 6 L-22 6 Z"
        fill={fill}
      />
      <rect x="-22" y="5" width="47" height="4" rx="2" fill={sole} />
    </g>
  )
}

function Closet() {
  return (
    <g>
      <path d="M60 30 L22 46 L22 322 L60 334 Z" fill={FRAME_DARK} />
      <circle cx="48" cy="184" r="4" fill={MUSTARD_DARK} />
      <path d="M420 30 L458 46 L458 322 L420 334 Z" fill={FRAME_DARK} />
      <circle cx="432" cy="184" r="4" fill={MUSTARD_DARK} />
      <rect x="60" y="30" width="360" height="306" rx="10" fill={FRAME} />
      <rect x="50" y="18" width="380" height="20" rx="6" fill={FRAME_DARK} />
      <rect x="80" y="48" width="320" height="270" rx="4" fill={BACK} />
      <rect x="80" y="262" width="320" height="10" fill={FRAME} />
      <rect x="80" y="64" width="320" height="6" rx="3" fill="#e0b25b" />
      <rect x="74" y="336" width="20" height="10" rx="3" fill={FRAME_DARK} />
      <rect x="386" y="336" width="20" height="10" rx="3" fill={FRAME_DARK} />

      <Sweater x={128} />
      <Dress x={352} />
      <g className="closet-taken">
        <Coat x={274} />
        <Shirt x={196} />
      </g>

      <g transform="translate(118 286)">
        <rect x="-26" y="10" width="52" height="12" rx="3" fill={TEAL} />
        <rect x="-24" y="0" width="48" height="11" rx="3" fill={CREAM} />
        <rect x="-22" y="-10" width="44" height="11" rx="3" fill="#f29b8c" />
      </g>
      <g transform="translate(206 302)">
        <Shoe x={-14} fill={CREAM} sole={TEAL} />
        <Shoe x={14} fill="#fff" sole={TEAL} />
      </g>
      <g className="closet-taken" transform="translate(300 302)">
        <Shoe x={-14} fill="#5e3826" sole="#3b2418" />
        <Shoe x={14} fill={BROWN} sole="#4e2e1f" />
      </g>
      <g transform="translate(366 290)">
        <rect x="-16" y="-14" width="32" height="34" rx="4" fill={MUSTARD} />
        <path
          d="M-8 -14 Q0 -26 8 -14"
          fill="none"
          stroke={MUSTARD_DARK}
          strokeWidth="3"
        />
      </g>
    </g>
  )
}

function Head({ happy }: { happy: boolean }) {
  return (
    <g>
      <rect x="538" y="104" width="14" height="20" rx="4" fill={SKIN} />
      <ellipse cx="546" cy="84" rx="32" ry="33" fill={HAIR} />
      {[
        [518, 70],
        [530, 54],
        [548, 50],
        [566, 56],
        [576, 72],
        [516, 92],
        [578, 94],
      ].map(([cx, cy]) => (
        <circle key={`${cx}-${cy}`} cx={cx} cy={cy} r="11" fill={HAIR} />
      ))}
      <ellipse cx="547" cy="92" rx="21" ry="23" fill={SKIN} />
      <path
        d="M525 86 Q530 62 552 64 Q571 66 569 88 Q561 74 548 76 Q534 76 525 86 Z"
        fill={HAIR}
      />
      <circle cx="534" cy="102" r="4" fill="#f29b8c" opacity="0.6" />
      <circle cx="562" cy="102" r="4" fill="#f29b8c" opacity="0.6" />
      {happy ? (
        <g>
          <path
            d="M535 95 q5 -6 10 0 M551 95 q5 -6 10 0"
            fill="none"
            stroke={LINE}
            strokeWidth="2.2"
            strokeLinecap="round"
          />
          <path d="M539 104 q9 11 18 0 Z" fill="#8a2f2f" />
        </g>
      ) : (
        <g>
          <path
            d="M535 86 q5 -4 9 -1 M552 83 q5 -3 9 0"
            fill="none"
            stroke={HAIR}
            strokeWidth="2"
            strokeLinecap="round"
          />
          <circle cx="540" cy="94" r="2.6" fill={LINE} />
          <circle cx="556" cy="94" r="2.6" fill={LINE} />
          <path
            d="M543 106 q4 2 8 0"
            fill="none"
            stroke={LINE}
            strokeWidth="1.8"
            strokeLinecap="round"
          />
        </g>
      )}
    </g>
  )
}

function Legs({ shoe }: { shoe: string }) {
  return (
    <g>
      <path
        d="M523 200 L519 318 L541 318 L545 222 L549 318 L571 318 L567 200 Z"
        fill={CREAM}
        stroke="#d9cfbf"
        strokeWidth="1.5"
        strokeLinejoin="round"
      />
      <ellipse cx="530" cy="322" rx="15" ry="7" fill={shoe} />
      <ellipse cx="561" cy="322" rx="15" ry="7" fill={shoe} />
    </g>
  )
}

function Chooser() {
  return (
    <g className="closet-chooser">
      <Legs shoe={BROWN} />
      <path
        d="M516 136 L508 196"
        stroke={TEAL}
        strokeWidth="15"
        strokeLinecap="round"
      />
      <circle cx="507" cy="202" r="7" fill={SKIN} />
      <path d="M512 132 Q545 112 578 132 L584 206 L506 206 Z" fill={TEAL} />
      <path d="M535 119 L555 119 L545 146 Z" fill="#fff" />
      <Head happy={false} />
      <path
        d="M575 136 L585 176 L562 120"
        fill="none"
        stroke={TEAL}
        strokeWidth="15"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <circle cx="560" cy="115" r="7" fill={SKIN} />
      <circle cx="511" cy="60" r="4" fill="#fff" stroke="#d9cfbf" />
      <circle cx="499" cy="44" r="7" fill="#fff" stroke="#d9cfbf" />
      <circle cx="482" cy="22" r="16" fill="#fff" stroke="#d9cfbf" />
      <text
        x="482"
        y="29"
        textAnchor="middle"
        fontSize="20"
        fontWeight="700"
        fill={BACK}
      >
        ?
      </text>
    </g>
  )
}

/** Wearing the closet's shirt, coat and dress shoes, arms up. */
function Dressed() {
  return (
    <g className="closet-dressed">
      <g className="closet-dressed__jump">
        <Legs shoe="#5e3826" />
        <path
          d="M512 132 Q545 112 578 132 L584 206 L506 206 Z"
          fill="#7eb6d9"
        />
        <path d="M545 140 V206" stroke="#4f86ab" strokeWidth="1.5" />
        {[156, 174, 192].map((y) => (
          <circle key={y} cx="545" cy={y} r="2" fill="#fff" />
        ))}
        <path d="M535 119 L555 119 L545 140 Z" fill="#e8f3fa" />
        <path
          d="M506 210 L512 132 Q524 124 534 121 L538 210 Z"
          fill={MUSTARD}
        />
        <path
          d="M584 210 L578 132 Q566 124 556 121 L552 210 Z"
          fill={MUSTARD}
        />
        <path d="M534 121 L538 160 L526 140 Z" fill={MUSTARD_DARK} />
        <path d="M556 121 L552 160 L564 140 Z" fill={MUSTARD_DARK} />
        <path
          d="M514 136 L496 100 L488 66 M576 136 L594 100 L602 66"
          fill="none"
          stroke={MUSTARD}
          strokeWidth="15"
          strokeLinecap="round"
          strokeLinejoin="round"
        />
        <circle cx="487" cy="60" r="7" fill={SKIN} />
        <circle cx="603" cy="60" r="7" fill={SKIN} />
        <Head happy />
      </g>
      {[
        [470, 112],
        [620, 120],
        [500, 30],
      ].map(([x, y]) => (
        <path
          key={`${x}-${y}`}
          d={`M${x} ${y - 9} L${x + 3} ${y - 3} L${x + 9} ${y} L${x + 3} ${y + 3} L${x} ${y + 9} L${x - 3} ${y + 3} L${x - 9} ${y} L${x - 3} ${y - 3} Z`}
          fill={MUSTARD}
        />
      ))}
    </g>
  )
}

export function ClosetScene({ complete }: { complete: boolean }) {
  return (
    <svg
      viewBox="0 0 640 360"
      role="img"
      aria-label={
        complete
          ? 'A woman celebrates in her new shirt, coat and dress shoes beside an open closet'
          : 'A woman stands beside an open closet deciding what to wear'
      }
      data-complete={complete ? 'true' : 'false'}
    >
      <Closet />
      <Chooser />
      <Dressed />
      {complete && <Confetti />}
    </svg>
  )
}
