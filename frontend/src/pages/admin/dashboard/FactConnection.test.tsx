import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { useState } from 'react'
import { afterEach, expect, it, vi } from 'vitest'
import {
  listAcsGeographies,
  listCacFactOptions,
  previewFactTemplate,
  type CmsFact,
} from '../../../services/cms'
import { Form } from '../../../components/ui/FormFields'
import { FactConnection } from './FactConnection'

vi.mock('../../../services/cms', () => ({
  listAcsGeographies: vi.fn(),
  listCacFactOptions: vi.fn(),
  previewFactTemplate: vi.fn(),
}))

afterEach(() => vi.unstubAllGlobals())

function Editor({
  initial,
  version,
}: {
  initial?: Partial<CmsFact>
  version?: string
}) {
  const [fact, setFact] = useState<CmsFact>({
    fact_role: 'general',
    display_text: '',
    source_url: '',
    reporting_period: null,
    copy_kind: 'fact',
    verified: false,
    ...initial,
  })
  return (
    <FactConnection
      fact={fact}
      version={version}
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

const resizeObserver = class {
  observe() {}
  disconnect() {}
}

it('connects a CAC statistic by fact family and previews it against the draft', async () => {
  vi.stubGlobal('ResizeObserver', resizeObserver)
  vi.mocked(listCacFactOptions).mockResolvedValue([
    {
      service_key: 'thrift',
      fact_key: 'credits',
      title: 'Client credits used',
      year: 2026,
    },
  ])
  vi.mocked(previewFactTemplate).mockResolvedValue({
    display_text: 'In 2026, CAC reported $4,321.75.',
    source_url: 'https://www.ourcac.org/',
    reporting_period: '2026',
  })
  const user = userEvent.setup()
  render(<Editor version="draft" />)
  await user.click(
    screen.getByRole('button', { name: 'general fact connection' }),
  )
  await user.click(screen.getByRole('button', { name: 'Connect CAC fact' }))
  expect(listCacFactOptions).toHaveBeenCalledWith('draft')
  expect(screen.getByText('{display_value}', { exact: false })).toBeVisible()
  await user.selectOptions(
    screen.getByRole('combobox', { name: 'CAC service fact' }),
    await screen.findByRole('option', { name: 'Client credits used · 2026' }),
  )
  await user.type(
    screen.getByRole('textbox', { name: /Fact text template/ }),
    'In {{period}, CAC reported {{display_value}.',
  )
  await user.click(
    screen.getByRole('button', { name: 'Preview resolved text' }),
  )
  expect(previewFactTemplate).toHaveBeenCalledWith(
    { kind: 'cac', service_key: 'thrift', fact_key: 'credits' },
    'In {period}, CAC reported {display_value}.',
    'draft',
  )
  expect(
    await screen.findByText('In 2026, CAC reported $4,321.75.'),
  ).toBeVisible()
})

it('keeps an existing pinned CAC statistic until a fact family is chosen', async () => {
  vi.stubGlobal('ResizeObserver', resizeObserver)
  vi.mocked(listCacFactOptions).mockResolvedValue([
    {
      service_key: 'thrift',
      fact_key: 'credits',
      title: 'Client credits used',
      year: 2026,
    },
  ])
  const user = userEvent.setup()
  render(
    <Editor
      version="draft"
      initial={{
        fact_source: { kind: 'cac', id: 'pinned' },
        text_template: 'CAC reported {value} in {period}.',
      }}
    />,
  )
  await user.click(
    screen.getByRole('button', { name: 'general fact connection' }),
  )
  const select = await screen.findByRole('combobox', {
    name: 'CAC service fact',
  })
  expect(select).toHaveValue('|legacy')
  expect(screen.queryByText('{display_value}', { exact: false })).toBeNull()
  await user.selectOptions(select, 'thrift|credits')
  expect(select).toHaveValue('thrift|credits')
  expect(screen.getByText('{display_value}', { exact: false })).toBeVisible()
})
