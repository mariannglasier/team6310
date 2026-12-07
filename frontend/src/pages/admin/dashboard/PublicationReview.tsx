import { useState } from 'react'
import { Button } from '../../../components/ui/Button'
import { Dialog } from '../../../components/ui/Dialog'
import { FieldInfo } from '../../../components/ui/FieldInfo'
import {
  CmsPublicationBlocked,
  CmsPublicationUncertain,
  preflightCmsPublication,
  publishCmsDraft,
  readCmsDraft,
  type CmsContent,
  type CmsPublicationReport,
} from '../../../services/cms'

import { publicationFindingView } from './publicationFindings'

export function PublicationReview({
  content,
  dirty,
  busy,
  perform,
  onPending,
  onPublished,
  onOpenScenario,
}: {
  content: CmsContent
  dirty: boolean
  busy: boolean
  perform: (action: () => Promise<void>) => Promise<void>
  onPending: (pending: boolean) => void
  onPublished: (loaded: CmsContent, setLive: boolean) => Promise<void>
  onOpenScenario: (id: string) => void
}) {
  const [report, setReport] = useState<CmsPublicationReport | null>(null)
  const [setLive, setSetLive] = useState(false)
  const [request, setRequest] = useState<string | null>(null)
  const [uncertain, setUncertain] = useState(false)
  const [error, setError] = useState('')
  async function review() {
    setError('')
    const loaded = await preflightCmsPublication(content.workspace.version_id)
    setReport(loaded)
    setRequest(null)
    setSetLive(false)
  }
  return (
    <>
      <div className="cms-publication-launch">
        <span className="cms-info-heading">
          Publication
          <FieldInfo
            label="Publication"
            text="Review the entire saved edition before publishing. Publication freezes this edition and adds it to Published editions. The Live setting controls new games. Draft edits are saved only through Save Changes. Warnings do not authorize gameplay repairs."
          />
        </span>
        <Button
          variant="secondary"
          disabled={busy || dirty}
          onClick={() => void perform(review)}
        >
          Review publication
        </Button>
        {dirty && (
          <span className="cms-unsaved">
            Save or reload unsaved changes before reviewing publication.
          </span>
        )}
      </div>
      <Dialog
        open={report !== null}
        className="cms-publication-dialog"
        title="Publication review"
        description={`Review “${content.workspace.name}” · saved revision ${report?.revision ?? ''}. Fix blockers before publishing. Warnings are optional content concerns to review.`}
        dismissDisabled={busy || uncertain}
        onDismiss={() => setReport(null)}
        content={
          report && (
            <>
              <div className="cms-publication-report">
                <p>
                  Edition {report.version_number} · Revision {report.revision}
                </p>
                {error && <p role="alert">{error}</p>}
                {report.revision !== content.workspace.revision && (
                  <p role="alert">
                    The workspace revision changed. Close review and Reload
                    draft, then review again.
                  </p>
                )}
                {(['blocker', 'warning'] as const).map((severity) => {
                  const findings = [
                    ...new Map(
                      report.findings
                        .filter((f) => f.severity === severity)
                        .map((f) => {
                          const view = publicationFindingView(f, content)
                          return [
                            JSON.stringify([f.code, view.locations]),
                            f,
                          ] as const
                        }),
                    ).values(),
                  ]
                  return (
                    <details
                      key={severity}
                      className={`cms-publication-category cms-publication-category--${severity}`}
                      open={severity === 'blocker'}
                    >
                      <summary>
                        {severity === 'blocker' ? 'Blockers' : 'Warnings'} (
                        {findings.length})
                      </summary>
                      <div className="cms-publication-findings">
                        {!findings.length && <p>No {severity} findings.</p>}
                        {findings.map((finding, index) => {
                          const view = publicationFindingView(finding, content)
                          return (
                            <details
                              key={index}
                              className="cms-publication-finding"
                            >
                              <summary>
                                <strong>{view.title}</strong>
                                <span className="cms-publication-locations">
                                  {view.locations
                                    .map((r) => r.label)
                                    .join('; ')}
                                </span>
                              </summary>
                              <div className="cms-publication-explanation">
                                <p>{view.explanation}</p>
                                {[
                                  ...new Set(
                                    view.locations
                                      .map((r) => r.scenarioId)
                                      .filter((id) => id !== undefined),
                                  ),
                                ].map((id) => (
                                  <Button
                                    key={id}
                                    variant="secondary"
                                    disabled={busy || uncertain}
                                    onClick={() => {
                                      setReport(null)
                                      onOpenScenario(id)
                                    }}
                                  >
                                    Open scenario:{' '}
                                    {
                                      content.scenarios.find(
                                        (s) => s.scenario_id === id,
                                      )?.title
                                    }
                                  </Button>
                                ))}
                              </div>
                            </details>
                          )
                        })}
                      </div>
                    </details>
                  )
                })}
              </div>
              {uncertain && (
                <p role="status">
                  Publication awaiting confirmation. Retry the same request.
                </p>
              )}
            </>
          )
        }
      >
        <label className="cms-set-live">
          <input
            type="checkbox"
            checked={setLive}
            disabled={busy || uncertain}
            onChange={(event) => {
              setSetLive(event.target.checked)
              setRequest(null)
            }}
          />
          Set Live on Publish
        </label>
        <Button
          loading={busy}
          disabled={
            !report ||
            (!uncertain &&
              (!report.can_publish ||
                report.revision !== content.workspace.revision))
          }
          onClick={() =>
            void perform(async () => {
              if (!report) return
              const id = request ?? crypto.randomUUID()
              setRequest(id)
              setError('')
              try {
                const result = await publishCmsDraft(report, id, setLive)
                setUncertain(true)
                onPending(true)
                const loaded = await readCmsDraft(result.version_id)
                if (
                  loaded.edition?.status !== 'published' ||
                  loaded.publication?.version_id !== result.version_id
                )
                  throw new CmsPublicationUncertain(
                    'Publication may have completed. Retry the same request to confirm it.',
                  )
                await onPublished(loaded, setLive)
                setReport(null)
                setUncertain(false)
                onPending(false)
              } catch (failure) {
                if (failure instanceof CmsPublicationBlocked) {
                  setReport(failure.report)
                  setRequest(null)
                } else if (failure instanceof CmsPublicationUncertain) {
                  setUncertain(true)
                  onPending(true)
                }
                setError(
                  failure instanceof Error
                    ? failure.message
                    : 'Unable to confirm publication.',
                )
              }
            })
          }
        >
          {uncertain ? 'Retry publication confirmation' : 'Publish'}
        </Button>
      </Dialog>
    </>
  )
}
