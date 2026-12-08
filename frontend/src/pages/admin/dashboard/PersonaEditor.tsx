import { FieldInspection } from '../../../components/ui/fieldInspection'
import { type NumericalControls } from './NumericalUpdates'
import { useEffect, useRef, useState } from 'react'
import { Badge, DetailList } from '../../../components/admin/AdminBits'
import { money } from '../../../components/admin/format'
import { Button } from '../../../components/ui/Button'
import { FieldInfo } from '../../../components/ui/FieldInfo'
import { DeleteControl } from '../../../components/ui/DeleteControl'
import { Dialog } from '../../../components/ui/Dialog'
import { PersonaAvatar } from '../../../components/simulation/PersonaAvatar'
import { avatarTone } from '../../../components/simulation/avatars'
import {
  personaImageTypes,
  uploadPersonaImage,
  validatePersonaImage,
} from '../../../services/personaImages'
import { PersonaExpenseCards } from './PersonaExpenseCards'
import { expenseKey } from './personaExpenses'
import {
  Form,
  RequiredFieldLegend,
  TextField,
  TextAreaField,
  SelectField,
} from '../../../components/ui/FormFields'
import { parseUsdCents } from '../../../services/contentService'
import {
  CmsPersonaSaveUncertain,
  readCmsDraft,
  saveCmsPersona,
  deleteCmsPersona,
  type CmsContent,
  type CmsPersona,
  type CmsExpenseInput,
  type PersonaFields,
} from '../../../services/cms'

type Values = {
  name: string
  description: string
  balance: string
  assistance: string
  english: string
  computer: string
  tone: string
}
function values(persona: CmsPersona | null): Values {
  const skill = (value: boolean | null | undefined) =>
    value == null ? '' : value ? 'yes' : 'no'
  return {
    name: persona?.name ?? '',
    description: persona?.description ?? '',
    assistance: String(persona?.cac_financial_assistance_amount ?? 0),
    balance:
      persona?.general_starting_balance == null
        ? ''
        : String(persona.general_starting_balance),
    english: skill(persona?.has_english_skills),
    computer: skill(persona?.has_computer_skills),
    tone: persona?.tone ?? '',
  }
}
function amount(value: string | number | null) {
  if (value === null) return 'Not configured'
  try {
    return money(parseUsdCents(value, 'stored amount'))
  } catch {
    return `${value} (stored value)`
  }
}

export function PersonaEditor({
  content,
  busy,
  navigate,
  perform,
  onDirtyChange,
  onEdit,
  onSaved,
  onOpenPopup,
  numerical,
  focusExpense,
  onOpenBillRecap,
  onCreateBillRecap,
}: {
  numerical?: NumericalControls
  onOpenBillRecap?: (expenseId: string) => void
  onCreateBillRecap?: (expenseId: string) => void
  focusExpense?: CmsExpenseInput
  content: CmsContent
  busy: boolean
  navigate: (action: () => void) => void
  perform: (action: () => Promise<void>) => Promise<void>
  onDirtyChange: (dirty: boolean) => void
  onEdit: () => void
  onOpenPopup?: (id: string) => void
  onSaved: (content: CmsContent, message?: string) => Promise<void>
}) {
  const readOnly = content.edition?.status === 'published'
  const [query, setQuery] = useState('')
  const [draft, setDraft] = useState<{
    persona: CmsPersona | null
    initial: Values
    input: Values
    revision: number
    expenses: CmsExpenseInput[] | undefined
    initialExpenses: string
  } | null>(() => {
    if (!focusExpense) return null
    const persona = content.personas.find(
      (row) => row.persona_id === focusExpense.persona_id,
    )
    if (!persona) return null
    const initial = values(persona)
    const expenses = content.expenses?.filter(
      (row) => row.persona_id === persona.persona_id,
    )
    return {
      persona,
      initial,
      input: initial,
      revision: content.workspace.revision,
      expenses,
      initialExpenses: JSON.stringify(expenses),
    }
  })
  const [request, setRequest] = useState<{
    payload: string
    id: string
  } | null>(null)
  const [validation, setValidation] = useState('')
  const [image, setImage] = useState<{ file: File; url: string }>()
  useEffect(() => {
    if (image) return () => URL.revokeObjectURL(image.url)
  }, [image])
  const [imageError, setImageError] = useState('')
  const uploadedImage = useRef<{ file: File; path: string }>(undefined)
  const [recovering, setRecovering] = useState<{ savedId?: string } | null>(
    null,
  )
  const [removingExpense, setRemovingExpense] =
    useState<CmsExpenseInput | null>(null)
  const [expenseError, setExpenseError] = useState('')
  const [removingPersona, setRemovingPersona] = useState<{
    persona: CmsPersona
    request: string
    revision: number
  } | null>(null)
  const [deleteError, setDeleteError] = useState('')
  const linked = new Set(
    content.bill_links?.map((link) => link.expense_id) ?? [],
  )
  const dirty =
    draft !== null &&
    (recovering !== null ||
      image !== undefined ||
      JSON.stringify(draft.input) !== JSON.stringify(draft.initial) ||
      JSON.stringify(draft.expenses) !== draft.initialExpenses)
  useEffect(() => {
    onDirtyChange(dirty)
  }, [dirty, onDirtyChange])
  useEffect(() => () => onDirtyChange(false), [onDirtyChange])
  function edit(
    persona: CmsPersona | null,
    loaded = content,
    clearFeedback = true,
  ) {
    const initial = values(persona)
    const expenses = persona
      ? loaded.expenses?.filter((e) => e.persona_id === persona.persona_id)
      : []
    setDraft({
      persona,
      initial,
      input: initial,
      revision: loaded.workspace.revision,
      expenses,
      initialExpenses: JSON.stringify(expenses),
    })
    setRequest(null)
    setRecovering(null)
    setValidation('')
    setImage(undefined)
    setImageError('')
    uploadedImage.current = undefined
    if (clearFeedback) onEdit()
  }
  function fields(): PersonaFields {
    if (!draft) return {}
    const { input, initial, persona } = draft
    const patch: PersonaFields = {}
    if (!persona || input.name !== initial.name) {
      if (!input.name.trim()) throw new Error('Enter a persona name.')
      patch.name = input.name.trim()
    }
    if (!persona || input.description !== initial.description) {
      if (!input.description.trim())
        throw new Error(
          'Enter a description. An existing missing description can be left unchanged.',
        )
      patch.description = input.description
    }
    if (!persona || input.balance !== initial.balance) {
      if (
        !/^[0-9]+(\.[0-9]{1,2})?$/.test(input.balance) ||
        Number(input.balance) >= 10000000000
      )
        throw new Error(
          'Enter a starting balance from $0 to less than $10 billion, with at most two decimal places.',
        )
      patch.general_starting_balance = input.balance
    }
    if (input.assistance !== initial.assistance) {
      if (
        !/^[0-9]+(\.[0-9]{1,2})?$/.test(input.assistance) ||
        Number(input.assistance) >= 10000000000
      )
        throw new Error(
          'Enter a CAC financial assistance amount from $0 to less than $10 billion, with at most two decimal places.',
        )
      patch.cac_financial_assistance_amount = input.assistance
    }
    if (!persona || input.english !== initial.english) {
      if (!['yes', 'no'].includes(input.english))
        throw new Error('Choose Yes or No for English skills.')
      patch.has_english_skills = input.english === 'yes'
    }
    if (!persona || input.computer !== initial.computer) {
      if (!['yes', 'no'].includes(input.computer))
        throw new Error('Choose Yes or No for computer skills.')
      patch.has_computer_skills = input.computer === 'yes'
    }
    if (input.tone !== initial.tone) patch.tone = input.tone
    return patch
  }
  const filtered = content.personas.filter((p) =>
    p.name.toLowerCase().includes(query.toLowerCase()),
  )
  return (
    <>
      <div className="cms-columns">
        <section aria-label="Persona library" className="admin-card">
          <div className="cms-draft-heading">
            <h3>Persona library</h3>
            {!readOnly && (
              <Button
                disabled={busy}
                onClick={() => navigate(() => edit(null))}
              >
                New persona
              </Button>
            )}
          </div>
          <TextField
            label="Search personas"
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
          />
          <p className="admin-muted">{filtered.length} personas</p>
          <ul className="cms-library">
            {filtered.map((p) => (
              <li key={p.persona_id} className="cms-scenario-item">
                <button
                  type="button"
                  disabled={busy}
                  aria-current={
                    draft?.persona?.persona_id === p.persona_id
                      ? 'true'
                      : undefined
                  }
                  onClick={() => navigate(() => edit(p))}
                >
                  <strong>{p.name || 'Unnamed persona'}</strong>{' '}
                  <span>
                    Starting balance {amount(p.general_starting_balance)}
                  </span>
                </button>
                {!readOnly && (
                  <DeleteControl
                    className="cms-scenario-delete"
                    disabled={busy}
                    label={`Delete persona ${p.name}`}
                    onClick={() =>
                      navigate(() => {
                        setDeleteError('')
                        setRemovingPersona({
                          persona: p,
                          request: crypto.randomUUID(),
                          revision: content.workspace.revision,
                        })
                      })
                    }
                  />
                )}
              </li>
            ))}
          </ul>
          {!filtered.length && <p>No personas match this search.</p>}
        </section>
        <section
          className="admin-card cms-persona-editor"
          aria-label="Persona editor"
        >
          {!draft ? (
            <>
              <h3>Select a persona</h3>
              <p>Choose a persona from this draft, or create a new persona.</p>
            </>
          ) : (
            <Form
              aria-label="Persona editor"
              requiredIndicator="asterisk"
              onSubmit={(event) => {
                event.preventDefault()
                if (readOnly) return
                let patch: PersonaFields
                try {
                  patch = fields()
                  setValidation('')
                } catch (failure) {
                  setValidation(
                    failure instanceof Error
                      ? failure.message
                      : 'Check the persona fields.',
                  )
                  return
                }
                void perform(async () => {
                  if (recovering) {
                    const loaded = await readCmsDraft(
                      content.workspace.version_id,
                    )
                    if (loaded.workspace.revision !== draft.revision) {
                      const id = recovering.savedId ?? draft.persona?.persona_id
                      await onSaved(
                        loaded,
                        recovering.savedId
                          ? 'Saved and reloaded from the database.'
                          : 'Draft reloaded. Check whether your changes were saved before making them again.',
                      )
                      const item = loaded.personas?.find(
                        (item) => item.persona_id === id,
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
                  if (image) {
                    if (uploadedImage.current?.file !== image.file) {
                      uploadedImage.current = {
                        file: image.file,
                        path: await uploadPersonaImage(image.file),
                      }
                    }
                    patch.image_path = uploadedImage.current.path
                  }
                  const payload = JSON.stringify([
                    content.workspace.version_id,
                    draft.revision,
                    draft.persona?.persona_id,
                    patch,
                    draft.expenses,
                  ])
                  const id =
                    request?.payload === payload
                      ? request.id
                      : crypto.randomUUID()
                  setRequest({ payload, id })
                  let saved: { persona_id: string; revision: number }
                  try {
                    saved = await saveCmsPersona(
                      content.workspace.version_id,
                      draft.revision,
                      id,
                      draft.persona?.persona_id ?? null,
                      patch,
                      draft.expenses,
                    )
                  } catch (failure) {
                    if (failure instanceof CmsPersonaSaveUncertain)
                      setRecovering({})
                    throw failure
                  }
                  setRecovering({ savedId: saved.persona_id })
                  let loaded: CmsContent
                  try {
                    loaded = await readCmsDraft(content.workspace.version_id)
                    if (
                      !loaded.personas.some(
                        (p) => p.persona_id === saved.persona_id,
                      )
                    )
                      throw new Error('Persona missing from readback')
                    await onSaved(loaded)
                  } catch {
                    throw new Error(
                      'The persona save may have completed, but it could not be reloaded. Your edits are still here. Use Check save to reload the draft.',
                    )
                  }
                  edit(
                    loaded.personas.find(
                      (p) => p.persona_id === saved.persona_id,
                    )!,
                    loaded,
                    false,
                  )
                })
              }}
            >
              {!readOnly && (
                <div className="cms-save-controls">
                  <Button
                    type="submit"
                    loading={busy}
                    disabled={draft.expenses === undefined}
                  >
                    {recovering ? 'Check save' : 'Save Changes'}
                  </Button>
                  <div className="cms-save-status">
                    {' '}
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
                    <RequiredFieldLegend
                      show={
                        !draft.persona ||
                        image !== undefined ||
                        JSON.stringify(draft.input) !==
                          JSON.stringify(draft.initial) ||
                        (draft.expenses?.length ?? 0) > 0
                      }
                    />
                  </div>
                </div>
              )}
              <h3>
                {draft.persona
                  ? readOnly
                    ? 'Persona'
                    : 'Edit persona'
                  : 'New persona'}
              </h3>
              {validation && (
                <p role="alert" className="ui-field__error">
                  {validation}
                </p>
              )}
              {recovering && (
                <p className="admin-muted">
                  Check save to reload the draft and resolve the result before
                  editing further.
                </p>
              )}
              <FieldInspection value={readOnly}>
                <fieldset
                  disabled={busy || recovering !== null}
                  className="cms-editor-fields"
                >
                  <header className="admin-card__header admin-card__header--persona">
                    <div className="cms-persona-appearance">
                      <label
                        className="cms-persona-avatar"
                        style={{
                          backgroundColor:
                            draft.input.tone || avatarTone(draft.input.name),
                        }}
                      >
                        <PersonaAvatar
                          name={draft.input.name}
                          imagePath={draft.persona?.image_path}
                          previewUrl={image?.url}
                          variant="profile"
                        />
                        <span
                          className="cms-persona-upload-overlay"
                          aria-hidden="true"
                        >
                          <svg
                            width="22"
                            height="22"
                            viewBox="0 0 24 24"
                            fill="none"
                            stroke="currentColor"
                            strokeWidth="2"
                            strokeLinecap="round"
                            strokeLinejoin="round"
                          >
                            <path d="M12 16V3m-5 5 5-5 5 5M4 16v4a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-4" />
                          </svg>
                          Change image
                        </span>
                        <input
                          type="file"
                          disabled={readOnly}
                          aria-label="Change image"
                          accept={personaImageTypes}
                          onChange={(event) => {
                            const file = event.currentTarget.files?.[0]
                            event.currentTarget.value = ''
                            if (!file) return
                            try {
                              validatePersonaImage(file)
                              setImage({ file, url: URL.createObjectURL(file) })
                              setImageError('')
                            } catch (failure) {
                              if (failure instanceof Error)
                                setImageError(failure.message)
                            }
                          }}
                        />
                      </label>
                      <label className="cms-persona-tone">
                        Background color
                        <input
                          type="color"
                          disabled={readOnly}
                          value={
                            draft.input.tone || avatarTone(draft.input.name)
                          }
                          onChange={(event) =>
                            setDraft({
                              ...draft,
                              input: {
                                ...draft.input,
                                tone: event.target.value,
                              },
                            })
                          }
                        />
                      </label>
                      {imageError && <p role="alert">{imageError}</p>}
                    </div>
                    <div>
                      <strong>{draft.input.name || 'New persona'}</strong>
                      <div className="admin-badges">
                        <Badge tone="blue">
                          {
                            content.scenarios.filter(
                              (s) =>
                                s.persona_intent === draft.persona?.persona_id,
                            ).length
                          }{' '}
                          linked scenarios
                        </Badge>
                      </div>
                    </div>
                  </header>
                  <TextField
                    label="Persona name"
                    value={draft.input.name}
                    required={
                      !draft.persona || draft.input.name !== draft.initial.name
                    }
                    onChange={(e) =>
                      setDraft({
                        ...draft,
                        input: { ...draft.input, name: e.target.value },
                      })
                    }
                  />
                  <div className="admin-figures cms-persona-finances">
                    <TextField
                      label="Starting balance (USD)"
                      inputMode="decimal"
                      value={draft.input.balance}
                      required={
                        !draft.persona ||
                        draft.input.balance !== draft.initial.balance
                      }
                      labelAction={
                        <FieldInfo
                          label="Starting balance (USD)"
                          text={`Starting balance applies to future playthroughs. Existing runs stay unchanged.${draft.persona?.general_starting_balance === null ? ' Not configured. Leave unchanged to preserve the stored value.' : ''}`}
                        />
                      }
                      onChange={(e) =>
                        setDraft({
                          ...draft,
                          input: { ...draft.input, balance: e.target.value },
                        })
                      }
                    />
                    <TextField
                      label="CAC financial assistance amount (USD)"
                      inputMode="decimal"
                      value={draft.input.assistance}
                      onChange={(e) =>
                        setDraft({
                          ...draft,
                          input: { ...draft.input, assistance: e.target.value },
                        })
                      }
                    />
                    <div>
                      <span className="admin-figures__value">
                        {amount(
                          draft.persona ? draft.persona.weekly_income : 0,
                        )}
                      </span>
                      <span className="admin-figures__label">
                        Weekly income · Read-only
                      </span>
                    </div>
                  </div>
                  <TextAreaField
                    label="Persona description"
                    rows={6}
                    value={draft.input.description}
                    required={
                      !draft.persona ||
                      draft.input.description !== draft.initial.description
                    }
                    labelAction={
                      draft.persona?.description === null ? (
                        <FieldInfo
                          label="Persona description"
                          text="No description stored. Leave unchanged to preserve it. New descriptions must contain nonblank text."
                        />
                      ) : undefined
                    }
                    onChange={(e) =>
                      setDraft({
                        ...draft,
                        input: { ...draft.input, description: e.target.value },
                      })
                    }
                  />
                  <DetailList
                    items={[
                      {
                        label: 'Starting job · Read-only',
                        value: draft.persona?.starting_job_id
                          ? 'Configured job (read-only)'
                          : 'None',
                      },
                    ]}
                  />
                  {draft.persona &&
                    ((draft.persona.weekly_income !== null &&
                      Number(draft.persona.weekly_income) !== 0) ||
                      draft.persona.starting_job_id) && (
                      <p className="admin-notice">
                        This stored persona has a starting job or nonzero
                        income. Those values are retained; the current
                        individual household selector expects an unemployed
                        start.
                      </p>
                    )}
                  <div className="cms-inline">
                    {(['english', 'computer'] as const).map((key) => (
                      <SelectField
                        key={key}
                        label={
                          key === 'english'
                            ? 'English skills'
                            : 'Computer skills'
                        }
                        value={draft.input[key]}
                        required={
                          !draft.persona ||
                          draft.input[key] !== draft.initial[key]
                        }
                        onChange={(e) =>
                          setDraft({
                            ...draft,
                            input: { ...draft.input, [key]: e.target.value },
                          })
                        }
                      >
                        <option
                          value=""
                          disabled={!draft.persona || draft.initial[key] !== ''}
                        >
                          {draft.persona
                            ? 'Not configured'
                            : 'Choose Yes or No'}
                        </option>
                        <option value="yes">Yes</option>
                        <option value="no">No</option>
                      </SelectField>
                    ))}
                  </div>
                  <section
                    aria-label="Scheduled expenses"
                    className="cms-expenses"
                  >
                    <div className="cms-info-heading">
                      <h4>Scheduled expenses</h4>{' '}
                      <FieldInfo
                        label="Scheduled expenses"
                        text="Expenses are ordered by first due day, then name and stable identity. Changes save together with persona details. Amounts apply per occurrence. Enter an explicit fixed late fee, including zero when appropriate. One-time recurrence is stored as NULL; repeating expenses need a positive interval. Individual gameplay creates occurrences through Day 30; group bills use their own edition-specific calendar and amounts."
                      />
                    </div>
                    {draft.persona && dirty && (
                      <p>
                        Saving household details can mark related choice and
                        expense calculations as Needs review. A manual change to
                        a connected amount holds that field.
                      </p>
                    )}
                    {draft.expenses === undefined ? (
                      <p role="alert">
                        Expense data is unavailable. Reload the draft before
                        saving.
                      </p>
                    ) : (
                      <PersonaExpenseCards
                        numerical={
                          numerical && {
                            ...numerical,
                            disabled: numerical.disabled || dirty || busy,
                            onSaved: async (loaded, message) => {
                              const item = loaded.personas?.find(
                                (item) =>
                                  item.persona_id === draft.persona?.persona_id,
                              )
                              if (item) edit(item, loaded, false)
                              await onSaved(loaded, message)
                            },
                          }
                        }
                        onOpenBillRecap={onOpenBillRecap}
                        onCreateBillRecap={onCreateBillRecap}
                        personaDirty={dirty}
                        billDays={content.bill_days}
                        focusExpense={
                          draft.persona?.persona_id === focusExpense?.persona_id
                            ? (focusExpense?.expense_id ?? undefined)
                            : undefined
                        }
                        popupEvents={content.popup_events}
                        onOpenPopup={onOpenPopup}
                        expenses={draft.expenses}
                        linked={linked}
                        onChange={(expenses) =>
                          setDraft({ ...draft, expenses })
                        }
                        onRemove={(expense) => {
                          setExpenseError('')
                          setRemovingExpense(expense)
                        }}
                      />
                    )}
                    {draft.expenses &&
                      (
                        JSON.parse(
                          draft.initialExpenses || '[]',
                        ) as CmsExpenseInput[]
                      )
                        .filter(
                          (e) =>
                            e.expense_id &&
                            !draft.expenses!.some(
                              (current) => current.expense_id === e.expense_id,
                            ),
                        )
                        .map((e) => (
                          <div className="cms-draft-heading" key={e.expense_id}>
                            <span>Pending removal: {e.name}</span>
                            <Button
                              variant="secondary"
                              onClick={() =>
                                setDraft({
                                  ...draft,
                                  expenses: [...draft.expenses!, e],
                                })
                              }
                            >
                              Restore expense {e.name}
                            </Button>
                          </div>
                        ))}
                    <div className="cms-choice-actions">
                      {' '}
                      <Button
                        variant="secondary"
                        disabled={readOnly || draft.expenses === undefined}
                        onClick={() => {
                          if (!draft.expenses) return
                          setDraft({
                            ...draft,
                            expenses: [
                              ...draft.expenses,
                              {
                                expense_id: null,
                                client_key: crypto.randomUUID(),
                                persona_id: draft.persona?.persona_id ?? null,
                                version_id: content.workspace.version_id,
                                name: '',
                                amount: '',
                                first_due_day: content.bill_days?.length
                                  ? 31
                                  : '',
                                repeat_interval_days: null,
                                late_fee_amount: '',
                              },
                            ],
                          })
                        }}
                      >
                        Add expense
                      </Button>
                    </div>
                  </section>
                </fieldset>
              </FieldInspection>
            </Form>
          )}
        </section>
      </div>
      <Dialog
        open={removingExpense !== null}
        title="Remove expense?"
        description={`Remove “${removingExpense?.name || 'New expense'}” from this persona? The expense and any linked popups are removed when you save changes.`}
        onDismiss={() => setRemovingExpense(null)}
        dismissLabel="Cancel"
      >
        {expenseError && <p role="alert">{expenseError}</p>}
        <Button
          variant="danger"
          onClick={() => {
            if (!draft || !removingExpense) return
            if (
              removingExpense.expense_id &&
              linked.has(removingExpense.expense_id)
            ) {
              setExpenseError(
                'This expense is linked to a bill recap and cannot be removed. No content was removed.',
              )
              return
            }
            setDraft({
              ...draft,
              expenses: draft.expenses?.filter(
                (e) => expenseKey(e) !== expenseKey(removingExpense),
              ),
            })
            setRemovingExpense(null)
          }}
        >
          Remove expense
        </Button>
      </Dialog>
      <Dialog
        open={removingPersona !== null}
        title="Delete persona?"
        description={`Delete “${removingPersona?.persona.name ?? ''}” and its unreferenced expenses from this draft? Linked scenarios, bill recaps and historical records block deletion. Published sources are unchanged.`}
        onDismiss={() => setRemovingPersona(null)}
        dismissLabel="Cancel"
        dismissDisabled={busy}
      >
        {deleteError && <p role="alert">{deleteError}</p>}
        <Button
          variant="danger"
          loading={busy}
          onClick={() =>
            void perform(async () => {
              if (!removingPersona) return
              try {
                await deleteCmsPersona(
                  content.workspace.version_id,
                  removingPersona.revision,
                  removingPersona.request,
                  removingPersona.persona.persona_id,
                )
                const loaded = await readCmsDraft(content.workspace.version_id)
                await onSaved(loaded, 'Persona deleted.')
                setDraft(null)
                setRecovering(null)
                setRemovingPersona(null)
              } catch (failure) {
                setDeleteError(
                  failure instanceof Error
                    ? `${failure.message} If the result is unclear, reload the draft to check whether the persona is still there.`
                    : 'Unable to confirm deletion. Reload the draft to check whether the persona is still there.',
                )
              }
            })
          }
        >
          Delete persona
        </Button>
      </Dialog>
    </>
  )
}
