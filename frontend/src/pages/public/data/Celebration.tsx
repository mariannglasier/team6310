import type { CSSProperties } from 'react'

const CONFETTI_COLORS = ['#e25b4a', '#e8b04b', '#5fafa3', '#7eb6d9', '#f29b8c']

/** Deterministic spread so every celebration looks the same. */
const PIECES = Array.from({ length: 28 }, (_, index) => ({
  x: (index * 67 + 23) % 640,
  delay: (index % 7) * 0.18,
  duration: 2.2 + (index % 5) * 0.25,
  drift: ((index % 9) - 4) * 14,
  color: CONFETTI_COLORS[index % CONFETTI_COLORS.length],
  wide: index % 3 === 0,
}))

function motion(values: Record<string, string | number>) {
  return values as CSSProperties
}

export function Confetti() {
  return (
    <g aria-hidden="true">
      {PIECES.map((piece, index) => (
        <g key={index} transform={`translate(${piece.x} 0)`}>
          <rect
            className="scene-confetti"
            x={piece.wide ? -6 : -3}
            y="-10"
            width={piece.wide ? 12 : 6}
            height={piece.wide ? 6 : 12}
            rx="1.5"
            fill={piece.color}
            style={motion({
              '--delay': `${piece.delay}s`,
              '--duration': `${piece.duration}s`,
              '--drift': `${piece.drift}px`,
            })}
          />
        </g>
      ))}
    </g>
  )
}

const BILLS = Array.from({ length: 16 }, (_, index) => ({
  x: (index * 89 + 40) % 640,
  delay: (index % 8) * 0.28,
  duration: 2.4 + (index % 4) * 0.3,
  drift: ((index % 5) - 2) * 22,
  spin: index % 2 === 0 ? 1 : -1,
}))

export function CashRain() {
  return (
    <g aria-hidden="true">
      {BILLS.map((bill, index) => (
        <g key={index} transform={`translate(${bill.x} 0)`}>
          <g
            className="scene-cash"
            style={motion({
              '--delay': `${bill.delay}s`,
              '--duration': `${bill.duration}s`,
              '--drift': `${bill.drift}px`,
              '--spin': `${bill.spin * 220}deg`,
            })}
          >
            <rect
              x="-22"
              y="-11"
              width="44"
              height="22"
              rx="2"
              fill="#7dcea0"
            />
            <rect
              x="-18"
              y="-7"
              width="36"
              height="14"
              rx="1.5"
              fill="none"
              stroke="#4f9e74"
              strokeWidth="1.2"
            />
            <circle r="5" fill="#e8f6ee" stroke="#4f9e74" strokeWidth="1" />
          </g>
        </g>
      ))}
    </g>
  )
}
