import { useEffect, useState } from 'react'
import {
  loadPublishedCacFacts,
  type CacFact,
} from '../../../services/explorerService'

export type CacFactsState =
  | { status: 'loading' }
  | { status: 'ready'; facts: readonly CacFact[] }
  | { status: 'error' }

/**
 * Loads CAC's published totals once for the whole page. Retry reloads after a
 * failure; the rest of the page never waits on them.
 */
export function useCacFacts(
  load: () => Promise<readonly CacFact[]> = loadPublishedCacFacts,
): { state: CacFactsState; retry: () => void } {
  const [state, setState] = useState<CacFactsState>({ status: 'loading' })
  const [attempt, setAttempt] = useState(0)

  useEffect(() => {
    let cancelled = false
    load().then(
      (facts) => {
        if (!cancelled) setState({ status: 'ready', facts })
      },
      () => {
        if (!cancelled) setState({ status: 'error' })
      },
    )
    return () => {
      cancelled = true
    }
  }, [load, attempt])

  return {
    state,
    retry: () => {
      setState({ status: 'loading' })
      setAttempt((count) => count + 1)
    },
  }
}
