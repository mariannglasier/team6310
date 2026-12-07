const SKIN = '#f2c4a0'
const HAIR = '#5a3424'
const NAVY = '#1f2d4d'
const LINE = '#2b2b2b'
const LEAF = '#4f9a5a'
const LEAF_LIGHT = '#6dbb6f'

function Plant({ x, y }: { x: number; y: number }) {
  return (
    <g transform={`translate(${x} ${y})`}>
      <path d="M0 -4 q-16 -10 -20 -26 q14 4 20 22 Z" fill={LEAF} />
      <path d="M0 -4 q16 -10 20 -26 q-14 4 -20 22 Z" fill={LEAF_LIGHT} />
      <path d="M0 -4 q-4 -18 2 -32 q6 16 -2 32 Z" fill={LEAF} />
      <path d="M-11 -4 h22 l-3 20 h-16 Z" fill="#fff" stroke="#dcdcdc" />
    </g>
  )
}

function Cabinet() {
  const binders = ['#3d6fb5', '#2f3e57', '#9aa3ad', '#3d6fb5']
  return (
    <g>
      <rect x="14" y="128" width="78" height="62" rx="4" fill="#c9ced4" />
      <path d="M14 158 h78" stroke="#adb4bc" strokeWidth="2" />
      <rect x="44" y="140" width="18" height="5" rx="2" fill="#8e96a3" />
      <rect x="44" y="170" width="18" height="5" rx="2" fill="#8e96a3" />
      {binders.map((fill, index) => (
        <g key={index}>
          <rect
            x={20 + index * 17}
            y="72"
            width="15"
            height="56"
            rx="2"
            fill={fill}
          />
          <rect
            x={23 + index * 17}
            y="80"
            width="9"
            height="22"
            rx="1.5"
            fill="#fff"
          />
          <circle cx={27.5 + index * 17} cy="114" r="3" fill="#fff" />
        </g>
      ))}
      <Plant x={52} y={56} />
    </g>
  )
}

function Face({ happy }: { happy: boolean }) {
  return happy ? (
    <g className="office-face office-face--happy">
      <path
        d="M147 77 q5 -6 10 0 M165 77 q5 -6 10 0"
        fill="none"
        stroke={LINE}
        strokeWidth="2.4"
        strokeLinecap="round"
      />
      <path d="M151 86 q10 13 20 0 Z" fill="#8a2f2f" />
    </g>
  ) : (
    <g className="office-face office-face--working">
      <path
        d="M146 68 q6 -3 11 0 M165 68 q6 -3 11 0"
        fill="none"
        stroke={HAIR}
        strokeWidth="2"
        strokeLinecap="round"
      />
      <ellipse cx="153" cy="77" rx="3" ry="3.6" fill={LINE} />
      <ellipse cx="170" cy="77" rx="3" ry="3.6" fill={LINE} />
      <circle cx="154" cy="76" r="1" fill="#fff" />
      <circle cx="171" cy="76" r="1" fill="#fff" />
      <path
        d="M156 88 q6 4 12 0"
        fill="none"
        stroke={LINE}
        strokeWidth="1.8"
        strokeLinecap="round"
      />
    </g>
  )
}

function Worker() {
  return (
    <g>
      <rect x="96" y="112" width="46" height="82" rx="10" fill="#2f3540" />
      <circle cx="160" cy="30" r="15" fill={HAIR} />
      <ellipse cx="160" cy="66" rx="30" ry="32" fill={HAIR} />
      <circle cx="136" cy="78" r="5" fill={SKIN} />
      <ellipse cx="161" cy="74" rx="24" ry="26" fill={SKIN} />
      <path
        d="M136 68 Q140 42 163 42 Q187 44 185 72 Q177 54 161 56 Q147 58 136 68 Z"
        fill={HAIR}
      />
      <Face happy={false} />
      <Face happy />
      <rect x="154" y="96" width="14" height="14" rx="3" fill={SKIN} />
      <path d="M112 126 Q160 102 208 126 L214 196 L106 196 Z" fill={NAVY} />
      <path d="M148 106 L172 106 L160 142 Z" fill="#fff" />
      <path
        d="M148 106 L141 118 L155 114 Z M172 106 L179 118 L165 114 Z"
        fill="#fff"
      />
      <path
        d="M148 106 L160 142 L172 106"
        fill="none"
        stroke="#2e4170"
        strokeWidth="3"
      />
      <path
        d="M118 132 L126 172 L176 182 M202 132 L214 170 L204 182"
        fill="none"
        stroke={NAVY}
        strokeWidth="16"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <circle cx="178" cy="182" r="7" fill={SKIN} />
      <circle cx="204" cy="182" r="7" fill={SKIN} />
    </g>
  )
}

function Desk() {
  return (
    <g>
      <rect x="6" y="188" width="288" height="12" rx="3" fill="#e2ad74" />
      <rect x="14" y="200" width="272" height="34" fill="#c48a52" />
      <rect x="14" y="234" width="272" height="8" fill="#a8703f" />
      {[0, 1, 2, 3, 4].map((index) => (
        <rect
          key={index}
          x={26 + (index % 2) * 3}
          y={150 + index * 7.6}
          width="68"
          height="7"
          rx="1.5"
          fill={index % 2 === 0 ? '#fff' : '#eef0f2'}
          stroke="#d5d9de"
        />
      ))}
      <rect x="58" y="156" width="12" height="10" fill="#f6d24a" />
      <rect x="40" y="172" width="11" height="9" fill="#f29bb5" />
      <rect x="74" y="174" width="11" height="9" fill="#6ec6e8" />
      <rect
        x="104"
        y="166"
        width="18"
        height="22"
        rx="3"
        fill="#fff"
        stroke="#dcdcdc"
      />
      <path
        d="M122 171 q8 0 8 6 q0 6 -8 6"
        fill="none"
        stroke="#dcdcdc"
        strokeWidth="3"
      />
    </g>
  )
}

function Laptop() {
  return (
    <g>
      <rect x="166" y="184" width="96" height="6" rx="2" fill="#8e96a3" />
      <g className="office-laptop-lid">
        <path d="M172 186 L256 186 L266 120 L182 120 Z" fill="#a7afbc" />
        <path d="M176 182 L252 182 L260 124 L186 124 Z" fill="#b4bcc8" />
        <circle cx="219" cy="153" r="6" fill="#d3d8df" />
      </g>
    </g>
  )
}

function Lamp() {
  return (
    <g>
      <ellipse cx="270" cy="188" rx="14" ry="4" fill="#2b2f36" />
      <path
        d="M270 186 L262 132 L238 108"
        fill="none"
        stroke="#2b2f36"
        strokeWidth="4"
        strokeLinecap="round"
      />
      <circle cx="262" cy="132" r="4" fill="#2b2f36" />
      <path d="M218 112 Q226 86 252 98 L242 120 Z" fill="#2b2f36" />
      <ellipse cx="232" cy="118" rx="12" ry="4" fill="#fbe3a0" opacity="0.8" />
    </g>
  )
}

function Sparkles() {
  return (
    <g className="office-sparkles">
      {[
        [204, 44],
        [118, 36],
        [210, 82],
      ].map(([x, y]) => (
        <path
          key={`${x}-${y}`}
          d={`M${x} ${y - 9} L${x + 3} ${y - 3} L${x + 9} ${y} L${x + 3} ${y + 3} L${x} ${y + 9} L${x - 3} ${y + 3} L${x - 9} ${y} L${x - 3} ${y - 3} Z`}
          fill="#e8b04b"
        />
      ))}
    </g>
  )
}

export function OfficeDesk({ complete }: { complete: boolean }) {
  return (
    <svg
      className="office-desk"
      viewBox="0 0 300 250"
      role="img"
      aria-label={
        complete
          ? 'A smiling woman has closed her laptop at her office desk'
          : 'A woman works on a laptop at her office desk'
      }
      data-complete={complete ? 'true' : 'false'}
    >
      <Cabinet />
      <Worker />
      <Desk />
      <Laptop />
      <Lamp />
      <Plant x={282} y={172} />
      <Sparkles />
    </svg>
  )
}
