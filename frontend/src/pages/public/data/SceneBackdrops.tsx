import type { CategoryId } from './dataExplorerContent'

/** Soft room atmospheres that sit behind the cartoon main visual. */
export function SceneBackdrop({ category }: { category: CategoryId }) {
  switch (category) {
    case 'housing':
      return <NeighborhoodBackdrop />
    case 'food':
      return <GroceryBackdrop />
    case 'employment':
      return <OfficeBackdrop />
    case 'clothing':
      return <BedroomBackdrop />
    case 'youth':
      return <DaycareBackdrop />
    case 'finances':
      return <FinancesBackdrop />
    default:
      return null
  }
}

function FinancesBackdrop() {
  return (
    <svg
      className="scene-backdrop"
      viewBox="0 0 640 360"
      aria-hidden="true"
      focusable="false"
    >
      <defs>
        <linearGradient id="money-wall" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#e7f2ea" />
          <stop offset="55%" stopColor="#f4efe4" />
          <stop offset="100%" stopColor="#e8d7b8" />
        </linearGradient>
        <radialGradient id="money-glow" cx="50%" cy="35%" r="55%">
          <stop offset="0%" stopColor="#ffe9a8" stopOpacity="0.55" />
          <stop offset="100%" stopColor="#ffe9a8" stopOpacity="0" />
        </radialGradient>
      </defs>
      <rect width="640" height="360" fill="url(#money-wall)" />
      <rect width="640" height="360" fill="url(#money-glow)" />
      {/* Soft vault / window panes */}
      <g opacity="0.35">
        <rect x="36" y="28" width="170" height="130" rx="10" fill="#d7e8dc" />
        <path d="M36 93 H206 M121 28 V158" stroke="#f4efe4" strokeWidth="8" />
        <circle cx="540" cy="70" r="42" fill="#d7e8dc" />
        <circle cx="540" cy="70" r="28" fill="#c3d9cb" />
        <circle cx="540" cy="70" r="10" fill="#9fbfa8" />
      </g>
      {/* Desk surface */}
      <path d="M0 210 H640 V360 H0 Z" fill="#d7b892" opacity="0.55" />
      <path d="M0 210 H640" stroke="#c49a6c" strokeWidth="10" />
      {/* Floating coin and bill accents */}
      <g opacity="0.45">
        <ellipse cx="90" cy="240" rx="28" ry="12" fill="#e8b04b" />
        <ellipse cx="90" cy="236" rx="28" ry="12" fill="#f6d24a" />
        <text
          x="90"
          y="241"
          textAnchor="middle"
          fontSize="14"
          fontWeight="700"
          fill="#c98f2e"
        >
          $
        </text>
        <ellipse cx="560" cy="250" rx="32" ry="13" fill="#e8b04b" />
        <ellipse cx="560" cy="246" rx="32" ry="13" fill="#f6d24a" />
        <text
          x="560"
          y="251"
          textAnchor="middle"
          fontSize="16"
          fontWeight="700"
          fill="#c98f2e"
        >
          $
        </text>
        <rect
          x="250"
          y="228"
          width="70"
          height="34"
          rx="4"
          fill="#9ddcb8"
          transform="rotate(-8 285 245)"
        />
        <rect
          x="330"
          y="236"
          width="64"
          height="30"
          rx="4"
          fill="#7eb6d9"
          transform="rotate(6 362 251)"
        />
      </g>
      {/* Soft lamp cone on the left */}
      <path d="M70 40 L40 210 L140 210 Z" fill="#fff4d6" opacity="0.2" />
      <rect x="62" y="28" width="16" height="18" rx="3" fill="#8e96a3" />
    </svg>
  )
}

function NeighborhoodBackdrop() {
  return (
    <svg
      className="scene-backdrop"
      viewBox="0 0 640 360"
      aria-hidden="true"
      focusable="false"
    >
      <defs>
        <linearGradient id="hood-sky" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#9ec8e6" />
          <stop offset="55%" stopColor="#cfe4f2" />
          <stop offset="100%" stopColor="#e7f0d8" />
        </linearGradient>
        <linearGradient id="hood-hills" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#9fbf7a" />
          <stop offset="100%" stopColor="#7fa05e" />
        </linearGradient>
      </defs>
      <rect width="640" height="360" fill="url(#hood-sky)" />
      <circle cx="540" cy="58" r="34" fill="#ffe08a" opacity="0.85" />
      <path
        d="M0 168 Q80 128 160 150 T320 140 T480 155 T640 145 V220 H0 Z"
        fill="url(#hood-hills)"
        opacity="0.55"
      />
      <g opacity="0.35">
        <rect x="40" y="150" width="36" height="28" fill="#f6c453" />
        <path d="M36 150 L58 132 L80 150 Z" fill="#c98f2e" />
        <rect x="200" y="146" width="42" height="32" fill="#e89a8a" />
        <path d="M196 146 L221 126 L246 146 Z" fill="#a84b4c" />
        <rect x="520" y="148" width="38" height="30" fill="#7eb6d9" />
        <path d="M516 148 L539 130 L562 148 Z" fill="#4f86ab" />
      </g>
      <rect y="210" width="640" height="150" fill="#b9d8a6" opacity="0.45" />
    </svg>
  )
}

function DaycareBackdrop() {
  return (
    <svg
      className="scene-backdrop"
      viewBox="0 0 640 360"
      aria-hidden="true"
      focusable="false"
    >
      <defs>
        <linearGradient id="care-wall" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#fff6e8" />
          <stop offset="100%" stopColor="#f3e2c8" />
        </linearGradient>
        <linearGradient id="care-floor" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#f0d2a8" />
          <stop offset="100%" stopColor="#e0b888" />
        </linearGradient>
      </defs>
      <rect width="640" height="360" fill="url(#care-wall)" />
      <rect y="230" width="640" height="130" fill="url(#care-floor)" />
      <rect y="226" width="640" height="8" fill="#d9b68a" />
      {/* Soft window */}
      <rect x="420" y="36" width="160" height="120" rx="8" fill="#f8f4ef" />
      <rect x="432" y="48" width="136" height="96" fill="#cfe4f0" />
      <path d="M432 96 H568 M500 48 V144" stroke="#f8f4ef" strokeWidth="6" />
      {/* Wall accents */}
      <g opacity="0.35">
        <circle cx="72" cy="70" r="18" fill="#f29b8c" />
        <circle cx="118" cy="58" r="12" fill="#5fafa3" />
        <circle cx="150" cy="78" r="10" fill="#e8b04b" />
        <rect x="60" y="150" width="70" height="48" rx="6" fill="#7eb6d9" />
        <rect x="150" y="160" width="54" height="38" rx="6" fill="#f7b5a7" />
      </g>
      <rect width="640" height="360" fill="#fff8e8" opacity="0.1" />
    </svg>
  )
}

function GroceryBackdrop() {
  return (
    <svg
      className="scene-backdrop"
      viewBox="0 0 640 360"
      aria-hidden="true"
      focusable="false"
    >
      <defs>
        <linearGradient id="grocery-floor" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#d9d2c5" />
          <stop offset="100%" stopColor="#c4b9a8" />
        </linearGradient>
        <linearGradient id="grocery-ceiling" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#ece7dc" />
          <stop offset="100%" stopColor="#e2d8c8" />
        </linearGradient>
        <linearGradient id="grocery-depth" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#f4efe6" />
          <stop offset="100%" stopColor="#e6ddd0" />
        </linearGradient>
      </defs>
      <rect width="640" height="360" fill="url(#grocery-depth)" />
      <rect y="0" width="640" height="72" fill="url(#grocery-ceiling)" />
      <rect y="250" width="640" height="110" fill="url(#grocery-floor)" />
      <path d="M0 250 L320 210 L640 250" fill="#ddd4c5" />
      {/* Left aisle shelves */}
      <g opacity="0.85">
        <path d="M0 70 L230 118 L230 255 L0 300 Z" fill="#b8c4b4" />
        <path d="M0 70 L230 118 L230 130 L0 88 Z" fill="#9eaea0" />
        {[0, 1, 2, 3, 4, 5].map((row) => (
          <path
            key={`left-${row}`}
            d={`M10 ${92 + row * 30} L220 ${126 + row * 20} L220 ${138 + row * 20} L10 ${106 + row * 30} Z`}
            fill="#8fa08f"
          />
        ))}
        {[0, 1, 2, 3, 4, 5].map((row) => (
          <g key={`left-goods-${row}`}>
            <rect
              x="24"
              y={96 + row * 30}
              width="38"
              height="12"
              rx="2"
              fill="#e8b04b"
            />
            <rect
              x="70"
              y={98 + row * 30}
              width="32"
              height="12"
              rx="2"
              fill="#5fafa3"
            />
            <rect
              x="110"
              y={100 + row * 30}
              width="44"
              height="12"
              rx="2"
              fill="#f29b8c"
            />
            <rect
              x="162"
              y={102 + row * 30}
              width="28"
              height="12"
              rx="2"
              fill="#7eb6d9"
            />
          </g>
        ))}
      </g>
      {/* Right aisle shelves */}
      <g opacity="0.85">
        <path d="M640 70 L410 118 L410 255 L640 300 Z" fill="#b8c4b4" />
        <path d="M640 70 L410 118 L410 130 L640 88 Z" fill="#9eaea0" />
        {[0, 1, 2, 3, 4, 5].map((row) => (
          <path
            key={`right-${row}`}
            d={`M630 ${92 + row * 30} L420 ${126 + row * 20} L420 ${138 + row * 20} L630 ${106 + row * 30} Z`}
            fill="#8fa08f"
          />
        ))}
        {[0, 1, 2, 3, 4, 5].map((row) => (
          <g key={`right-goods-${row}`}>
            <rect
              x="450"
              y={102 + row * 30}
              width="40"
              height="12"
              rx="2"
              fill="#7eb6d9"
            />
            <rect
              x="500"
              y={100 + row * 30}
              width="34"
              height="12"
              rx="2"
              fill="#e25b4a"
            />
            <rect
              x="544"
              y={98 + row * 30}
              width="46"
              height="12"
              rx="2"
              fill="#e8b04b"
            />
          </g>
        ))}
      </g>
      {/* Overhead lights */}
      {[120, 240, 360, 480].map((x) => (
        <ellipse
          key={x}
          cx={x}
          cy="58"
          rx="34"
          ry="6"
          fill="#fff8e8"
          opacity="0.7"
        />
      ))}
      <rect
        x="300"
        y="210"
        width="40"
        height="50"
        rx="4"
        fill="#d7cfc0"
        opacity="0.35"
      />
    </svg>
  )
}

function OfficeBackdrop() {
  return (
    <svg
      className="scene-backdrop"
      viewBox="0 0 640 360"
      aria-hidden="true"
      focusable="false"
    >
      <defs>
        <linearGradient id="office-wall" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#e8eef4" />
          <stop offset="100%" stopColor="#d5dde6" />
        </linearGradient>
        <linearGradient id="office-floor" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#d7c4a8" />
          <stop offset="100%" stopColor="#c4ad8d" />
        </linearGradient>
        <linearGradient id="office-window" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#cfe4f2" />
          <stop offset="100%" stopColor="#9fc3dc" />
        </linearGradient>
      </defs>
      <rect width="640" height="360" fill="url(#office-wall)" />
      <rect y="250" width="640" height="110" fill="url(#office-floor)" />
      <rect y="246" width="640" height="8" fill="#cbb79a" />
      {/* Window wall */}
      <rect x="36" y="36" width="280" height="170" rx="6" fill="#f4f7fa" />
      <rect x="48" y="48" width="256" height="146" fill="url(#office-window)" />
      <path d="M48 121 H304 M176 48 V194" stroke="#f4f7fa" strokeWidth="8" />
      <g opacity="0.35">
        <path
          d="M70 160 Q110 120 150 150 T230 140"
          fill="none"
          stroke="#fff"
          strokeWidth="3"
        />
        <circle cx="250" cy="70" r="16" fill="#ffe9a8" />
      </g>
      {/* Distant desks */}
      <g opacity="0.45">
        <rect x="360" y="190" width="90" height="12" rx="2" fill="#b7c0ca" />
        <rect x="370" y="160" width="70" height="30" rx="3" fill="#cfd6de" />
        <rect x="480" y="198" width="100" height="12" rx="2" fill="#b7c0ca" />
        <rect x="492" y="168" width="76" height="30" rx="3" fill="#cfd6de" />
        <rect x="390" y="148" width="36" height="24" rx="2" fill="#9aa7b5" />
        <rect x="514" y="156" width="36" height="24" rx="2" fill="#9aa7b5" />
      </g>
      {/* Soft daylight wash */}
      <rect width="640" height="360" fill="#fff8e8" opacity="0.12" />
    </svg>
  )
}

function BedroomBackdrop() {
  return (
    <svg
      className="scene-backdrop"
      viewBox="0 0 640 360"
      aria-hidden="true"
      focusable="false"
    >
      <defs>
        <linearGradient id="bed-wall" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#f7ebe3" />
          <stop offset="100%" stopColor="#edd9cc" />
        </linearGradient>
        <linearGradient id="bed-floor" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor="#e0c3a0" />
          <stop offset="100%" stopColor="#cda880" />
        </linearGradient>
        <linearGradient id="bed-curtain" x1="0" y1="0" x2="1" y2="0">
          <stop offset="0%" stopColor="#f4efe8" />
          <stop offset="50%" stopColor="#e8ddd2" />
          <stop offset="100%" stopColor="#f4efe8" />
        </linearGradient>
      </defs>
      <rect width="640" height="360" fill="url(#bed-wall)" />
      <rect y="248" width="640" height="112" fill="url(#bed-floor)" />
      <rect y="244" width="640" height="8" fill="#d7b892" />
      {/* Window and curtains on the right */}
      <rect x="470" y="40" width="130" height="150" rx="4" fill="#f8f4ef" />
      <rect x="480" y="50" width="110" height="130" fill="#cfe4f0" />
      <path d="M480 115 H590 M535 50 V180" stroke="#f8f4ef" strokeWidth="6" />
      <path
        d="M455 36 H500 V200 H455 Z"
        fill="url(#bed-curtain)"
        opacity="0.9"
      />
      <path
        d="M580 36 H625 V200 H580 Z"
        fill="url(#bed-curtain)"
        opacity="0.9"
      />
      {/* Soft bed hint on the far left */}
      <g opacity="0.4">
        <rect x="24" y="190" width="150" height="58" rx="10" fill="#f2d5c8" />
        <rect x="34" y="176" width="60" height="28" rx="8" fill="#f7ebe3" />
        <rect x="100" y="178" width="60" height="26" rx="8" fill="#f7ebe3" />
      </g>
      {/* Rug */}
      <ellipse
        cx="320"
        cy="310"
        rx="150"
        ry="28"
        fill="#e8b04b"
        opacity="0.22"
      />
      {/* Warm morning wash */}
      <rect width="640" height="360" fill="#fff4e6" opacity="0.14" />
    </svg>
  )
}
