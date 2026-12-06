import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { useState } from 'react'
import { afterEach, expect, it, vi } from 'vitest'
import { listAcsGeographies, type CmsFact } from '../../../services/cms'
import { Form } from '../../../components/ui/FormFields'
import { FactConnection } from './FactConnection'

vi.mock('../../../services/cms', () => ({
  listAcsGeographies: vi.fn(),
  listFactServiceOptions: vi.fn(),
  previewFactTemplate: vi.fn(),
}))

afterEach(() => vi.unstubAllGlobals())

function Editor() {
  const [fact, setFact] = useState<CmsFact>({
    fact_role: 'general',
    display_text: '',
    source_url: '',
    reporting_period: null,
    copy_kind: 'fact',
    verified: false,
  })
  return (
    <FactConnection
      fact={fact}
      onChange={(patch) => setFact({ ...fact, ...patch })}
    >
      {(wrench) => wrench}
    </FactConnection>
  )
}

it('defaults to Sandy Springs and keeps the chosen place when applying an ACS preset', async () => {
  vi.stubGlobal(
    'ResizeObserver',
    class {
      observe() {}
      disconnect() {}
    },
  )
  vi.mocked(listAcsGeographies).mockImplementation(async (state) => {
    if (!state)
      return [
        { code: '13', name: 'Georgia' },
        { code: '01', name: 'Alabama' },
      ]
    return state === '13'
      ? [{ code: '68516', name: 'Sandy Springs city, Georgia' }]
      : [{ code: '07000', name: 'Birmingham city, Alabama' }]
  })
  const user = userEvent.setup()
  render(<Editor />)
  await user.click(
    screen.getByRole('button', { name: 'general fact connection' }),
  )
  await user.click(screen.getByRole('button', { name: 'Connect ACS' }))
  const state = screen.getByRole('combobox', { name: 'State' })
  const place = screen.getByRole('combobox', { name: 'Place' })
  expect(state).toHaveValue('13')
  expect(place).toHaveValue('68516')
  await screen.findByRole('option', { name: 'Alabama' })
  await user.selectOptions(state, '01')
  expect(place).toHaveValue('')
  await screen.findByRole('option', { name: 'Birmingham city, Alabama' })
  await user.selectOptions(place, '07000')
  await user.selectOptions(
    screen.getByRole('combobox', { name: 'Predefined ACS binding' }),
    screen.getByRole('option', { name: 'Rent burden' }),
  )
  expect(screen.getByRole('textbox', { name: 'ACS table' })).toHaveValue(
    'B25070',
  )
  expect(state).toHaveValue('01')
  expect(place).toHaveValue('07000')
})

it('reopens a hidden template on invalid save and clears the warning when fixed', async () => {
  vi.stubGlobal(
    'ResizeObserver',
    class {
      observe() {}
      disconnect() {}
    },
  )
  const user = userEvent.setup()
  const save = vi.fn()
  render(
    <Form
      requiredIndicator="asterisk"
      onSubmit={(event) => {
        event.preventDefault()
        save()
      }}
    >
      <Editor />
      <button type="submit">Save Changes</button>
    </Form>,
  )
  const wrench = screen.getByRole('button', { name: 'general fact connection' })
  await user.click(wrench)
  await user.click(screen.getByRole('button', { name: 'Connect ACS' }))
  const template = screen.getByRole('textbox', { name: 'Fact text template' })
  const submit = screen.getByRole('button', { name: 'Save Changes' })
  expect(template).toBeRequired()
  expect((template as HTMLTextAreaElement).labels?.[0]).toHaveTextContent('*')

  await user.click(wrench)
  await user.click(submit)
  expect(wrench).toHaveAttribute('aria-expanded', 'true')
  expect(screen.getByText('Enter a fact text template.')).toBeVisible()
  expect(save).not.toHaveBeenCalled()

  await user.type(template, 'Observed {{dollars}.')
  expect(
    screen.getByRole('img', { name: 'Invalid keywords present' }),
  ).toBeVisible()
  await user.click(wrench)
  await user.click(submit)
  expect(wrench).toHaveAttribute('aria-expanded', 'true')
  expect(save).not.toHaveBeenCalled()

  await user.clear(template)
  await user.type(template, 'Observed {{percentage}%.')
  expect(
    screen.queryByRole('img', { name: 'Invalid keywords present' }),
  ).toBeNull()
  await user.click(submit)
  expect(save).toHaveBeenCalledTimes(1)
})
