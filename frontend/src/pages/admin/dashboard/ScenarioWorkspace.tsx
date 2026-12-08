import { ScenarioImageField } from './ScenarioImageField'
import { uploadScenarioImage } from '../../../services/scenarioImages'
import { PublishedDeletionReview } from './PublishedDeletionReview'
import { FieldInspection } from '../../../components/ui/fieldInspection'
import { NumericalUpdates, type NumericalControls } from './NumericalUpdates'
import { useEffect, useId, useRef, useState } from 'react'
import { ScenarioFactsEditor } from './ScenarioFactsEditor'
import { ChoiceEditor } from './ChoiceEditor'
import { PersonaEditor } from './PersonaEditor'
import { billScheduleLabel } from './personaExpenses'
import { CacFactsEditor } from './CacFactsEditor'
import { PopupEventEditor } from './PopupEventEditor'
import { JobEditor } from './JobEditor'
import { EditionBillCalendar } from './EditionBillCalendar'
import { PublicationReview } from './PublicationReview'
import { AdminTabs } from '../../../components/admin/AdminTabs'
import { Button } from '../../../components/ui/Button'
import { DeleteControl } from '../../../components/ui/DeleteControl'
import { Dialog } from '../../../components/ui/Dialog'
import {
  Form,
  RequiredFieldLegend,
  SelectField,
  TextAreaField,
  TextField,
} from '../../../components/ui/FormFields'
import {
  deleteCmsDraft,
  deleteCmsScenario,
  createCmsDraft,
  listCmsDrafts,
  listCmsPublications,
  setCmsLiveEdition,
  type CmsPublishedEdition,
  readCmsDraft,
  readNumericalOverview,
  type NumericalOverviewObject,
  saveCmsScenario,
  type CmsContent,
  type CmsDraft,
  type CmsPersonaExpense,
  type CmsScenario,
  type ScenarioInput,
} from '../../../services/cms'
import type { AdminEdition } from '../../../types/adminContent'

export function ScenarioWorkspace({
  editions,
  onDirtyChange,
  onPublication,
}: {
  onDirtyChange?: (dirty: boolean) => void
  onPublication?: () => void
  editions: readonly AdminEdition[]
}) {
  const [publicationPending, setPublicationPending] = useState(false)
  const [published, setPublished] = useState<CmsPublishedEdition[]>([])
  const [publicationHistoryError, setPublicationHistoryError] = useState('')
  const [imageFile, setImageFile] = useState<File>()
  const uploadedImage = useRef<{ file: File; path: string }>(undefined)
  const [section, setSection] = useState('scenarios')
  const [calendarDirty, setCalendarDirty] = useState(false)
  const [focusExpense, setFocusExpense] = useState<string>()
  const recapHeading = useRef<HTMLHeadingElement>(null)
  const focusRecapHeading = useRef(false)
  const [personaDirty, setPersonaDirty] = useState(false)
  const [jobDirty, setJobDirty] = useState(false)
  const [popupDirty, setPopupDirty] = useState(false)
  const [cacDirty, setCacDirty] = useState(false)
  const [personaSession, setPersonaSession] = useState(0)
  const [removingScenario, setRemovingScenario] = useState<{
    scenario: CmsScenario
    request: string
  } | null>(null)
  const [deleting, setDeleting] = useState<CmsDraft | null>(null)
  const [drafts, setDrafts] = useState<CmsDraft[]>([])
  const [content, setContent] = useState<CmsContent | null>(null)
  const [source, setSource] = useState(
    [...editions]
      .sort((a, b) => b.versionNumber - a.versionNumber)
      .find((e) => e.status === 'published')?.versionId ?? '',
  )
  const createFormId = useId()
  const [creating, setCreating] = useState(false)
  const [deletingPublished, setDeletingPublished] =
    useState<CmsPublishedEdition | null>(null)
  const [activation, setActivation] = useState<CmsPublishedEdition | null>(null)
  const [name, setName] = useState('')
  const [query, setQuery] = useState('')
  const [persona, setPersona] = useState('all')
  const [category, setCategory] = useState('')
  const [schedule, setSchedule] = useState('')
  const [day, setDay] = useState('')
  const [popupFocus, setPopupFocus] = useState<string>()
  const [selected, setSelected] = useState<CmsScenario | null>(null)
  const [editing, setEditing] = useState(false)
  useEffect(() => {
    if (focusRecapHeading.current && recapHeading.current) {
      focusRecapHeading.current = false
      recapHeading.current.focus()
    }
  }, [editing, focusExpense, selected])
  const [input, setInput] = useState<ScenarioInput>({
    title: '',
    description: '',
    category_id: null,
    persona_intent: null,
  })
  const [baseline, setBaseline] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const [notice, setNotice] = useState('')
  const [leave, setLeave] = useState<(() => void) | null>(null)
  const [targetBillExpense, setTargetBillExpense] = useState('')
  const [creation, setCreation] = useState<{
    source: string
    name: string
    request: string
  } | null>(null)
  const [saveRequest, setSaveRequest] = useState<{
    payload: string
    request: string
  } | null>(null)
  function recapExpenses(scenario: CmsScenario | null) {
    const linkedIds = new Set(
      content?.bill_links
        ?.filter((row) => row.scenario_id === scenario?.scenario_id)
        .map((row) => row.expense_id),
    )
    return (
      content?.expenses?.filter((expense) =>
        linkedIds.has(expense.expense_id),
      ) ?? []
    )
  }
  const linkedExpenses = recapExpenses(selected)
  function recapSchedule(expense: CmsPersonaExpense) {
    const schedule = content?.bill_days?.length
      ? billScheduleLabel(expense.scheduled_bill_day)
      : 'Due Day ' +
        expense.first_due_day +
        (expense.repeat_interval_days
          ? ', every ' + expense.repeat_interval_days + ' days'
          : '')
    return ['Bill recap', expense.name, schedule].join(' · ')
  }
  const dirty =
    (editing &&
      (imageFile !== undefined || JSON.stringify(input) !== baseline)) ||
    calendarDirty ||
    personaDirty ||
    jobDirty ||
    popupDirty ||
    cacDirty ||
    publicationPending
  useEffect(() => {
    onDirtyChange?.(dirty)
  }, [dirty, onDirtyChange])
  useEffect(() => {
    let active = true
    void listCmsDrafts()
      .then((rows) => {
        if (active) setDrafts(rows)
      })
      .catch(() => {
        if (active)
          setError('Unable to load CMS drafts. Retry using Refresh drafts.')
      })
    void Promise.resolve(listCmsPublications())
      .then((rows) => {
        if (active)
          setPublished((current) => (current.length ? current : (rows ?? [])))
      })
      .catch(() => {
        if (active)
          setPublicationHistoryError(
            'Unable to load published CMS editions. Reload the workspace to retry.',
          )
      })
    return () => {
      active = false
    }
  }, [])
  useEffect(() => {
    if (!dirty) return
    const prevent = (event: BeforeUnloadEvent) => {
      event.preventDefault()
      event.returnValue = ''
    }
    const link = (event: MouseEvent) => {
      if (
        event.target instanceof Element &&
        event.target.closest('a[href]') &&
        !window.confirm('Discard unsaved content changes?')
      ) {
        event.preventDefault()
        event.stopImmediatePropagation()
      }
    }
    document.addEventListener('click', link, true)
    window.addEventListener('beforeunload', prevent)
    return () => {
      window.removeEventListener('beforeunload', prevent)
      document.removeEventListener('click', link, true)
    }
  }, [dirty])
  function navigate(action: () => void) {
    if (dirty) setLeave(() => action)
    else action()
  }
  function openPopup(id: string) {
    navigate(() => {
      setPopupFocus(id)
      setSection('popups')
      setEditing(false)
      setSelected(null)
      setPersonaDirty(false)
    })
  }
  async function perform(action: () => Promise<void>) {
    if (busy) return
    setBusy(true)
    setError('')
    setNotice('')
    try {
      await action()
    } catch (failure) {
      setError(
        failure instanceof Error ? failure.message : 'Unable to save draft.',
      )
    } finally {
      setBusy(false)
    }
  }
  async function open(id: string) {
    const loaded = await readCmsDraft(id)
    setContent(loaded)
    setPersonaSession((value) => value + 1)
    setFocusExpense(undefined)
    setCalendarDirty(false)
    setPersonaDirty(false)
    setJobDirty(false)
    setPopupDirty(false)
    setCacDirty(false)
    setPublicationPending(false)
    setEditing(false)
    setSelected(null)
    setPersona('all')
    setQuery('')
  }
  function edit(scenario: CmsScenario | null, loaded = content) {
    const next = {
      facts:
        loaded?.facts
          ?.filter((f) => f.scenario_id === scenario?.scenario_id)
          .map((f) => ({ ...f, original_role: f.fact_role })) ?? [],
      schedule_type: scenario?.schedule_type ?? 'non_scheduled',
      default_day: scenario?.default_day ?? null,
      choices:
        loaded?.choices?.filter(
          (c) => c.scenario_id === scenario?.scenario_id,
        ) ?? [],
      title: scenario?.title ?? '',
      description: scenario?.description ?? '',
      category_id: scenario?.category_id ?? null,
      persona_intent: scenario?.persona_intent ?? null,
    }
    setSelected(scenario)
    setImageFile(undefined)
    uploadedImage.current = undefined
    setInput(next)
    setBaseline(JSON.stringify(next))
    setEditing(true)
    setSaveRequest(null)
    setNotice('')
    setError('')
  }
  const sourceEditions = [
    ...new Map([
      ...editions.map((e) => [e.versionId, e] as const),
      ...published.map(
        (e) =>
          [
            e.version_id,
            {
              versionId: e.version_id,
              versionNumber: e.version_number,
              status: 'published',
              createdAt: null,
              publishedAt: e.published_at,
              changeSummary: e.name,
            },
          ] as const,
      ),
    ]).values(),
  ].sort((a, b) => b.versionNumber - a.versionNumber)
  const newestNumber = published.reduce(
    (latest, edition) => Math.max(latest, edition.version_number),
    0,
  )
  async function saveNumerical(loaded: CmsContent, message: string) {
    setContent(loaded)
    setNotice(message)
    setDrafts(await listCmsDrafts())
  }
  const isPublished = content?.edition?.status === 'published'
  const numericalVersion = content?.workspace.version_id
  const numericalRevision = content?.workspace.revision
  const [connectionSummary, setConnectionSummary] = useState<{
    version: string
    revision: number | undefined
    objects: NumericalOverviewObject[]
  }>()
  useEffect(() => {
    if (!numericalVersion) return
    let current = true
    void readNumericalOverview(numericalVersion)
      .then((objects) => {
        if (current)
          setConnectionSummary({
            version: numericalVersion,
            revision: numericalRevision,
            objects,
          })
      })
      .catch(() => undefined)
    return () => {
      current = false
    }
  }, [numericalVersion, numericalRevision])
  const numerical: NumericalControls | undefined = content
    ? {
        workspace: content.workspace,
        disabled: busy || dirty,
        readOnly: isPublished,
        summary:
          connectionSummary?.version === numericalVersion &&
          connectionSummary?.revision === numericalRevision
            ? connectionSummary?.objects
            : undefined,
        perform,
        onSaved: saveNumerical,
      }
    : undefined
  const filtered =
    content?.scenarios.filter(
      (s) =>
        s.title.toLowerCase().includes(query.trim().toLowerCase()) &&
        (!category ||
          (category === 'uncategorized'
            ? !s.category_id
            : s.category_id === category)) &&
        (!schedule || s.schedule_type === schedule) &&
        (!day ||
          (s.schedule_type === 'scheduled' && s.default_day === Number(day))) &&
        (persona === 'all' ||
          (persona === 'general'
            ? !s.persona_intent
            : s.persona_intent === persona)),
    ) ?? []
  const readOnlyBill = section === 'scenarios' && linkedExpenses.length > 0
  const billExpense =
    linkedExpenses.find(
      (expense) => expense.expense_id === targetBillExpense,
    ) ?? linkedExpenses[0]
  const scenarioEditor =
    content && editing ? (
      <>
        {readOnlyBill && billExpense && (
          <div>
            {linkedExpenses.length > 1 && (
              <SelectField
                label="Persona expense"
                value={billExpense.expense_id}
                onChange={(event) => setTargetBillExpense(event.target.value)}
              >
                {linkedExpenses.map((expense) => (
                  <option key={expense.expense_id} value={expense.expense_id}>
                    {
                      content.personas.find(
                        (persona) => persona.persona_id === expense.persona_id,
                      )?.name
                    }{' '}
                    ? {expense.name}
                  </option>
                ))}
              </SelectField>
            )}
            <Button
              variant="secondary"
              onClick={() =>
                navigate(() => {
                  setFocusExpense(billExpense.expense_id)
                  setSection('personas')
                })
              }
            >
              {isPublished
                ? 'View bill in persona expenses'
                : 'Edit bill in persona expenses'}
            </Button>
          </div>
        )}
        <Form
          aria-label="Scenario editor"
          requiredIndicator="asterisk"
          onSubmit={(event) => {
            event.preventDefault()
            if (
              isPublished ||
              readOnlyBill ||
              (linkedExpenses.length > 0 && personaDirty)
            )
              return
            void perform(async () => {
              let savedInput = input
              if (imageFile) {
                if (uploadedImage.current?.file !== imageFile) {
                  uploadedImage.current = {
                    file: imageFile,
                    path: await uploadScenarioImage(imageFile),
                  }
                }
                savedInput = {
                  ...input,
                  image_path: uploadedImage.current.path,
                }
              }
              const payload = JSON.stringify([
                content.workspace.version_id,
                content.workspace.revision,
                selected?.scenario_id,
                savedInput,
              ])
              const request =
                saveRequest?.payload === payload
                  ? saveRequest.request
                  : crypto.randomUUID()
              setSaveRequest({ payload, request })
              const result = await saveCmsScenario(
                content.workspace.version_id,
                content.workspace.revision,
                request,
                selected?.scenario_id ?? null,
                savedInput,
              )
              const loaded = await readCmsDraft(
                content.workspace.version_id,
              ).catch(() => {
                throw new Error(
                  'The scenario save may have completed. Reload the draft to check before saving again.',
                )
              })
              setContent(loaded)
              const saved = loaded.scenarios.find(
                (s) => s.scenario_id === result.scenario_id,
              )
              if (!saved)
                throw new Error(
                  'Saved scenario could not be reloaded. Reload the draft to recover.',
                )
              edit(saved, loaded)
              if (section === 'personas')
                setPersonaSession((value) => value + 1)
              setDrafts(await listCmsDrafts())
              setNotice('Saved and reloaded from the database.')
            })
          }}
        >
          {!isPublished && !readOnlyBill && (
            <div className="cms-save-controls">
              <Button
                type="submit"
                loading={busy}
                disabled={linkedExpenses.length > 0 && personaDirty}
              >
                {linkedExpenses.length ? 'Save bill recap' : 'Save Changes'}
              </Button>
              <div className="cms-save-status">
                {linkedExpenses.length > 0 && personaDirty && (
                  <p>
                    Save your persona expense changes before saving the bill
                    recap.
                  </p>
                )}{' '}
                <span
                  aria-live="polite"
                  className={dirty ? 'cms-unsaved' : 'admin-muted'}
                >
                  {dirty ? 'Unsaved changes' : 'No unsaved changes'}
                </span>
                <RequiredFieldLegend />
              </div>
            </div>
          )}
          <h3 ref={recapHeading} tabIndex={-1}>
            {selected
              ? linkedExpenses.length
                ? 'Bill recap'
                : isPublished
                  ? 'Scenario'
                  : 'Edit scenario'
              : 'New ordinary scenario'}
          </h3>
          <FieldInspection value={isPublished || readOnlyBill}>
            <fieldset
              disabled={busy || publicationPending}
              className="cms-editor-fields"
            >
              <TextField
                label="Scenario title"
                value={input.title}
                required
                maxLength={200}
                onChange={(e) => setInput({ ...input, title: e.target.value })}
              />
              <div className="cms-inline">
                {linkedExpenses.length ? (
                  <div>
                    {linkedExpenses.map((expense) => (
                      <p key={expense.expense_id}>
                        {recapSchedule(expense)} ? ${expense.amount} ? Late fee
                        ${expense.late_fee_amount}
                      </p>
                    ))}
                  </div>
                ) : (
                  <>
                    <SelectField
                      label="Schedule type"
                      value={input.schedule_type ?? 'non_scheduled'}
                      onChange={(e) =>
                        setInput({
                          ...input,
                          schedule_type: e.target.value,
                          default_day:
                            e.target.value === 'scheduled'
                              ? (input.default_day ?? null)
                              : null,
                        })
                      }
                    >
                      <option value="non_scheduled">Unscheduled</option>
                      <option value="scheduled">Scheduled</option>
                    </SelectField>
                    <SelectField
                      label="Default day"
                      disabled={input.schedule_type !== 'scheduled'}
                      required={input.schedule_type === 'scheduled'}
                      value={input.default_day ?? ''}
                      onChange={(e) =>
                        setInput({
                          ...input,
                          default_day: e.target.value
                            ? Number(e.target.value)
                            : null,
                        })
                      }
                    >
                      <option value="">Select a day</option>
                      {Array.from({ length: 30 }, (_, index) => index + 1).map(
                        (day) => (
                          <option
                            key={day}
                            value={day}
                            disabled={content.bill_days?.includes(day)}
                          >
                            Day {day}
                            {content.bill_days?.includes(day)
                              ? ' (bill day)'
                              : ''}
                          </option>
                        ),
                      )}
                    </SelectField>
                  </>
                )}
                <SelectField
                  label="Category"
                  value={input.category_id ?? ''}
                  required
                  onChange={(e) =>
                    setInput({
                      ...input,
                      category_id: e.target.value || null,
                    })
                  }
                >
                  <option value="">Choose a category</option>
                  {content.categories.map((c) => (
                    <option key={c.category_id} value={c.category_id}>
                      {c.name}
                    </option>
                  ))}
                </SelectField>
              </div>
              <SelectField
                label="Persona applicability"
                value={input.persona_intent ?? ''}
                onChange={(e) =>
                  setInput({
                    ...input,
                    persona_intent: e.target.value || null,
                  })
                }
              >
                <option value="">General (all personas)</option>
                {content.personas.map((p) => (
                  <option key={p.persona_id} value={p.persona_id}>
                    {p.name}
                  </option>
                ))}
              </SelectField>
              {selected && input.persona_intent !== selected.persona_intent && (
                <p>
                  Saving this household assignment can mark connected choice
                  calculations as Needs review.
                </p>
              )}
              <TextAreaField
                label="Scenario description"
                value={input.description ?? ''}
                required
                maxLength={20000}
                rows={10}
                onChange={(e) =>
                  setInput({
                    ...input,
                    description: e.target.value,
                  })
                }
              />
              <ScenarioImageField
                key={selected?.scenario_id ?? 'new-scenario'}
                path={
                  input.image_path === undefined
                    ? selected?.image_path
                    : input.image_path
                }
                file={imageFile}
                readOnly={isPublished || readOnlyBill}
                onChange={setImageFile}
                onRemove={() => {
                  setImageFile(undefined)
                  uploadedImage.current = undefined
                  setInput({
                    ...input,
                    image_path: selected?.image_path ? null : undefined,
                  })
                }}
              />
              <ScenarioFactsEditor
                version={content.workspace.version_id}
                observation={
                  selected
                    ? {
                        version: content.workspace.version_id,
                        scenario: selected.scenario_id,
                        revision: content.workspace.revision,
                      }
                    : undefined
                }
                facts={input.facts ?? []}
                onChange={(facts) => setInput({ ...input, facts })}
              />
              <ChoiceEditor
                numerical={numerical}
                popupEvents={content.popup_events}
                onOpenPopup={openPopup}
                choices={input.choices ?? []}
                scenarios={content.scenarios}
                onChange={(choices) => setInput({ ...input, choices })}
              />
            </fieldset>
          </FieldInspection>
        </Form>
      </>
    ) : null

  return (
    <section
      className="cms-workspace"
      aria-labelledby="cms-heading"
      aria-busy={busy || publicationPending}
    >
      <header>
        <p className="admin-muted">Content workspace</p>
        <h2 id="cms-heading">CMS workspace</h2>
        <p>Create a draft from a published edition, or reopen a saved draft.</p>
      </header>
      {notice && <p role="status">{notice}</p>}
      <div className="cms-draft-heading">
        <h3>Saved drafts</h3>
        <Button
          disabled={busy || publicationPending}
          aria-label="Create new draft"
          onClick={() =>
            navigate(() => {
              setSource(
                published.find((edition) => edition.is_live)?.version_id ??
                  sourceEditions[0]?.versionId ??
                  '',
              )
              setCreating(true)
            })
          }
        >
          ＋ New draft
        </Button>
      </div>
      <ul className="cms-draft-list">
        {drafts.map((d) => (
          <li key={d.version_id}>
            <Button
              variant="secondary"
              disabled={busy || publicationPending}
              onClick={() =>
                navigate(() => void perform(() => open(d.version_id)))
              }
            >
              {d.name}
            </Button>
            <span className="admin-muted">Revision {d.revision}</span>
            <DeleteControl
              className="cms-draft-delete"
              disabled={busy || publicationPending}
              label={`Delete ${d.name}`}
              onClick={() => navigate(() => setDeleting(d))}
            />
          </li>
        ))}
      </ul>
      {publicationHistoryError && <p role="alert">{publicationHistoryError}</p>}
      {published.length > 0 && (
        <details className="admin-card">
          <summary>Published editions ({published.length})</summary>
          <ul className="cms-draft-list">
            {published.map((p) => (
              <li
                key={p.version_id}
                className={p.is_live ? 'cms-edition-live' : undefined}
              >
                <div className="cms-live-heading">
                  <button
                    type="button"
                    className="cms-live-toggle"
                    title="Set published version"
                    aria-label={`Set published version: Edition ${p.version_number}`}
                    aria-pressed={!!p.is_live}
                    disabled={busy || publicationPending}
                    onClick={() => {
                      if (!p.is_live) navigate(() => setActivation(p))
                    }}
                  >
                    <svg
                      aria-hidden="true"
                      width="23"
                      height="19"
                      viewBox="0 0 24 20"
                      fill="currentColor"
                    >
                      <path d="M12 1 1 11h6v8h10v-8h6z" />
                    </svg>
                  </button>
                  {p.is_live && <strong>Live</strong>}
                </div>
                <DeleteControl
                  className="cms-draft-delete"
                  disabled={busy || publicationPending}
                  label={`Delete published edition ${p.version_number}`}
                  onClick={() => navigate(() => setDeletingPublished(p))}
                />
                {p.version_number === newestNumber && (
                  <span>Newest published</span>
                )}
                <Button
                  variant="secondary"
                  disabled={busy || publicationPending}
                  onClick={() =>
                    navigate(() => void perform(() => open(p.version_id)))
                  }
                >
                  Edition {p.version_number} · {p.name}
                </Button>
                <span className="admin-muted">
                  Published {new Date(p.published_at).toLocaleString()}
                </span>
                <span className="admin-muted">
                  {p.playthrough_count ?? 0} Playthroughs
                  {!!p.inherited_playthrough_count &&
                    ` (+${p.inherited_playthrough_count} Inherited)`}
                </span>
              </li>
            ))}
          </ul>
        </details>
      )}
      {deletingPublished && (
        <PublishedDeletionReview
          key={deletingPublished.version_id}
          source={deletingPublished}
          editions={published}
          onDismiss={() => setDeletingPublished(null)}
          onDeleted={(id, migrated, discarded) => {
            setDeletingPublished(null)
            if (content?.workspace.version_id === id) setContent(null)
            setPublished((editions) =>
              editions.filter((edition) => edition.version_id !== id),
            )
            void listCmsPublications()
              .then(setPublished)
              .catch(() =>
                setPublicationHistoryError(
                  'Edition deleted. Reload the workspace to refresh the published counts.',
                ),
              )
            setNotice(
              `Edition deleted. ${migrated} playthroughs moved and ${discarded} discarded.`,
            )
          }}
        />
      )}
      <Dialog
        open={activation !== null}
        title="Set published version"
        description={`Use edition ${activation?.version_number ?? ''} for new individual runs and group sessions?`}
        dismissDisabled={busy}
        onDismiss={() => setActivation(null)}
      >
        <Button
          loading={busy}
          onClick={() => {
            if (!activation) return
            void perform(async () => {
              const id = await setCmsLiveEdition(activation.version_id)
              setPublished((rows) =>
                rows.map((row) => ({ ...row, is_live: row.version_id === id })),
              )
              setActivation(null)
              setNotice(
                `Edition ${activation.version_number} is live for new games.`,
              )
            })
          }}
        >
          Set published version
        </Button>
      </Dialog>
      <Dialog
        className="cms-create-draft"
        focusTitle
        open={creating}
        title="Create draft"
        description="Start with a published edition or create an empty draft with the shared CAC facts."
        onDismiss={() => setCreating(false)}
        dismissLabel="Cancel"
        dismissDisabled={busy}
        content={
          <fieldset
            disabled={busy || publicationPending}
            className="cms-editor-fields"
          >
            <Form
              id={createFormId}
              aria-label="Create CMS draft"
              requiredIndicator="asterisk"
              onSubmit={(event) => {
                event.preventDefault()
                navigate(
                  () =>
                    void perform(async () => {
                      const request =
                        creation?.source === source && creation.name === name
                          ? creation.request
                          : crypto.randomUUID()
                      setCreation({ source, name, request })
                      const id = await createCmsDraft(
                        source || null,
                        name,
                        request,
                      )
                      await open(id)
                      setDrafts(await listCmsDrafts())
                      setCreation(null)
                      setCreating(false)
                      setNotice(
                        'Draft created. Published content is unchanged.',
                      )
                    }),
                )
              }}
            >
              <RequiredFieldLegend show={creating} />
              <SelectField
                label="Published source edition"
                value={source}
                onChange={(e) => setSource(e.target.value)}
              >
                <option value="">No copy · Empty draft</option>
                {sourceEditions
                  .filter((e) => e.status === 'published')
                  .map((e) => (
                    <option key={e.versionId} value={e.versionId}>
                      Edition {e.versionNumber}
                      {published.some(
                        (row) => row.version_id === e.versionId && row.is_live,
                      ) && ' · Live'}
                    </option>
                  ))}
              </SelectField>
              <TextField
                label="Draft name"
                value={name}
                maxLength={120}
                required
                onChange={(e) => setName(e.target.value)}
              />
            </Form>
          </fieldset>
        }
      >
        <Button
          type="submit"
          form={createFormId}
          loading={busy}
          disabled={publicationPending}
        >
          Create draft
        </Button>
      </Dialog>
      {content && (
        <>
          <div className="cms-draft-heading">
            <div>
              <h3>{content.workspace.name}</h3>
              <p className="admin-muted">
                {isPublished ? 'Published' : 'Draft'} · Revision{' '}
                {content.workspace.revision}
              </p>
            </div>
            <Button
              variant="secondary"
              disabled={busy || publicationPending}
              onClick={() =>
                navigate(
                  () => void perform(() => open(content.workspace.version_id)),
                )
              }
            >
              {isPublished ? 'Reload edition' : 'Reload draft'}
            </Button>
          </div>
          {isPublished ? (
            <section className="admin-card" aria-label="Published edition">
              <h3>Published edition {content.edition?.version_number}</h3>
              <p>
                This edition is immutable. Its content and historical games
                remain preserved.
              </p>
              {content.publication && (
                <p>
                  Published{' '}
                  {new Date(content.publication.published_at).toLocaleString()}{' '}
                  ·{' '}
                  {content.publication.principal === 'maintenance'
                    ? 'Automatic refresh'
                    : `Staff ${content.publication.published_by ?? ''}`}
                </p>
              )}
              <Button
                variant="secondary"
                disabled={busy || publicationPending}
                onClick={() => {
                  setSource(content.workspace.version_id)
                  setName('')
                  setCreating(true)
                }}
              >
                Create draft from this edition
              </Button>
            </section>
          ) : (
            <>
              <PublicationReview
                key={`${content.workspace.version_id}:${personaSession}`}
                content={content}
                dirty={dirty}
                busy={busy}
                perform={perform}
                onPending={setPublicationPending}
                onOpenScenario={(id) => {
                  const scenario = content.scenarios.find(
                    (s) => s.scenario_id === id,
                  )
                  if (scenario)
                    navigate(() => {
                      setSection('scenarios')
                      edit(scenario)
                    })
                }}
                onPublished={async (loaded, setLive) => {
                  const result = loaded.publication
                  if (!result) return
                  const [draftRows, publicationRows] = await Promise.allSettled(
                    [listCmsDrafts(), listCmsPublications()],
                  )
                  setContent(loaded)
                  setDrafts((rows) =>
                    (draftRows.status === 'fulfilled'
                      ? draftRows.value
                      : rows
                    ).filter((row) => row.version_id !== result.version_id),
                  )
                  setPublished((rows) => {
                    const saved =
                      publicationRows.status === 'fulfilled'
                        ? publicationRows.value
                        : rows
                    if (
                      saved.some((row) => row.version_id === result.version_id)
                    )
                      return saved
                    return [
                      {
                        ...result,
                        source_version: loaded.workspace.source_version,
                        name: loaded.workspace.name,
                        is_live: setLive,
                      },
                      ...saved.map((row) =>
                        setLive ? { ...row, is_live: false } : row,
                      ),
                    ].sort((a, b) => b.version_number - a.version_number)
                  })
                  setPublicationPending(false)
                  setPersonaDirty(false)
                  setJobDirty(false)
                  setCacDirty(false)
                  setEditing(false)
                  setSelected(null)
                  setNotice(`Published edition ${result.version_number}.`)
                  onPublication?.()
                }}
              />
            </>
          )}
          <AdminTabs
            idPrefix="cms-content"
            label={isPublished ? 'Published content' : 'Draft content'}
            tabs={[
              {
                id: 'scenarios',
                label: 'Scenarios',
                count: content.scenarios.length,
              },
              {
                id: 'personas',
                label: 'Personas',
                count: content.personas.length,
              },
              {
                id: 'jobs',
                label: 'Jobs',
                count: content.jobs?.length ?? 0,
              },
              {
                id: 'popups',
                label: 'Popup Events',
                count: content.popup_events?.length ?? 0,
              },
              { id: 'edition', label: 'Edition settings' },
              { id: 'cac', label: 'CAC facts' },
              { id: 'automatic', label: 'Automatic updates' },
            ]}
            active={section}
            disabled={busy || publicationPending}
            onChange={(next) => {
              if (next === section) return
              navigate(() => {
                setSection(next)
                setFocusExpense(undefined)
                setCalendarDirty(false)
                setEditing(false)
                setSelected(null)
                setPersonaDirty(false)
                setJobDirty(false)
                setPopupDirty(false)
                setCacDirty(false)
                setNotice('')
                setError('')
              })
            }}
          >
            {section === 'automatic' && numerical ? (
              <NumericalUpdates controls={numerical} />
            ) : section === 'edition' ? (
              <EditionBillCalendar
                key={[
                  content.workspace.version_id,
                  content.workspace.revision,
                  personaSession,
                ].join(':')}
                content={content}
                busy={busy || publicationPending}
                perform={perform}
                onDirtyChange={setCalendarDirty}
                onSaved={async (loaded) => {
                  setContent(loaded)
                  setDrafts(await listCmsDrafts())
                  setNotice('Bill calendar saved.')
                }}
              />
            ) : section === 'cac' ? (
              <CacFactsEditor
                key={`${content.workspace.version_id}:${personaSession}`}
                content={content}
                busy={busy || publicationPending}
                navigate={navigate}
                perform={perform}
                onDirtyChange={setCacDirty}
                onSaved={async (loaded) => {
                  setDrafts(await listCmsDrafts())
                  setContent(loaded)
                  setNotice('CAC facts saved and reloaded from the database.')
                }}
              />
            ) : section === 'popups' ? (
              <PopupEventEditor
                key={`${content.workspace.version_id}:${personaSession}:${popupFocus ?? ''}`}
                content={content}
                initialEventId={popupFocus}
                numerical={numerical}
                busy={busy || publicationPending}
                navigate={navigate}
                perform={perform}
                onDirtyChange={setPopupDirty}
                onSaved={async (loaded) => {
                  setDrafts(await listCmsDrafts())
                  setContent(loaded)
                  setNotice(
                    'Popup events saved and reloaded from the database.',
                  )
                }}
              />
            ) : section === 'personas' ? (
              <>
                <PersonaEditor
                  onEditBillRecap={(expenseId) => {
                    const link = content.bill_links?.find(
                      (item) => item.expense_id === expenseId,
                    )
                    const recap = content.scenarios.find(
                      (item) => item.scenario_id === link?.scenario_id,
                    )
                    if (recap) {
                      if (
                        editing &&
                        selected === recap &&
                        focusExpense === expenseId
                      ) {
                        recapHeading.current?.focus()
                        return
                      }
                      const openRecap = () => {
                        focusRecapHeading.current = true
                        setFocusExpense(expenseId)
                        edit(recap)
                      }
                      if (
                        editing &&
                        (imageFile !== undefined ||
                          JSON.stringify(input) !== baseline)
                      )
                        setLeave(() => openRecap)
                      else openRecap()
                    }
                  }}
                  focusExpense={content.expenses?.find(
                    (expense) => expense.expense_id === focusExpense,
                  )}
                  key={`${content.workspace.version_id}:${personaSession}`}
                  content={content}
                  numerical={numerical}
                  busy={busy || publicationPending}
                  navigate={navigate}
                  perform={perform}
                  onDirtyChange={setPersonaDirty}
                  onOpenPopup={openPopup}
                  onEdit={() => {
                    setError('')
                    setNotice('')
                  }}
                  onSaved={async (loaded, message) => {
                    const drafts = await listCmsDrafts()
                    setContent(loaded)
                    setDrafts(drafts)
                    setNotice(
                      message ?? 'Saved and reloaded from the database.',
                    )
                  }}
                />
                {linkedExpenses.length > 0 && scenarioEditor}
              </>
            ) : section === 'jobs' ? (
              <JobEditor
                key={`${content.workspace.version_id}:${personaSession}`}
                content={content}
                numerical={numerical}
                busy={busy || publicationPending}
                navigate={navigate}
                perform={perform}
                onDirtyChange={setJobDirty}
                onEdit={() => {
                  setError('')
                  setNotice('')
                }}
                onSaved={async (loaded, message) => {
                  const drafts = await listCmsDrafts()
                  setContent(loaded)
                  setDrafts(drafts)
                  setNotice(message ?? 'Saved and reloaded from the database.')
                }}
              />
            ) : (
              <div className="cms-columns">
                <section aria-label="Scenario library" className="admin-card">
                  <div className="cms-draft-heading">
                    <h3>Scenario library</h3>
                    {!isPublished && (
                      <Button
                        disabled={busy || publicationPending}
                        onClick={() => navigate(() => edit(null))}
                      >
                        New scenario
                      </Button>
                    )}
                  </div>
                  <TextField
                    label="Search scenarios"
                    type="search"
                    value={query}
                    onChange={(e) => setQuery(e.target.value)}
                  />
                  <details className="cms-scenario-filters">
                    <summary>
                      Advanced scenario filters
                      {(persona !== 'all' || category || schedule || day) &&
                        ' · Active'}
                    </summary>
                    <SelectField
                      label="Filter by persona"
                      value={persona}
                      onChange={(e) => setPersona(e.target.value)}
                    >
                      <option value="all">All personas</option>
                      <option value="general">General / unassigned</option>
                      {content.personas.map((p) => (
                        <option key={p.persona_id} value={p.persona_id}>
                          {p.name}
                        </option>
                      ))}
                    </SelectField>
                    <SelectField
                      label="Filter by category"
                      value={category}
                      onChange={(event) => setCategory(event.target.value)}
                    >
                      <option value="">All categories</option>
                      <option value="uncategorized">No category</option>
                      {content.categories.map((option) => (
                        <option
                          key={option.category_id}
                          value={option.category_id}
                        >
                          {option.name}
                        </option>
                      ))}
                    </SelectField>
                    <SelectField
                      label="Filter by schedule"
                      value={schedule}
                      onChange={(event) => {
                        setSchedule(event.target.value)
                        if (event.target.value === 'non_scheduled') setDay('')
                      }}
                    >
                      <option value="">Any schedule</option>
                      <option value="scheduled">Scheduled</option>
                      <option value="non_scheduled">Unscheduled</option>
                    </SelectField>
                    <TextField
                      label="Filter by scheduled day"
                      type="number"
                      min={1}
                      max={30}
                      step={1}
                      placeholder="Any day"
                      value={day}
                      disabled={schedule === 'non_scheduled'}
                      onChange={(event) => setDay(event.target.value)}
                    />
                  </details>
                  <p className="admin-muted">{filtered.length} scenarios</p>
                  <ul className="cms-library">
                    {filtered.map((s) => (
                      <li key={s.scenario_id} className="cms-scenario-item">
                        <button
                          type="button"
                          disabled={busy || publicationPending}
                          aria-current={
                            selected?.scenario_id === s.scenario_id
                              ? 'true'
                              : undefined
                          }
                          onClick={() => navigate(() => edit(s))}
                        >
                          <strong>{s.title}</strong>
                          <span>
                            {[
                              ...(recapExpenses(s).length > 0
                                ? recapExpenses(s).map(recapSchedule)
                                : s.schedule_type === 'scheduled'
                                  ? [
                                      s.default_day != null
                                        ? `Day ${s.default_day}`
                                        : 'Scheduled',
                                    ]
                                  : []),
                              content.categories.find(
                                (item) => item.category_id === s.category_id,
                              )?.name,
                              content.personas.find(
                                (item) => item.persona_id === s.persona_intent,
                              )?.name,
                            ]
                              .filter(Boolean)
                              .join(' · ') || 'General / unassigned'}
                          </span>
                        </button>
                        {!isPublished && (
                          <DeleteControl
                            className="cms-scenario-delete"
                            disabled={busy || publicationPending}
                            label={`Delete scenario ${s.title}`}
                            onClick={() =>
                              navigate(() =>
                                setRemovingScenario({
                                  scenario: s,
                                  request: crypto.randomUUID(),
                                }),
                              )
                            }
                          />
                        )}
                      </li>
                    ))}
                  </ul>
                  {!filtered.length && <p>No scenarios match these filters.</p>}
                </section>
                <section className="admin-card" aria-label="Scenario editor">
                  {!editing ? (
                    <>
                      <h3>Select a scenario</h3>
                      <p>
                        Choose a library item to edit its content, or create an
                        ordinary scenario.
                      </p>
                    </>
                  ) : (
                    scenarioEditor
                  )}
                </section>
              </div>
            )}
          </AdminTabs>
        </>
      )}
      <Dialog
        open={removingScenario !== null}
        title="Delete scenario?"
        description={`Delete “${removingScenario?.scenario.title ?? ''}” and its choices and supporting content from this draft? Bill definitions and statistics are retained.`}
        onDismiss={() => setRemovingScenario(null)}
        dismissLabel="Cancel"
        dismissDisabled={busy}
      >
        <Button
          variant="danger"
          loading={busy}
          onClick={() =>
            void perform(async () => {
              if (!content || !removingScenario) return
              await deleteCmsScenario(
                content.workspace.version_id,
                content.workspace.revision,
                removingScenario.request,
                removingScenario.scenario.scenario_id,
              )
              const loaded = await readCmsDraft(content.workspace.version_id)
              setContent(loaded)
              if (
                selected?.scenario_id === removingScenario.scenario.scenario_id
              ) {
                setSelected(null)
                setEditing(false)
              }
              setDrafts(await listCmsDrafts())
              setRemovingScenario(null)
              setNotice('Scenario deleted.')
            })
          }
        >
          Delete scenario
        </Button>
      </Dialog>
      <Dialog
        open={deleting !== null}
        title="Delete draft?"
        description={`Permanently delete “${deleting?.name ?? ''}” and all its copied content? Published editions are not affected.`}
        onDismiss={() => setDeleting(null)}
        dismissLabel="Cancel"
        dismissDisabled={busy}
      >
        <Button
          variant="danger"
          loading={busy}
          onClick={() =>
            void perform(async () => {
              if (!deleting) return
              try {
                await deleteCmsDraft(deleting.version_id, deleting.revision)
              } catch (failure) {
                setDeleting(null)
                setDrafts(await listCmsDrafts())
                throw failure
              }
              if (content?.workspace.version_id === deleting.version_id) {
                setContent(null)
                setPersonaDirty(false)
                setJobDirty(false)
                setPopupDirty(false)
                setCacDirty(false)
                setEditing(false)
                setSelected(null)
              }
              setDrafts(await listCmsDrafts())
              setDeleting(null)
              setNotice('Draft deleted.')
            })
          }
        >
          Delete draft
        </Button>
      </Dialog>
      <Dialog
        open={leave !== null}
        title="Discard unsaved changes?"
        description="Your unsaved content edits will be lost."
        onDismiss={() => setLeave(null)}
        dismissLabel="Keep editing"
      >
        <Button
          variant="danger"
          onClick={() => {
            leave?.()
            setLeave(null)
          }}
        >
          Discard changes
        </Button>
      </Dialog>
      <Dialog
        open={Boolean(error)}
        title="CMS action failed"
        description={error}
        onDismiss={() => setError('')}
      />
    </section>
  )
}
