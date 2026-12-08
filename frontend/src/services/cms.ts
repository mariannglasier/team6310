import { getSupabaseClient } from './supabase'

export interface CmsDraft {
  version_id: string
  source_version: string | null
  name: string
  revision: number
  updated_at: string
}
export type FactSource =
  | { kind: 'cac'; id: string }
  | { kind: 'cac'; service_key: string; fact_key: string }
  | { kind: 'cpi'; series: string }
  | { kind: 'eia' }
  | {
      kind: 'acs'
      geography?: { state: string; place: string }
      table: string
      numerator: number[]
      denominator: number[]
      subtract: number[]
      average: boolean
    }

export interface CmsFact {
  scenario_id?: string
  version_id?: string
  original_role?: 'general' | 'cac' | null
  fact_role: 'general' | 'cac'
  semantic_key?: string
  fact_source?: FactSource | null
  text_template?: string | null
  display_text: string
  source_url: string
  reporting_period: string | null
  copy_kind: 'fact' | 'context'
  verified: boolean
  evidence?: unknown
}
export interface CmsChoice {
  choice_id: string | null
  scenario_id?: string
  choice_text: string
  response_text: string
  balance_change: string | number
  upfront_cost: string | number
  requires_cac: boolean
  next_scenario_id: string | null
}
export interface CmsScenario {
  image_path?: string | null
  default_day?: number | null
  scenario_id: string
  title: string
  description: string | null
  category_id: string | null
  persona_intent: string | null
  schedule_type: string | null
}
export interface CmsPersona {
  persona_id: string
  version_id: string
  name: string
  description: string | null
  general_starting_balance: string | number | null
  cac_financial_assistance_amount?: string | number
  weekly_income: string | number | null
  starting_job_id: string | null
  has_english_skills: boolean | null
  has_computer_skills: boolean | null
  image_path?: string | null
  tone?: string | null
}
export type PersonaFields = Partial<
  Pick<
    CmsPersona,
    | 'name'
    | 'description'
    | 'general_starting_balance'
    | 'cac_financial_assistance_amount'
    | 'has_english_skills'
    | 'has_computer_skills'
    | 'image_path'
    | 'tone'
  >
>
export interface CmsPersonaExpense {
  expense_id: string
  persona_id: string
  version_id: string
  name: string
  amount: string | number
  first_due_day: number
  scheduled_bill_day?: number | null
  repeat_interval_days: number | null
  late_fee_amount: string | number
}
export interface CmsExpenseInput extends Omit<
  CmsPersonaExpense,
  'expense_id' | 'persona_id' | 'first_due_day' | 'repeat_interval_days'
> {
  expense_id: string | null
  persona_id: string | null
  client_key?: string
  first_due_day: number | string
  repeat_interval_days: number | string | null
}
export interface CmsJob {
  job_id: string
  version_id: string
  soc_code: string
  title: string
  description: string | null
  area_code: string
  area_name: string
  geography_level: 'MSA' | 'STATE'
  wage_year: number | null
  median_hourly_wage: number | string | null
  hours_per_week: number | string
  weekly_gross_income: number | string | null
  entry_education: string | null
  related_experience: string | null
  on_job_training: string | null
  simulation_requirements: Record<string, unknown>
  wage_source_url: string
  requirements_source_url: string | null
  reviewed_at: string | null
  last_synced_at: string | null
  created_at: string
  is_approved: boolean
  is_active: boolean
  needs_english_skills: boolean | null
  needs_computer_skills: boolean | null
}
export type CmsJobFields = Partial<
  Omit<
    CmsJob,
    | 'job_id'
    | 'version_id'
    | 'weekly_gross_income'
    | 'created_at'
    | 'last_synced_at'
    | 'simulation_requirements'
  > & { requirements_notes: string | null }
>
export class CmsJobSaveUncertain extends Error {}
export interface CmsPublicationFinding {
  code: string
  severity: 'blocker' | 'warning' | 'information'
  origin: string
  message: string
  description: string
  basis: string
  affected: Record<string, unknown>[]
}
export interface CmsPublicationReport {
  version_id: string
  version_number: number
  revision: number
  validator: string
  heads: {
    individual: string | null
    group: string | null
    newest?: string | null
  }
  can_publish: boolean
  findings: CmsPublicationFinding[]
}
export interface CmsPublicationResult {
  version_id: string
  version_number: number
  revision: number
  published_at: string
  published_by: string | null
  principal?: 'staff' | 'maintenance'
  validator: string
}
export interface CmsPublishedEdition {
  version_id: string
  version_number: number
  published_at: string
  name: string
  source_version: string | null
  is_live?: boolean
  revision?: number
  playthrough_count?: number
  inherited_playthrough_count?: number
}
export class CmsPublicationUncertain extends Error {}
export class CmsPublicationBlocked extends Error {
  readonly report: CmsPublicationReport
  constructor(report: CmsPublicationReport) {
    super(
      'Publication blocked. Review the current saved edition and affected records.',
    )
    this.report = report
  }
}
export interface CmsPopupFields {
  cause_choice_id: string | null
  cause_bill_expense_id: string | null
  delay_in_days: string | number
  visible: boolean
  description: string | null
  missed_work_days: string | number
  weekly_pay_effect: 'unchanged' | 'zero' | 'add' | 'percent'
  weekly_pay_change: string | number
  balance_change: string | number
}

export interface CmsPopupEvent extends CmsPopupFields {
  popup_event_id: string
}

export interface CmsCacFact {
  service_key: string
  fact_key: string
  fact_title: string
  reporting_year: number
  value: number | string
  unit: string
  last_updated_at: string | null
}
export interface CmsCacService {
  service_key: string
  service_name: string
}
export interface CmsCacFactEntry {
  service_key: string
  fact_key: string
  value: string
}
export interface CmsCacFactOption {
  service_key: string
  fact_key: string
  title: string
  year: number
}

export interface CmsContent {
  workspace: CmsDraft
  edition?: {
    version_id: string
    version_number: number
    status: string
    published_at: string | null
  }
  publication?: CmsPublicationResult | null
  jobs?: CmsJob[]
  facts?: CmsFact[]
  choices?: CmsChoice[]
  scenarios: CmsScenario[]
  personas: CmsPersona[]
  bill_days?: number[]
  expenses?: CmsPersonaExpense[]
  popup_events?: CmsPopupEvent[]
  cac_facts?: CmsCacFact[]
  cac_services?: CmsCacService[]
  cac_facts_baseline?: boolean
  bill_links?: { expense_id: string; scenario_id: string; version_id: string }[]
  categories: { category_id: string; name: string }[]
}
export type ScenarioInput = Pick<
  CmsScenario,
  'title' | 'description' | 'category_id' | 'persona_intent'
> & {
  image_path?: string | null
  schedule_type?: string
  default_day?: number | null
  facts?: CmsFact[]
  choices?: CmsChoice[]
}
export class CmsPersonaSaveUncertain extends Error {}
async function rpc<T>(
  name: string,
  args?: Record<string, unknown>,
): Promise<T> {
  const client = await getSupabaseClient()
  let response
  try {
    response = await client.rpc(name, args)
  } catch (failure) {
    if (name === 'cms_recover_draft')
      throw new CmsPublicationUncertain(
        'Unable to confirm fresh-draft creation. Retry the same request before changing its name.',
      )
    if (name === 'cms_publish_draft')
      throw new CmsPublicationUncertain(
        'Unable to confirm publication. Retry the same request to resolve its outcome.',
      )
    if (name === 'cms_save_job')
      throw new CmsJobSaveUncertain(
        'Unable to confirm the job save. Use Check save to reload the draft.',
      )
    if (name === 'cms_save_persona_bundle')
      throw new CmsPersonaSaveUncertain(
        'Unable to confirm the persona save. Use Check save to reload the draft.',
      )
    throw failure
  }
  const { data, error } = response
  if (error) {
    if (name === 'cms_set_cac_facts' || name === 'cms_remove_cac_fact_year') {
      if (error.code === '40001')
        throw new Error(
          'The draft changed. Reload it before saving CAC facts. Your entries are still here.',
        )
      if (error.code === '42501')
        throw new Error(
          'Active staff access is required. Sign in again; your entries are still here.',
        )
      if (error.code === 'P0002')
        throw new Error(
          'This draft is no longer available. Reopen a saved draft; your entries are still here.',
        )
      if (error.code === '55P03' || error.code === '40P01')
        throw new Error(
          'The draft is busy. Wait a moment and retry the same save. Your entries are still here.',
        )
      if (error.code === 'P0001') throw new Error(error.message)
      throw new Error(
        'Unable to confirm the CAC fact save. Reload the draft to see what was saved.',
      )
    }
    if (name === 'cms_write_popup_event') {
      if (error.code === '40001') {
        throw new Error(
          'The draft changed. Reload it before editing popup events.',
        )
      }
      if (
        ['23502', '23503', '23514', '22P02', '22003', 'P0001'].includes(
          error.code,
        )
      ) {
        throw new Error(
          'Check the selected trigger, delay, description, and effect amounts.',
        )
      }
    }
    if (
      [
        'cms_publication_preflight',
        'cms_publish_draft',
        'cms_recover_draft',
        'cms_list_publications',
      ].includes(name)
    ) {
      if (error.code === '42501')
        throw new Error(
          'Active staff access is required. Sign in again; no edits were discarded.',
        )
      if (error.code === '40001')
        throw new Error(
          'Publication review is stale. The saved revision or published edition changed. Close and reopen publication review.',
        )
      if (error.code === '55P03' || error.code === '40P01')
        throw new Error(
          'The workspace is busy. Wait briefly and retry the same operation.',
        )
      if (error.code === 'P0002')
        throw new Error(
          'This workspace is no longer available. Reopen a saved workspace.',
        )
      if (error.code === 'P0001') {
        if (name === 'cms_publish_draft' && error.details) {
          let report: CmsPublicationReport | undefined
          try {
            report = JSON.parse(error.details) as CmsPublicationReport
          } catch {
            /* Plain database detail is not a report. */
          }
          if (
            report &&
            Array.isArray(report.findings) &&
            report.version_id === args?.p_version
          )
            throw new CmsPublicationBlocked(report)
        }
        throw new Error(error.message)
      }
      if (name === 'cms_recover_draft')
        throw new CmsPublicationUncertain(
          'Unable to confirm fresh-draft creation. Retry the same request before changing its name.',
        )
      if (name === 'cms_publish_draft')
        throw new CmsPublicationUncertain(
          'Publication outcome is uncertain. Retry the same request before continuing.',
        )
      throw new Error(
        'Unable to load publication information. Check your staff access and retry.',
      )
    }

    if (
      (name === 'cms_delete_draft' || name === 'cms_delete_scenario') &&
      (error.code === '23503' ||
        error.message?.includes('external dependencies'))
    )
      throw new Error(
        'This content is referenced by other records and cannot be deleted. Nothing was removed.',
      )
    if (name === 'cms_save_job' || name === 'cms_delete_job') {
      if (error.code === '42501')
        throw new Error(
          'Staff access is required. Sign in again before continuing; your edits are retained.',
        )
      if (error.code === '23505')
        throw new Error(
          'This SOC code already exists in this draft. Choose a different code; no changes were saved.',
        )
      if (error.code === 'P0001') throw new Error(error.message)
      if (error.code === 'P0002')
        throw new Error(
          'This draft is no longer available. Reopen a saved draft; your edits are retained.',
        )
      if (
        ['23514', '23502', '22003', '22007', '22008', '22P02'].includes(
          error.code,
        )
      )
        throw new Error(
          'Check job values: SOC NN-NNNN, geography MSA/STATE, wage year 2000–2100, finite exact wage/hours, valid review timestamp and active-job requirements. No changes were saved.',
        )
      if (error.code === '55P03')
        throw new Error(
          'The draft is busy. Wait a moment and retry the same operation.',
        )
      if (error.code !== '40001' && name === 'cms_save_job')
        throw new CmsJobSaveUncertain(
          'Unable to confirm the job save. Use Check save to reload the draft.',
        )
    }
    if (error.code === '40001')
      throw new Error(
        'This draft changed. Reload the draft before saving again. Your edits are still here.',
      )
    if (name === 'cms_delete_persona') {
      if (error.code === 'P0001')
        throw new Error(`Persona could not be deleted: ${error.message}`)
      if (error.code === '23503')
        throw new Error(
          'Other records still reference this persona or its expenses. Nothing was removed.',
        )
    }
    if (name === 'cms_set_bill_calendar' && error.code === 'P0001')
      throw new Error(error.message)
    if (name === 'cms_save_persona_bundle') {
      if (
        error.code === '23505' &&
        error.message?.includes('expense_household_reserved_day')
      )
        throw new Error('Schedule only one bill per day for this household.')
      if (
        error.code === '23503' &&
        error.message?.includes('expense_reserved_day')
      )
        throw new Error('Choose a reserved bill day from this edition.')
      if (error.code === '42501')
        throw new Error(
          'Your staff access could not be confirmed. Sign in again before saving. Your edits are still here.',
        )
      if (error.code === 'P0002')
        throw new Error(
          'This draft is no longer available. Reopen a saved draft before continuing. Your edits are still here.',
        )
      if (error.code === '55P03')
        throw new Error(
          'The draft is busy. Wait a moment and retry the same save. Your edits are still here.',
        )
      if (
        error.code === 'P0001' &&
        error.message?.includes('external dependencies')
      )
        throw new Error(
          'An expense is linked to a bill recap or another record and cannot be removed. No changes were saved. Restore the expense or reload the draft; your edits are still here.',
        )
      if (error.code === 'P0001')
        throw new Error(
          `Persona could not be saved: ${error.message}. Your edits are still here.`,
        )
      throw new CmsPersonaSaveUncertain(
        'Unable to confirm the persona save. Your edits are still here. Use Check save to reload the draft.',
      )
    }
    if (name === 'cms_set_numerical_connection') {
      if (error.code === '40001')
        throw new Error(
          'This draft changed. Reload the draft and review the field before retrying.',
        )
      if (error.code === 'P0001') throw new Error(error.message)
    }
    if (error.code === '42501')
      throw new Error(
        'Active staff access is required. Sign in again and retry.',
      )
    if (name === 'cms_save_scenario_content') {
      if (
        error.code === '22023' &&
        error.message === 'Pause automatic updates before editing this amount'
      )
        throw new Error('Pause automatic updates before editing this amount.')
      if (error.code === '23503')
        throw new Error(
          'A scenario, choice, or related record still references content changed by this save. No changes were saved.',
        )
      if (
        error.code === 'P0001' &&
        [
          'Invalid schedule',
          'Invalid choices',
          'Invalid choice ownership',
          'Complete choice text and response required',
          'Invalid choice money',
          'Destination must belong to draft',
          'Invalid scenario fact content',
        ].includes(error.message)
      )
        throw new Error(`${error.message}. No changes were saved.`)
    }
    throw new Error('The draft operation could not be completed. Try again.')
  }
  return data as T
}
export const listCmsDrafts = () => rpc<CmsDraft[]>('cms_list_drafts')
export const readCmsDraft = (id: string) =>
  rpc<CmsContent>('cms_read_draft', { p_version: id })
export const writeCmsPopupEvent = (
  version: string,
  revision: number,
  request: string,
  event: string | null,
  fields: CmsPopupFields | null,
) =>
  rpc<{ popup_event_id: string; revision: number }>('cms_write_popup_event', {
    p_version: version,
    p_revision: revision,
    p_request: request,
    p_event: event,
    p_fields: fields,
  })
export interface CmsCacFactSaveResult {
  changed: number
  added: number
  updated: number
  revision: number
}
export const saveCmsCacFacts = (
  version: string,
  revision: number,
  request: string,
  year: number,
  entries: CmsCacFactEntry[],
) =>
  rpc<CmsCacFactSaveResult>('cms_set_cac_facts', {
    p_version: version,
    p_revision: revision,
    p_request: request,
    p_year: year,
    p_entries: entries,
  })
export interface CmsCacFactYearRemoval {
  removed: number
  revision: number
}
export const removeCmsCacFactYear = (
  version: string,
  revision: number,
  request: string,
  year: number,
) =>
  rpc<CmsCacFactYearRemoval>('cms_remove_cac_fact_year', {
    p_version: version,
    p_revision: revision,
    p_request: request,
    p_year: year,
  })
export const listCacFactOptions = (version: string | null) =>
  rpc<CmsCacFactOption[]>('cms_cac_fact_options', { p_version: version })
export const createCmsDraft = (
  source: string | null,
  name: string,
  request: string,
) =>
  rpc<string>('cms_create_draft', {
    p_source: source,
    p_name: name,
    p_request: request,
  })
export const saveCmsScenario = (
  version: string,
  revision: number,
  request: string,
  id: string | null,
  input: ScenarioInput,
  billExpenseId?: string,
) => {
  if (!Array.isArray(input.facts))
    throw new Error(
      'Scenario facts are missing. Reload the draft before saving; no changes were sent.',
    )
  return rpc<{ scenario_id: string; revision: number }>(
    billExpenseId
      ? 'cms_create_bill_recap'
      : input.image_path === undefined
        ? 'cms_save_scenario_content'
        : 'cms_save_scenario_with_image',
    {
      ...(input.image_path === undefined
        ? {}
        : { p_image_path: input.image_path }),
      ...(billExpenseId
        ? { p_expense: billExpenseId }
        : {
            p_schedule: input.schedule_type ?? 'non_scheduled',
            p_day: input.default_day ?? null,
            p_scenario: id,
            p_persona: input.persona_intent,
          }),
      p_choices: input.choices ?? [],
      p_facts: (input.facts ?? []).map((f) => ({
        original_role: f.original_role ?? null,
        fact_role: f.fact_role,
        display_text: f.display_text,
        source_url: f.source_url,
        reporting_period: f.reporting_period,
        copy_kind: f.copy_kind,
        verified: f.verified,
        ...(f.fact_source !== undefined && {
          fact_source: f.fact_source,
          text_template: f.text_template ?? null,
        }),
      })),
      p_version: version,
      p_revision: revision,
      p_request: request,
      p_title: input.title,
      p_description: input.description,
      p_category: input.category_id,
    },
  )
}

export const deleteCmsDraft = (id: string, revision: number) =>
  rpc<void>('cms_delete_draft', { p_version: id, p_revision: revision })

export const deleteCmsScenario = (
  version: string,
  revision: number,
  request: string,
  scenario: string,
) =>
  rpc<{ revision: number }>('cms_delete_scenario', {
    p_version: version,
    p_revision: revision,
    p_request: request,
    p_scenario: scenario,
  })

// One atomic persona/expense bundle. Existing identities and ownership are retained.
export function saveCmsPersona(
  version: string,
  revision: number,
  request: string,
  id: string | null,
  fields: PersonaFields,
  expenses: readonly CmsExpenseInput[] | undefined,
) {
  if (!Array.isArray(expenses))
    throw new Error(
      'Expense data is missing. Reload the draft before saving; no changes were sent.',
    )
  if (
    expenses.some(
      (e) =>
        e.persona_id !== id ||
        e.version_id !== version ||
        (e.expense_id === null ? !e.client_key : !e.expense_id),
    )
  )
    throw new Error(
      'Expense relationships do not match this persona draft. Reload before saving; no changes were sent.',
    )
  const day = (value: number | string, label: string) => {
    if (
      !/^[0-9]+$/.test(String(value)) ||
      Number(value) < 1 ||
      Number(value) > 32767
    )
      throw new Error(`${label} must be a whole day from 1 to 32767.`)
    return Number(value)
  }
  const money = (value: string | number, label: string) => {
    if (
      !/^[0-9]+(\.[0-9]{1,2})?$/.test(String(value)) ||
      Number(value) >= 10000000000
    )
      throw new Error(
        `${label} must be a nonnegative USD amount below $10 billion with at most two decimal places.`,
      )
    return value
  }
  const payload = expenses.map((e) => {
    if (!e.name.trim())
      throw new Error('Enter a name for each scheduled expense.')
    return {
      expense_id: e.expense_id,
      ...(e.expense_id === null ? { client_key: e.client_key } : {}),
      name: e.name,
      amount: money(e.amount, `${e.name} amount`),
      ...(e.scheduled_bill_day !== undefined && {
        scheduled_bill_day: e.scheduled_bill_day,
      }),
      first_due_day: day(e.first_due_day, `${e.name} first due day`),
      repeat_interval_days:
        e.repeat_interval_days === null
          ? null
          : day(e.repeat_interval_days, `${e.name} repeat interval`),
      late_fee_amount: money(e.late_fee_amount, `${e.name} late fee`),
    }
  })
  return rpc<{ persona_id: string; revision: number }>(
    'cms_save_persona_bundle',
    {
      p_version: version,
      p_revision: revision,
      p_request: request,
      p_persona: id,
      p_fields: fields,
      p_expenses: payload,
    },
  )
}

export const deleteCmsPersona = (
  version: string,
  revision: number,
  request: string,
  persona: string,
) =>
  rpc<{ persona_id: string; revision: number }>('cms_delete_persona', {
    p_version: version,
    p_revision: revision,
    p_request: request,
    p_persona: persona,
  })

export const saveCmsJob = (
  version: string,
  revision: number,
  request: string,
  job: string | null,
  fields: CmsJobFields,
) =>
  rpc<{ job_id: string; revision: number }>('cms_save_job', {
    p_version: version,
    p_revision: revision,
    p_request: request,
    p_job: job,
    p_fields: fields,
  })
export const deleteCmsJob = (
  version: string,
  revision: number,
  request: string,
  job: string,
) =>
  rpc<{ job_id: string; revision: number }>('cms_delete_job', {
    p_version: version,
    p_revision: revision,
    p_request: request,
    p_job: job,
  })

export const setCmsBillCalendar = (
  version: string,
  revision: number,
  days: number[],
) =>
  rpc<number>('cms_set_bill_calendar', {
    p_version: version,
    p_revision: revision,
    p_days: days,
  })

export const preflightCmsPublication = (version: string) =>
  rpc<CmsPublicationReport>('cms_publication_preflight', { p_version: version })
export const publishCmsDraft = (
  report: CmsPublicationReport,
  request: string,
  setLive = false,
) =>
  rpc<CmsPublicationResult>('cms_publish_draft', {
    p_version: report.version_id,
    p_revision: report.revision,
    p_request: request,
    p_validator: report.validator,
    p_heads: report.heads,
    p_set_live: setLive,
  })
export const listCmsPublications = () =>
  rpc<CmsPublishedEdition[]>('cms_list_publications')
export interface EditionHistoryLocation {
  id: string
  label: string
  records: number
  successor: string | null
  valid: boolean
  decided: boolean
}
export type EditionHistoryMappings = Partial<
  Record<'personas' | 'choices' | 'bills', Record<string, string | null>>
>
export interface EditionDeletionReview {
  target: string | null
  fingerprint: string
  live: boolean
  active_runs: number
  active_individual_runs_to_discard?: number
  open_groups: number
  individual_runs?: number
  groups: number
  group_votes: number
  personas: EditionHistoryLocation[]
  choices: (EditionHistoryLocation & { scenario: string; personas: string[] })[]
  bills: (EditionHistoryLocation & {
    persona: string | null
    source_persona: string
  })[]
  destination_personas: { id: string; name: string }[]
  destination_scenarios: {
    id: string
    title: string
    persona_id: string | null
    persona: string | null
    choices: { id: string; label: string }[]
  }[]
  destination_bills: { id: string; persona_id: string; label: string }[]
}
export const reviewCmsPublishedDeletion = (
  source: string,
  target: string | null,
  mappings: EditionHistoryMappings,
) =>
  rpc<EditionDeletionReview>('cms_review_published_deletion', {
    p_source: source,
    p_target: target,
    p_mappings: mappings,
  })
export const deleteCmsPublishedEdition = (
  source: string,
  review: EditionDeletionReview,
  mappings: EditionHistoryMappings,
) =>
  rpc<{ version_id: string; migrated: number; discarded: number }>(
    'cms_delete_published_edition',
    {
      p_source: source,
      p_target: review.target,
      p_mappings: mappings,
      p_fingerprint: review.fingerprint,
    },
  )
export const setCmsLiveEdition = (id: string) =>
  rpc<string>('cms_set_live_content_version', { p_version: id })
export const recoverCmsDraft = (
  report: CmsPublicationReport,
  name: string,
  request: string,
  source = report.heads.individual,
) =>
  rpc<string>('cms_recover_draft', {
    p_version: report.version_id,
    p_revision: report.revision,
    p_source: source,
    p_name: name,
    p_request: request,
  })

export type NumericalDestination =
  | { table: 'choices'; column: 'balance_change' | 'upfront_cost' }
  | { table: 'popup_events'; column: 'balance_change' }
  | { table: 'jobs'; column: 'median_hourly_wage' }
  | { table: 'persona_expenses'; column: 'amount' | 'late_fee_amount' }
  | { table: 'scenario_edition_prices'; column: 'clothing_cost' }

export interface NumericalCalculation {
  key: string
  label: string
  provider: string
  context?: string
  baseline?: number
  baseline_period?: string
  series?: string
}

export interface NumericalSourceEvidence {
  provider: string
  period: string | null
  accepted_at: string | null
  simulated: boolean
  input: number | null
  unit:
    'hourly' | 'annual' | 'market_rent' | 'electricity_bill' | 'index' | null
  series: string | null
  citation: string | null
  archive_url?: string
  archive_release?: string
  baseline_index: number | null
  baseline_period: string | null
  soc?: string | null
  area?: string | null
  bedrooms?: number | null
  share?: number | null
  listings?: number | null
  zip_count?: number | null
}

interface WageCoordinates {
  soc: string | null
  area: string | null
  area_name: string | null
  geography: string | null
}

export interface NumericalWageContext extends WageCoordinates {
  title: string
  hours: number
  weekly_gross: number | null
  previous: WageCoordinates | null
}

export interface NumericalField {
  exists: boolean
  value: number | null
  status: 'confirmed' | 'paused' | 'ambiguous' | 'missing' | null
  overridden: boolean
  issue: string | null
  unavailable_reason?: string | null
  wage_context?: NumericalWageContext | null
  source_evidence?: NumericalSourceEvidence | null
  last_applied_evidence?: NumericalSourceEvidence | null
  connected: NumericalCalculation | null
  calculations: NumericalCalculation[]
  cached_results?: Record<
    string,
    { cents: number; period: string; recorded_at: string }
  >
  observation: {
    simulated?: boolean
    cents: number
    period: string | null
    recorded_at: string
  } | null
  latest: {
    recorded_at: string
    outcome: string
    available: boolean
    warning: string | null
  } | null
  history: {
    before_cents: number
    after_cents: number
    period: string | null
    recorded_at: string
    version_id: string
    simulated?: boolean
  }[]
  events: {
    event_id?: number
    action?: string
    actor?: string | null
    status: NonNullable<NumericalField['status']>
    overridden: boolean
    recorded_at: string
  }[]
}

export interface NumericalOverviewObject {
  kind: NumericalDestination['table']
  id: string
  parent: string | null
  title: string
  persona: string | null
  fields: {
    column: NumericalDestination['column']
    status: NumericalField['status']
    overridden: boolean
    available: boolean
    needs_review: boolean
  }[]
}

export const readNumericalOverview = (version: string) =>
  rpc<NumericalOverviewObject[]>('cms_numerical_overview', {
    p_version: version,
  })

export const readNumericalField = (
  version: string,
  row: string,
  destination: NumericalDestination,
) =>
  rpc<NumericalField>('cms_numerical_field_details', {
    p_version: version,
    p_row: row,
    p_table: destination.table,
    p_column: destination.column,
  })

export const setNumericalConnection = (
  workspace: CmsDraft,
  row: string,
  destination: NumericalDestination,
  action: 'pause' | 'confirm' | 'remove',
  calculation?: string,
) =>
  rpc<number>('cms_set_numerical_connection', {
    p_version: workspace.version_id,
    p_revision: workspace.revision,
    p_row: row,
    p_table: destination.table,
    p_column: destination.column,
    p_action: action,
    p_calculation: calculation ?? null,
  })

export const saveCmsClothingPrice = (
  workspace: CmsDraft,
  request: string,
  amount: string,
) =>
  rpc<number>('cms_save_clothing_price', {
    p_version: workspace.version_id,
    p_revision: workspace.revision,
    p_request: request,
    p_amount: amount,
  })

export interface CmsFactObservation {
  published_text: string | null
  saved_text: string | null
  warning: string
  sample: {
    value: number
    unit: string
    geography: string
    period: string
    citation: string
    recorded_at: string
    evidence: unknown
  } | null
}

export const readFactObservation = (
  version: string,
  scenario: string,
  role: CmsFact['fact_role'],
) =>
  rpc<CmsFactObservation>('cms_fact_observation_preview', {
    p_version: version,
    p_scenario: scenario,
    p_role: role,
  })

export const listFactServiceOptions = () =>
  rpc<{ id: string; title: string; year: number | null }[]>(
    'cms_fact_service_options',
  )

export async function listAcsGeographies(state?: string) {
  const client = await getSupabaseClient()
  const { data, error } = await client.functions.invoke<{
    options: { code: string; name: string }[]
  }>('preview-scenario-fact', { body: { operation: 'acs-geographies', state } })
  if (error || !Array.isArray(data?.options)) {
    throw new Error('Could not load Census locations.')
  }
  return data.options
}

interface ResolvedFact {
  display_text: string
  source_url: string
  reporting_period: string
  evidence?: { geography?: string }
}

export async function previewFactTemplate(
  source: FactSource,
  template: string,
  version?: string | null,
) {
  const client = await getSupabaseClient()
  // Fact-family CAC connections resolve against the edition being edited.
  const cached = await client.rpc(
    'cms_preview_fact_template',
    source.kind === 'cac' && 'service_key' in source
      ? { p_source: source, p_template: template, p_version: version ?? null }
      : { p_source: source, p_template: template },
  )
  if (cached.error) {
    if (cached.error.code === 'P0001') throw new Error(cached.error.message)
    throw new Error('Could not read the fact preview from the database.')
  }
  if (cached.data || source.kind === 'cac')
    return cached.data as ResolvedFact | null

  const { data, error } = await client.functions.invoke<{
    resolved: ResolvedFact | null
  }>('preview-scenario-fact', { body: { source, template } })
  if (error || !data) {
    throw new Error(
      'No cached reading is available, and the preview service could not fetch one.',
    )
  }
  return data.resolved
}
