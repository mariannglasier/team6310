import { FieldInspection } from '../../../components/ui/fieldInspection'
import {
  NumericalAmountField,
  type NumericalControls,
} from './NumericalUpdates'
import { useEffect, useState } from 'react'
import { Button } from '../../../components/ui/Button'
import { DeleteControl } from '../../../components/ui/DeleteControl'
import { Dialog } from '../../../components/ui/Dialog'
import { FieldInfo } from '../../../components/ui/FieldInfo'
import {
  Form,
  TextField,
  TextAreaField,
  SelectField,
  RequiredFieldLegend,
} from '../../../components/ui/FormFields'
import { DetailList } from '../../../components/admin/AdminBits'
import { money, formatDate } from '../../../components/admin/format'
import { parseUsdCents } from '../../../services/contentService'
import {
  CmsJobSaveUncertain,
  readCmsDraft,
  saveCmsJob,
  deleteCmsJob,
  type CmsContent,
  type CmsJob,
} from '../../../services/cms'
import {
  isSkillField,
  jobFields,
  jobValues,
  jobPatch,
  type JobInput,
} from './jobFields'

function utcPickerValue(value: string) {
  const instant = new Date(value)
  return Number.isNaN(instant.getTime())
    ? ''
    : instant.toISOString().slice(0, 19)
}

function ReviewTimestamp({
  label,
  labelAction,
  required,
  value,
  saved,
  onChange,
}: {
  label: string
  labelAction: React.ReactNode
  required: boolean
  value: string
  saved: string
  onChange: (value: string) => void
}) {
  const savedValue = utcPickerValue(saved)
  return (
    <div>
      <TextField
        label={label}
        labelAction={labelAction}
        required={required}
        hint="Enter the date and time in UTC."
        type="datetime-local"
        step={1}
        value={utcPickerValue(value)}
        onChange={(event) => {
          const entered = event.target.value
          const instant = new Date(`${entered}Z`)
          if (!entered) onChange('')
          else if (!Number.isNaN(instant.getTime())) {
            const iso = instant.toISOString()
            onChange(utcPickerValue(iso) === savedValue ? saved : iso)
          }
        }}
      />
      <Button
        variant="secondary"
        onClick={() => onChange(new Date().toISOString())}
      >
        Set to current time
      </Button>
      {savedValue && (
        <p className="admin-muted">
          Saved review ·{' '}
          {new Date(saved).toLocaleString(undefined, {
            dateStyle: 'medium',
            timeStyle: 'long',
          })}
        </p>
      )}
    </div>
  )
}

function gross(job: CmsJob | null) {
  if (job?.weekly_gross_income == null) return 'Not available'
  try {
    return money(parseUsdCents(job.weekly_gross_income, 'weekly gross'))
  } catch {
    return `${job.weekly_gross_income} (stored value)`
  }
}
export function JobEditor({
  content,
  busy,
  navigate,
  perform,
  onDirtyChange,
  onEdit,
  onSaved,
  numerical,
}: {
  numerical?: NumericalControls
  content: CmsContent
  busy: boolean
  navigate: (action: () => void) => void
  perform: (action: () => Promise<void>) => Promise<void>
  onDirtyChange: (dirty: boolean) => void
  onEdit: () => void
  onSaved: (content: CmsContent, message?: string) => Promise<void>
}) {
  const readOnly = content.edition?.status === 'published'
  const [query, setQuery] = useState('')
  const [draft, setDraft] = useState<{
    job: CmsJob | null
    initial: JobInput
    input: JobInput
    revision: number
  } | null>(null)
  const [request, setRequest] = useState<{
    payload: string
    id: string
  } | null>(null)
  const [recovering, setRecovering] = useState<{ savedId?: string } | null>(
    null,
  )
  const [validation, setValidation] = useState('')
  const [removing, setRemoving] = useState<{
    job: CmsJob
    revision: number
    request: string
  } | null>(null)
  const [deleteError, setDeleteError] = useState('')
  const dirty =
    !!draft &&
    (recovering !== null ||
      JSON.stringify(draft.input) !== JSON.stringify(draft.initial))
  useEffect(() => {
    onDirtyChange(dirty)
  }, [dirty, onDirtyChange])
  useEffect(() => () => onDirtyChange(false), [onDirtyChange])
  function edit(job: CmsJob | null, loaded = content, clear = true) {
    const initial = jobValues(job)
    setDraft({
      job,
      initial,
      input: initial,
      revision: loaded.workspace.revision,
    })
    setRequest(null)
    setRecovering(null)
    setValidation('')
    if (clear) onEdit()
  }
  const jobs = content.jobs?.filter((job) =>
    `${job.title} ${job.soc_code}`
      .toLowerCase()
      .includes(query.trim().toLowerCase()),
  )
  const hasRequired =
    !!draft &&
    jobFields.some(
      (field) =>
        ('required' in field &&
          field.required &&
          (!draft.job ||
            draft.input[field.key] !== draft.initial[field.key])) ||
        (draft.input.is_active === 'true' &&
          ['median_hourly_wage', 'wage_year', 'reviewed_at'].includes(
            field.key,
          )),
    )
  return (
    <>
      <div className="cms-columns">
        <section className="admin-card" aria-label="Job library">
          <div className="cms-draft-heading">
            <h3>Job library</h3>
            {!readOnly && (
              <Button
                disabled={busy || !jobs}
                onClick={() => navigate(() => edit(null))}
              >
                New job
              </Button>
            )}
          </div>
          <TextField
            label="Search jobs"
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
          />
          {!jobs ? (
            <p role="alert">
              Job data is unavailable. Reload the draft before editing.
            </p>
          ) : (
            <>
              <p className="admin-muted">{jobs.length} jobs</p>
              <ul className="cms-library">
                {jobs.map((job) => (
                  <li key={job.job_id} className="cms-scenario-item">
                    <button
                      type="button"
                      disabled={busy}
                      aria-current={
                        draft?.job?.job_id === job.job_id ? 'true' : undefined
                      }
                      onClick={() => navigate(() => edit(job))}
                    >
                      <strong>{job.title || 'Untitled job'}</strong>{' '}
                      <span>
                        SOC {job.soc_code} ·{' '}
                        {job.is_active ? 'Active' : 'Inactive'} ·{' '}
                        {job.is_approved ? 'Approved' : 'Not approved'}
                      </span>
                    </button>
                    {!readOnly && (
                      <DeleteControl
                        className="cms-scenario-delete"
                        disabled={busy}
                        label={`Delete job ${job.title}`}
                        onClick={() =>
                          navigate(() => {
                            setDeleteError('')
                            setRemoving({
                              job,
                              revision: content.workspace.revision,
                              request: crypto.randomUUID(),
                            })
                          })
                        }
                      />
                    )}
                  </li>
                ))}
              </ul>
              {!jobs.length && <p>No jobs match this search.</p>}
            </>
          )}
        </section>
        <section className="admin-card" aria-label="Job editor">
          {!draft ? (
            <>
              <h3>Select a job</h3>
              <p>Choose a job from this draft, or create a new job.</p>
            </>
          ) : (
            <Form
              aria-label="Job editor"
              requiredIndicator="asterisk"
              onSubmit={(event) => {
                event.preventDefault()
                if (readOnly) return
                onEdit()
                let fields
                try {
                  fields = jobPatch(
                    draft.input,
                    draft.initial,
                    draft.job === null,
                  )
                  setValidation('')
                } catch (failure) {
                  setValidation(
                    failure instanceof Error
                      ? failure.message
                      : 'Check job values.',
                  )
                  return
                }
                void perform(async () => {
                  if (recovering) {
                    const loaded = await readCmsDraft(
                      content.workspace.version_id,
                    )
                    if (loaded.workspace.revision !== draft.revision) {
                      const id = recovering.savedId ?? draft.job?.job_id
                      await onSaved(
                        loaded,
                        recovering.savedId
                          ? 'Saved and reloaded from the database.'
                          : 'Draft reloaded. Check whether your changes were saved before making them again.',
                      )
                      const item = loaded.jobs?.find(
                        (item) => item.job_id === id,
                      )
                      if (item) edit(item, loaded, false)
                      else {
                        setDraft(null)
                        setRecovering(null)
                        setRequest(null)
                      }
                      return
                    }
                    if (recovering.savedId)
                      throw new Error(
                        'The saved revision could not be loaded. Check again shortly.',
                      )
                  }
                  const payload = JSON.stringify([
                    content.workspace.version_id,
                    draft.revision,
                    draft.job?.job_id,
                    fields,
                  ])
                  const id =
                    request?.payload === payload
                      ? request.id
                      : crypto.randomUUID()
                  setRequest({ payload, id })
                  let saved
                  try {
                    saved = await saveCmsJob(
                      content.workspace.version_id,
                      draft.revision,
                      id,
                      draft.job?.job_id ?? null,
                      fields,
                    )
                  } catch (failure) {
                    if (failure instanceof CmsJobSaveUncertain)
                      setRecovering({})
                    throw failure
                  }
                  setRecovering({ savedId: saved.job_id })
                  let loaded: CmsContent
                  try {
                    loaded = await readCmsDraft(content.workspace.version_id)
                    if (
                      !loaded.jobs?.some((job) => job.job_id === saved.job_id)
                    )
                      throw new Error('Missing job readback')
                    await onSaved(loaded)
                  } catch {
                    throw new Error(
                      'The job save may have completed, but it could not be reloaded. Use Check save to reload the draft.',
                    )
                  }
                  edit(
                    loaded.jobs!.find((job) => job.job_id === saved.job_id)!,
                    loaded,
                    false,
                  )
                })
              }}
            >
              {!readOnly && (
                <div className="cms-save-controls">
                  <Button type="submit" loading={busy}>
                    {recovering ? 'Check save' : 'Save Changes'}
                  </Button>
                  <div className="cms-save-status">
                    <span
                      aria-live="polite"
                      className={dirty ? 'cms-unsaved' : 'admin-muted'}
                    >
                      {recovering
                        ? 'Save awaiting confirmation'
                        : dirty
                          ? 'Unsaved changes'
                          : 'No unsaved changes'}
                    </span>
                    <RequiredFieldLegend show={hasRequired} />
                  </div>
                </div>
              )}
              <h3>{draft.job ? (readOnly ? 'Job' : 'Edit job') : 'New job'}</h3>
              {validation && (
                <p role="alert" className="ui-field__error">
                  {validation}
                </p>
              )}
              {recovering && (
                <p>
                  Check save to reload the draft and resolve the result before
                  editing further.
                </p>
              )}
              <FieldInspection value={readOnly}>
                <fieldset
                  disabled={busy || recovering !== null}
                  className="cms-editor-fields"
                >
                  {[
                    'Job details',
                    'Wage and occupation',
                    'Requirements',
                    'Job availability',
                    'Editorial references',
                  ].map((section) => (
                    <section className="cms-job-section" key={section}>
                      <h4>{section}</h4>
                      {section === 'Job availability' && (
                        <p className="cms-job-wide admin-muted">
                          New jobs start approved and active. To save a job for
                          later, set Active to No.
                        </p>
                      )}
                      {jobFields
                        .filter((field) => field.section === section)
                        .map((field) => {
                          const labelAction =
                            'info' in field ? (
                              <FieldInfo
                                label={field.label}
                                text={field.info}
                              />
                            ) : undefined
                          const required =
                            ('required' in field &&
                              field.required &&
                              (!draft.job ||
                                draft.input[field.key] !==
                                  draft.initial[field.key])) ||
                            (draft.input.is_active === 'true' &&
                              [
                                'median_hourly_wage',
                                'wage_year',
                                'reviewed_at',
                              ].includes(field.key))
                          const setValue = (value: string) =>
                            setDraft({
                              ...draft,
                              input: { ...draft.input, [field.key]: value },
                            })
                          const common = {
                            label: field.label,
                            labelAction,
                            required,
                            value: isSkillField(field.key)
                              ? draft.input[field.key] || 'false'
                              : draft.input[field.key],
                            onChange: (
                              e: React.ChangeEvent<
                                | HTMLInputElement
                                | HTMLTextAreaElement
                                | HTMLSelectElement
                              >,
                            ) => setValue(e.target.value),
                          }
                          if (field.key === 'reviewed_at')
                            return (
                              <ReviewTimestamp
                                key={field.key}
                                {...common}
                                saved={draft.initial.reviewed_at}
                                onChange={setValue}
                              />
                            )
                          if ('options' in field)
                            return (
                              <SelectField {...common} key={field.key}>
                                {field.key === 'geography_level' && (
                                  <option value="">Choose a geography</option>
                                )}
                                {field.options.map(([value, label]) => (
                                  <option key={value} value={value}>
                                    {label}
                                  </option>
                                ))}
                              </SelectField>
                            )
                          if (field.key === 'median_hourly_wage')
                            return (
                              <NumericalAmountField
                                {...common}
                                key={field.key}
                                inputMode="decimal"
                                controls={
                                  numerical
                                    ? {
                                        ...numerical,
                                        disabled:
                                          numerical.disabled || dirty || busy,
                                        onSaved: async (loaded, message) => {
                                          const item = loaded.jobs?.find(
                                            (item) =>
                                              item.job_id === draft.job?.job_id,
                                          )
                                          if (item) edit(item, loaded, false)
                                          await onSaved(loaded, message)
                                        },
                                      }
                                    : undefined
                                }
                                row={draft.job?.job_id ?? null}
                                destination={{
                                  table: 'jobs',
                                  column: 'median_hourly_wage',
                                }}
                              />
                            )
                          return 'multiline' in field ? (
                            <TextAreaField
                              {...common}
                              key={field.key}
                              rows={3}
                            />
                          ) : (
                            <TextField
                              {...common}
                              key={field.key}
                              inputMode={
                                [
                                  'median_hourly_wage',
                                  'hours_per_week',
                                ].includes(field.key)
                                  ? 'decimal'
                                  : field.key === 'wage_year'
                                    ? 'numeric'
                                    : undefined
                              }
                            />
                          )
                        })}
                      {section === 'Wage and occupation' && (
                        <div className="cms-job-wide">
                          <div className="admin-figures">
                            <div>
                              <span className="admin-figures__value">
                                {gross(draft.job)}
                              </span>
                              <span>Weekly gross (saved, read-only)</span>
                              {draft.job && (
                                <p className="admin-muted">
                                  Saved hourly wage ×{' '}
                                  {Number(draft.job.hours_per_week)} saved hours
                                  per week.
                                </p>
                              )}
                            </div>
                          </div>
                        </div>
                      )}
                    </section>
                  ))}
                  <details>
                    <summary>Record history</summary>
                    <DetailList
                      items={[
                        {
                          label: 'Imported wage sync · Read-only',
                          value: formatDate(draft.job?.last_synced_at ?? null),
                        },
                        {
                          label: 'Created · Read-only',
                          value: formatDate(draft.job?.created_at ?? null),
                        },
                      ]}
                    />
                  </details>
                </fieldset>
              </FieldInspection>
            </Form>
          )}
        </section>
      </div>
      <Dialog
        open={removing !== null}
        title="Delete job?"
        description={`Delete “${removing?.job.title ?? ''}” from this draft? Persona, gameplay or other references will block deletion. Published sources are unchanged.`}
        onDismiss={() => setRemoving(null)}
        dismissLabel="Cancel"
        dismissDisabled={busy}
      >
        {deleteError && <p role="alert">{deleteError}</p>}
        <Button
          variant="danger"
          loading={busy}
          onClick={() =>
            void perform(async () => {
              if (!removing) return
              try {
                await deleteCmsJob(
                  content.workspace.version_id,
                  removing.revision,
                  removing.request,
                  removing.job.job_id,
                )
                const loaded = await readCmsDraft(content.workspace.version_id)
                await onSaved(loaded, 'Job deleted.')
                setDraft(null)
                setRecovering(null)
                setRemoving(null)
              } catch (failure) {
                setDeleteError(
                  `${failure instanceof Error ? failure.message : 'Unable to confirm deletion.'} If the result is unclear, reload the draft to check whether the job is still there.`,
                )
              }
            })
          }
        >
          Delete job
        </Button>
      </Dialog>
    </>
  )
}
