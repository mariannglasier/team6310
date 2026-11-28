import type { CmsJob, CmsJobFields } from '../../../services/cms'
export const jobFields = [
  { key: 'title', label: 'Job title', section: 'Job details', required: true },
  {
    key: 'soc_code',
    label: 'Occupation code (SOC)',
    section: 'Wage and occupation',
    required: true,
    info: 'The Standard Occupational Classification groups jobs by the work people do. BLS uses this code with the metropolitan area code to find wages for that work. Enter the code in NN-NNNN format.',
  },
  {
    key: 'description',
    label: 'Job description',
    section: 'Job details',
    multiline: true,
  },
  {
    key: 'area_code',
    label: 'Area code (metro for BLS)',
    section: 'Wage and occupation',
    required: true,
    info: 'Identifies the labor market for wage data. Automatic wages use a metropolitan area, which can include a city and nearby communities. BLS uses this code together with the occupation code.',
  },
  {
    key: 'area_name',
    label: 'Area name',
    section: 'Wage and occupation',
    required: true,
    info: 'Display name for the job’s area. The BLS lookup uses the area code.',
  },
  {
    key: 'geography_level',
    label: 'Geography level',
    section: 'Wage and occupation',
    required: true,
    info: 'Automatic wage updates support metropolitan areas. State-level jobs can have a staff-supplied wage.',
    options: [
      ['MSA', 'Metropolitan area'],
      ['STATE', 'State'],
    ],
  },
  {
    key: 'median_hourly_wage',
    label: 'Saved hourly wage (USD)',
    section: 'Wage and occupation',
    info: 'The amount used for pay in the published job. Enter a nonnegative amount with up to two decimal places. Required for an active job.',
  },
  {
    key: 'hours_per_week',
    label: 'Hours per week',
    section: 'Wage and occupation',
    required: true,
    info: 'Weekly hours used with the saved wage to calculate gross pay. Enter more than zero and at most 168 hours, with up to two decimal places.',
  },
  {
    key: 'wage_year',
    label: 'Minimum acceptable wage reporting year',
    section: 'Wage and occupation',
    info: 'BLS observations older than this year are rejected. Enter a year from 2000 to 2100. Required for an active job. Automatic updates record their reporting year separately.',
  },
  {
    key: 'needs_english_skills',
    label: 'Needs English skills',
    section: 'Requirements',
    options: [
      ['true', 'Yes'],
      ['false', 'No'],
    ],
  },
  {
    key: 'needs_computer_skills',
    label: 'Needs computer skills',
    section: 'Requirements',
    options: [
      ['true', 'Yes'],
      ['false', 'No'],
    ],
  },
  { key: 'entry_education', label: 'Entry education', section: 'Requirements' },
  {
    key: 'related_experience',
    label: 'Related experience',
    section: 'Requirements',
  },
  {
    key: 'on_job_training',
    label: 'On-the-job training',
    section: 'Requirements',
  },
  {
    key: 'requirements_notes',
    label: 'Requirements note',
    section: 'Requirements',
    multiline: true,
    info: 'The existing simulation_requirements.notes text is displayed by the individual job loader. Other stored JSON metadata is preserved unchanged; this note does not implement additional eligibility rules.',
  },
  {
    key: 'wage_source_url',
    label: 'Authored wage reference URL',
    info: 'Reference supplied by staff. A general BLS page identifies the provider, while accepted observations are shown in Hourly wage automatic updates.',
    section: 'Editorial references',
    required: true,
  },
  {
    key: 'requirements_source_url',
    label: 'Requirements source URL',
    section: 'Editorial references',
  },
  {
    key: 'reviewed_at',
    label: 'Authored source reviewed at',
    section: 'Editorial references',
    info: 'When staff reviewed the authored source. Required for an active job.',
  },
  {
    key: 'is_approved',
    label: 'Approved',
    section: 'Job availability',
    options: [
      ['false', 'No'],
      ['true', 'Yes'],
    ],
    info: 'Allows this job to be activated.',
  },
  {
    key: 'is_active',
    label: 'Active',
    section: 'Job availability',
    options: [
      ['false', 'No'],
      ['true', 'Yes'],
    ],
    info: 'Makes this job available to gameplay after publication.',
  },
] as const
export type JobKey = (typeof jobFields)[number]['key']
export type JobInput = Record<JobKey, string>
export const isSkillField = (key: JobKey) =>
  key === 'needs_english_skills' || key === 'needs_computer_skills'

export function jobValues(job: CmsJob | null): JobInput {
  return Object.fromEntries(
    jobFields.map(({ key }) => {
      const value =
        key === 'requirements_notes'
          ? job?.simulation_requirements.notes
          : job?.[key]
      return [
        key,
        value == null
          ? !job && (key === 'is_active' || key === 'is_approved')
            ? 'true'
            : !job && isSkillField(key)
              ? 'false'
              : ''
          : key === 'requirements_notes' && typeof value !== 'string'
            ? ''
            : String(value),
      ]
    }),
  ) as JobInput
}
export function jobPatch(
  input: JobInput,
  initial: JobInput,
  isNew: boolean,
): CmsJobFields {
  const patch: Record<string, unknown> = {}
  for (const field of jobFields) {
    const key = field.key,
      value = isSkillField(key) ? input[key] || 'false' : input[key]
    if (!isNew && value === initial[key]) continue
    if ('required' in field && field.required && !value.trim())
      throw new Error(`Enter ${field.label.toLowerCase()}.`)
    if (isNew && value === '' && !('required' in field)) continue
    if (isSkillField(key) || key === 'is_active' || key === 'is_approved')
      patch[key] = value === 'true'
    else if (key === 'wage_year') {
      if (
        value &&
        (!/^[0-9]+$/.test(value) ||
          Number(value) < 2000 ||
          Number(value) > 2100)
      )
        throw new Error('Wage year must be a whole year from 2000 to 2100.')
      patch[key] = value === '' ? null : Number(value)
    } else if (key === 'median_hourly_wage' || key === 'hours_per_week') {
      if (value === '' && key === 'median_hourly_wage') {
        patch[key] = null
        continue
      }
      if (
        !/^[0-9]+(\.[0-9]{1,2})?$/.test(value) ||
        (key === 'median_hourly_wage'
          ? Number(value) >= 100000000
          : Number(value) <= 0 || Number(value) > 168)
      )
        throw new Error(
          'Enter a finite exact hourly wage below $100 million and weekly hours greater than zero through 168, with at most two decimal places.',
        )
      patch[key] = value
    } else {
      if (key === 'soc_code' && !/^[0-9]{2}-[0-9]{4}$/.test(value))
        throw new Error('SOC code must have format NN-NNNN.')
      patch[key] = value === '' ? null : value
    }
  }
  if (input.is_active === 'true' && input.is_approved !== 'true')
    throw new Error('Approve the job or set Active to No.')
  return patch as CmsJobFields
}
