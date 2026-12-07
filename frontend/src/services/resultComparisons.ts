import { getSupabaseClient } from './supabase'

import { gameplayText } from '../lib/gameplayText'

export interface ResultComparison {
  category: string
  question: string
  answer: string
  responses: number | null
  options: { id: string; label: string; percent: number }[]
}

export async function loadResultComparisons(
  runId: string,
): Promise<ResultComparison[]> {
  const client = await getSupabaseClient()
  const { data, error } = await client.rpc(
    'get_individual_result_comparisons',
    {
      p_run_id: runId,
    },
  )
  if (error) throw error
  if (!Array.isArray(data)) throw new Error('Invalid comparison response')
  return (data as ResultComparison[]).map((row) => ({
    ...row,
    question: gameplayText(row.question),
    answer: gameplayText(row.answer),
    options: row.options.map((option) => ({
      ...option,
      label: gameplayText(option.label),
    })),
  }))
}

export async function loadResultHistory(
  id: string,
  group: boolean,
): Promise<{ averageBalance: number | null; comparisons: ResultComparison[] }> {
  const client = await getSupabaseClient()
  const { data, error } = await client.rpc('get_result_history', {
    p_id: id,
    p_group: group,
  })
  if (error) throw error
  const averageBalance =
    data.averageBalance == null ? null : Number(data.averageBalance)
  if (
    (averageBalance !== null && !Number.isFinite(averageBalance)) ||
    !Array.isArray(data.comparisons)
  )
    throw new Error('Invalid result history')
  return {
    averageBalance,
    comparisons: (data.comparisons as ResultComparison[]).map((row) => ({
      ...row,
      question: gameplayText(row.question),
      answer: gameplayText(row.answer),
      options: row.options.map((option) => ({
        ...option,
        label: gameplayText(option.label),
      })),
    })),
  }
}
