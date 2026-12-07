import { beforeEach, expect, test, vi } from 'vitest'
import {
  saveCmsScenario,
  preflightCmsPublication,
  publishCmsDraft,
  recoverCmsDraft,
  CmsPublicationUncertain,
  CmsPublicationBlocked,
  saveCmsJob,
  deleteCmsJob,
  CmsJobSaveUncertain,
  saveCmsPersona,
  deleteCmsPersona,
  saveCmsCacFacts,
  removeCmsCacFactYear,
  listCacFactOptions,
  previewFactTemplate,
  type CmsPersonaExpense,
} from './cms'
const rpc = vi.hoisted(() => vi.fn())
vi.mock('./supabase', () => ({
  getSupabaseClient: vi.fn(async () => ({ rpc })),
}))
beforeEach(() => {
  rpc.mockReset()
})
test('missing facts cannot silently clear supporting copy during unrelated save', () => {
  expect(() =>
    saveCmsScenario('draft', 1, 'request', 'scenario', {
      title: 'Title',
      description: 'Description',
      category_id: 'category',
      persona_intent: null,
    }),
  ).toThrow('Scenario facts are missing')
  expect(rpc).not.toHaveBeenCalled()
})
test('an explicitly empty fact array still requests confirmed removals', async () => {
  rpc.mockResolvedValue({ data: { revision: 2 }, error: null })
  await saveCmsScenario('draft', 1, 'request', 'scenario', {
    title: 'Title',
    description: 'Description',
    category_id: 'category',
    persona_intent: null,
    facts: [],
  })
  expect(rpc).toHaveBeenCalledWith(
    'cms_save_scenario_content',
    expect.objectContaining({ p_facts: [] }),
  )
})

const expense: CmsPersonaExpense = {
  expense_id: 'bill',
  persona_id: 'persona',
  version_id: 'draft',
  name: ' Rent ',
  amount: '2.50',
  first_due_day: 3,
  repeat_interval_days: null,
  late_fee_amount: '0',
}
test('persona save uses protected bundle with exact retained expense content and no ownership fields', async () => {
  rpc.mockResolvedValue({
    data: { persona_id: 'persona', revision: 2 },
    error: null,
  })
  await saveCmsPersona('draft', 1, 'request', 'persona', { name: 'Updated' }, [
    expense,
  ])
  expect(rpc).toHaveBeenCalledWith('cms_save_persona_bundle', {
    p_version: 'draft',
    p_revision: 1,
    p_request: 'request',
    p_persona: 'persona',
    p_fields: { name: 'Updated' },
    p_expenses: [
      {
        expense_id: 'bill',
        name: ' Rent ',
        amount: '2.50',
        first_due_day: 3,
        repeat_interval_days: null,
        late_fee_amount: '0',
      },
    ],
  })
})
test('missing or foreign expense snapshots fail before sending a persona write', () => {
  expect(() =>
    saveCmsPersona('draft', 0, 'r', 'persona', {}, undefined),
  ).toThrow('Expense data is missing')
  expect(() =>
    saveCmsPersona('other', 0, 'r', 'persona', {}, [expense]),
  ).toThrow('relationships')
  expect(() => saveCmsPersona('draft', 0, 'r', 'other', {}, [expense])).toThrow(
    'relationships',
  )
  expect(() => saveCmsPersona('draft', 0, 'r', null, {}, [expense])).toThrow(
    'relationships',
  )
  expect(rpc).not.toHaveBeenCalled()
})
test.each([
  ['40001', 'Draft changed', 'Reload the draft'],
  ['42501', 'Denied', 'staff access'],
  ['P0001', 'Explicit boolean skills required', 'Explicit boolean skills'],
  ['55P03', 'Lock timeout', 'retry the same save'],
  ['P0002', 'Missing workspace', 'no longer available'],
  ['', 'Fetch failed', 'Check save'],
])(
  'persona error %s is actionable and never reports success',
  async (code, message, expected) => {
    rpc.mockResolvedValue({ data: null, error: { code, message } })
    await expect(
      saveCmsPersona('draft', 0, 'r', 'persona', {}, [expense]),
    ).rejects.toThrow(expected)
  },
)

test('new expenses use client keys and no client-assigned database identity', async () => {
  rpc.mockResolvedValue({
    data: { persona_id: 'persona', revision: 1 },
    error: null,
  })
  await saveCmsPersona('draft', 0, 'r', 'persona', {}, [
    {
      ...expense,
      expense_id: null,
      client_key: 'local-key',
      first_due_day: '2',
      repeat_interval_days: '7',
    },
  ])
  expect(rpc).toHaveBeenCalledWith(
    'cms_save_persona_bundle',
    expect.objectContaining({
      p_expenses: [
        expect.objectContaining({
          expense_id: null,
          client_key: 'local-key',
          first_due_day: 2,
          repeat_interval_days: 7,
        }),
      ],
    }),
  )
})
test.each(['-1', '1.001', 'NaN', 'Infinity', '10000000000', ''])(
  'invalid expense amount %s fails without a write',
  (amount) => {
    expect(() =>
      saveCmsPersona('draft', 0, 'r', 'persona', {}, [{ ...expense, amount }]),
    ).toThrow('USD amount')
    expect(() =>
      saveCmsPersona('draft', 0, 'r', 'persona', {}, [
        { ...expense, late_fee_amount: amount },
      ]),
    ).toThrow('USD amount')
    expect(rpc).not.toHaveBeenCalled()
  },
)
test.each(['0', '-1', '1.5', '32768', ''])(
  'invalid expense schedule %s fails without a write',
  (day) => {
    expect(() =>
      saveCmsPersona('draft', 0, 'r', 'persona', {}, [
        { ...expense, first_due_day: day },
      ]),
    ).toThrow('whole day')
    expect(() =>
      saveCmsPersona('draft', 0, 'r', 'persona', {}, [
        { ...expense, repeat_interval_days: day },
      ]),
    ).toThrow('whole day')
    expect(rpc).not.toHaveBeenCalled()
  },
)
test('linked expense failures explain the blocker and retain changes', async () => {
  rpc.mockResolvedValue({
    data: null,
    error: {
      code: 'P0001',
      message:
        'Expense has external dependencies, including possible bill recap links; nothing was removed',
    },
  })
  await expect(
    saveCmsPersona('draft', 0, 'r', 'persona', {}, []),
  ).rejects.toThrow('bill recap or another record')
})
test('persona deletion uses the protected RPC and explains a scenario blocker', async () => {
  rpc.mockResolvedValueOnce({
    data: { persona_id: 'persona', revision: 2 },
    error: null,
  })
  await deleteCmsPersona('draft', 1, 'request', 'persona')
  expect(rpc).toHaveBeenCalledWith('cms_delete_persona', {
    p_version: 'draft',
    p_revision: 1,
    p_request: 'request',
    p_persona: 'persona',
  })
  rpc.mockResolvedValueOnce({
    data: null,
    error: {
      code: 'P0001',
      message: 'Persona still has linked scenarios. Nothing was deleted',
    },
  })
  await expect(
    deleteCmsPersona('draft', 1, 'request', 'persona'),
  ).rejects.toThrow('linked scenarios')
})

test('job operations use protected RPCs with revision, identity and unchanged decimal strings', async () => {
  rpc.mockResolvedValue({ data: { job_id: 'job', revision: 3 }, error: null })
  await saveCmsJob('draft', 2, 'request', 'job', {
    median_hourly_wage: '12.34',
    requirements_notes: 'Updated',
  })
  expect(rpc).toHaveBeenCalledWith('cms_save_job', {
    p_version: 'draft',
    p_revision: 2,
    p_request: 'request',
    p_job: 'job',
    p_fields: { median_hourly_wage: '12.34', requirements_notes: 'Updated' },
  })
  await deleteCmsJob('draft', 3, 'delete', 'job')
  expect(rpc).toHaveBeenLastCalledWith('cms_delete_job', {
    p_version: 'draft',
    p_revision: 3,
    p_request: 'delete',
    p_job: 'job',
  })
})
test.each([
  ['40001', 'stale', 'changed'],
  ['42501', 'permission denied', 'staff'],
  ['23505', 'duplicate', 'SOC'],
  ['23514', 'constraint', 'job'],
  ['P0001', 'Job is referenced by a persona', 'persona'],
])(
  'job server error %s has actionable feedback',
  async (code, message, expected) => {
    rpc.mockResolvedValue({ data: null, error: { code, message } })
    await expect(saveCmsJob('draft', 0, 'r', 'job', {})).rejects.toThrow(
      new RegExp(expected, 'i'),
    )
  },
)
test('unknown job save outcome is recoverable using the same request', async () => {
  rpc.mockRejectedValue(new TypeError('Failed to fetch'))
  await expect(
    saveCmsJob('draft', 0, 'r', null, { title: 'New' }),
  ).rejects.toBeInstanceOf(CmsJobSaveUncertain)
})

const review = {
  version_id: 'draft',
  version_number: 3,
  revision: 4,
  validator: 'cms-publication-v1',
  heads: { individual: 'source', group: 'source' },
  can_publish: true,
  findings: [],
}
test('publication uses protected revision/head-bound RPCs, never browser table writes', async () => {
  rpc.mockResolvedValue({ data: review, error: null })
  expect(await preflightCmsPublication('draft')).toEqual(review)
  await publishCmsDraft(review, 'request')
  expect(rpc).toHaveBeenLastCalledWith('cms_publish_draft', {
    p_version: 'draft',
    p_revision: 4,
    p_request: 'request',
    p_validator: 'cms-publication-v1',
    p_heads: review.heads,
    p_set_live: false,
  })
  await recoverCmsDraft(review, 'Fresh', 'recovery')
  expect(rpc).toHaveBeenLastCalledWith('cms_recover_draft', {
    p_version: 'draft',
    p_revision: 4,
    p_source: 'source',
    p_name: 'Fresh',
    p_request: 'recovery',
  })
})
test('uncertain publication and fresh creation retain retry-safe outcome types', async () => {
  rpc.mockRejectedValue(new TypeError('Offline'))
  await expect(publishCmsDraft(review, 'request')).rejects.toBeInstanceOf(
    CmsPublicationUncertain,
  )
  await expect(
    recoverCmsDraft(review, 'Fresh', 'recovery'),
  ).rejects.toBeInstanceOf(CmsPublicationUncertain)
})
test('blocked server preflight detail is exposed without claiming publication success', async () => {
  rpc.mockResolvedValue({
    data: null,
    error: {
      code: 'P0001',
      message: 'Publication blocked',
      details: JSON.stringify({ ...review, can_publish: false }),
    },
  })
  await expect(publishCmsDraft(review, 'request')).rejects.toBeInstanceOf(
    CmsPublicationBlocked,
  )
})
test.each([
  ['40001', 'stale'],
  ['42501', 'staff'],
  ['55P03', 'busy'],
])('publication failure %s has actionable feedback', async (code, expected) => {
  rpc.mockResolvedValue({
    data: null,
    error: { code, message: 'Database failure' },
  })
  await expect(publishCmsDraft(review, 'request')).rejects.toThrow(
    new RegExp(expected, 'i'),
  )
})

const cacEntry = { service_key: 'thrift', fact_key: 'credits', value: '12.50' }
test('CAC fact saves send the protected request with the revision and year', async () => {
  rpc.mockResolvedValue({
    data: { changed: 1, added: 0, updated: 1, revision: 5 },
    error: null,
  })
  await expect(
    saveCmsCacFacts('draft', 4, 'request', 2026, [cacEntry]),
  ).resolves.toMatchObject({ revision: 5 })
  expect(rpc).toHaveBeenCalledWith('cms_set_cac_facts', {
    p_version: 'draft',
    p_revision: 4,
    p_request: 'request',
    p_year: 2026,
    p_entries: [cacEntry],
  })
})
test.each([
  ['40001', 'The draft changed. Reload it before saving CAC facts'],
  ['42501', 'Active staff access is required'],
  ['P0002', 'This draft is no longer available'],
  ['55P03', 'The draft is busy'],
])(
  'CAC fact save error %s keeps the entries and says what to do',
  async (code, text) => {
    rpc.mockResolvedValue({ data: null, error: { code, message: 'raw' } })
    await expect(
      saveCmsCacFacts('draft', 4, 'request', 2026, [cacEntry]),
    ).rejects.toThrow(text)
  },
)
test('CAC fact validation messages from the database are shown as written', async () => {
  rpc.mockResolvedValue({
    data: null,
    error: { code: 'P0001', message: 'Unknown CAC fact thrift/credits.' },
  })
  await expect(
    saveCmsCacFacts('draft', 4, 'request', 2026, [cacEntry]),
  ).rejects.toThrow('Unknown CAC fact thrift/credits.')
  rpc.mockResolvedValue({ data: null, error: { code: 'XX000', message: 'x' } })
  await expect(
    saveCmsCacFacts('draft', 4, 'request', 2026, [cacEntry]),
  ).rejects.toThrow('Unable to confirm the CAC fact save')
})
test('removing a CAC fact year sends the revision and request and maps the same errors', async () => {
  rpc.mockResolvedValue({ data: { removed: 30, revision: 6 }, error: null })
  await expect(
    removeCmsCacFactYear('draft', 5, 'request', 2026),
  ).resolves.toMatchObject({ removed: 30 })
  expect(rpc).toHaveBeenCalledWith('cms_remove_cac_fact_year', {
    p_version: 'draft',
    p_revision: 5,
    p_request: 'request',
    p_year: 2026,
  })
  rpc.mockResolvedValue({
    data: null,
    error: { code: '40001', message: 'raw' },
  })
  await expect(
    removeCmsCacFactYear('draft', 5, 'request', 2026),
  ).rejects.toThrow('The draft changed')
  rpc.mockResolvedValue({
    data: null,
    error: { code: 'P0001', message: 'No CAC facts are stored for 2026.' },
  })
  await expect(
    removeCmsCacFactYear('draft', 5, 'request', 2026),
  ).rejects.toThrow('No CAC facts are stored for 2026.')
})
test('CAC fact options are read for the edited draft', async () => {
  rpc.mockResolvedValue({ data: [], error: null })
  await listCacFactOptions('draft')
  expect(rpc).toHaveBeenCalledWith('cms_cac_fact_options', {
    p_version: 'draft',
  })
})
test('family CAC previews resolve against the draft while pinned sources keep the original call', async () => {
  rpc.mockResolvedValue({ data: { display_text: 'x' }, error: null })
  await previewFactTemplate(
    { kind: 'cac', service_key: 'thrift', fact_key: 'credits' },
    '{display_value}',
    'draft',
  )
  expect(rpc).toHaveBeenLastCalledWith('cms_preview_fact_template', {
    p_source: { kind: 'cac', service_key: 'thrift', fact_key: 'credits' },
    p_template: '{display_value}',
    p_version: 'draft',
  })
  await previewFactTemplate({ kind: 'cac', id: 'fact' }, '{value}', 'draft')
  expect(rpc).toHaveBeenLastCalledWith('cms_preview_fact_template', {
    p_source: { kind: 'cac', id: 'fact' },
    p_template: '{value}',
  })
})
