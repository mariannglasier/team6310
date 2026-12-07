import { render, screen, within } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { expect, it, vi } from 'vitest'
import { usdCents } from '../../types/domain'
import {
  loadResultComparisons,
  loadResultHistory,
} from '../../services/resultComparisons'
import { SimulationResult } from './SimulationResult'

vi.mock('../../services/resultComparisons')

it('offers both replay paths and shows percentages only where available', async () => {
  vi.mocked(loadResultHistory).mockResolvedValueOnce({
    averageBalance: 125.5,
    comparisons: [],
  })
  vi.mocked(loadResultComparisons).mockResolvedValueOnce([
    {
      category: 'Food',
      question: 'How will you get groceries?',
      answer: 'Shop for groceries',
      responses: 5,
      options: [{ id: 'shop', label: 'Shop for groceries', percent: 80 }],
    },
    {
      category: 'Transportation',
      question: 'How will you get to work?',
      answer: 'Take the bus',
      responses: null,
      options: [],
    },
  ])
  const replay = vi.fn()
  render(
    <SimulationResult
      runId="run"
      balance={usdCents(33500)}
      reason="Your household could not afford this choice."
      onReplay={replay}
    />,
  )
  const user = userEvent.setup()
  const reason = screen.getByText(
    'Your household could not afford this choice.',
  )
  const help = screen.getByRole('region', {
    name: 'When money is tight, CAC can help.',
  })
  expect(await screen.findByText(/125\.50/)).toBeVisible()
  expect(reason.nextElementSibling).toBe(help)
  expect(help.querySelector('img')).toHaveAttribute(
    'src',
    expect.stringContaining('cac-results-pantry'),
  )
  await user.click(
    screen.getByRole('button', { name: 'Play with CAC assistance' }),
  )
  expect(screen.getByRole('dialog')).toHaveAccessibleName(
    'You’re approved for CAC assistance',
  )
  expect(
    screen.getByRole('img', { name: 'Compassion in Action' }),
  ).toHaveAttribute('src', expect.stringContaining('compassion-in-action'))
  expect(replay).not.toHaveBeenCalled()
  await user.click(screen.getByRole('button', { name: 'Back to results' }))
  expect(screen.queryByRole('dialog')).not.toBeInTheDocument()
  expect(replay).not.toHaveBeenCalled()
  await user.click(
    screen.getByRole('button', { name: 'Play with CAC assistance' }),
  )
  await user.click(
    screen.getByRole('button', { name: 'Continue to assisted replay' }),
  )
  await user.click(
    screen.getByRole('button', { name: 'Replay from household selection' }),
  )
  expect(replay.mock.calls).toEqual([[true], [false]])
  const [food, transportation] = await screen.findAllByRole('article')
  expect(within(food!).getByText('80%')).toBeInTheDocument()
  expect(within(food!).getByText('5 responses')).toBeInTheDocument()
  expect(within(transportation!).getByText('1 response')).toBeInTheDocument()
  expect(within(transportation!).getByText('100%')).toBeInTheDocument()
  expect(
    within(transportation!).getByRole('list', { name: 'Response percentages' }),
  ).toHaveTextContent('Take the bus100%')
  expect(
    transportation!.querySelector('.simulation-result__pie'),
  ).toBeInTheDocument()
})
