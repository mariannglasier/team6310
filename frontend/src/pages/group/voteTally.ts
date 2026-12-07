import type { CSSProperties } from 'react'

export function voteFill(votes: number, total: number): CSSProperties {
  const portion = total > 0 ? Math.min(1, Math.max(0, votes / total)) : 0
  const width = portion * 100 + '%'
  return {
    backgroundImage: `linear-gradient(to right, rgb(32 115 192 / 22%) 0 ${width}, transparent ${width} 100%)`,
  }
}

const percent = new Intl.NumberFormat('en-US', {
  style: 'percent',
  maximumFractionDigits: 1,
})

export function countVotes(options: readonly { voteCount: number | null }[]) {
  return options.reduce((total, option) => total + (option.voteCount ?? 0), 0)
}

export function formatVoteTally(votes: number, total: number) {
  return `${votes} ${votes === 1 ? 'vote' : 'votes'} (${percent.format(total > 0 ? votes / total : 0)})`
}
