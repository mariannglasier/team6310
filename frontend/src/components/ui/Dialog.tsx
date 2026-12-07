import { useEffect, useId, useRef, type ReactNode } from 'react'
import { Button } from './Button'
import './ui.css'

interface DialogProps {
  open: boolean
  title: string
  description: string
  onDismiss?: () => void
  children?: ReactNode
  content?: ReactNode
  headerAside?: ReactNode
  className?: string
  focusTitle?: boolean
  hideDismissButton?: boolean
  dismissLabel?: string
  dismissDisabled?: boolean
}
// Native modal dialogs provide focus containment and inert background content.
export function Dialog({
  open,
  title,
  description,
  onDismiss,
  children,
  content,
  headerAside,
  className,
  focusTitle = false,
  hideDismissButton = false,
  dismissLabel = 'Close',
  dismissDisabled = false,
}: DialogProps) {
  const ref = useRef<HTMLDialogElement>(null)
  const dismissRef = useRef<HTMLButtonElement>(null)
  const titleRef = useRef<HTMLHeadingElement>(null)
  const id = useId()
  useEffect(() => {
    const dialog = ref.current
    if (!open || !dialog) return
    const trigger =
      document.activeElement instanceof HTMLElement
        ? document.activeElement
        : null
    dialog.showModal()
    if (focusTitle) titleRef.current?.focus()
    else dismissRef.current?.focus()
    return () => {
      if (dialog.open) dialog.close()
      if (trigger?.isConnected) trigger.focus()
    }
  }, [open, focusTitle])
  return (
    <dialog
      ref={ref}
      className={className ? `ui-dialog ${className}` : 'ui-dialog'}
      aria-labelledby={`${id}-title`}
      aria-describedby={`${id}-description`}
      onCancel={(event) => {
        event.preventDefault()
        if (!dismissDisabled) onDismiss?.()
      }}
    >
      <div className="ui-dialog__header">
        <div>
          <h2
            id={`${id}-title`}
            ref={titleRef}
            tabIndex={focusTitle ? -1 : undefined}
          >
            {title}
          </h2>
          <p id={`${id}-description`}>{description}</p>
        </div>
        {headerAside}
      </div>
      {content}
      {((onDismiss && !hideDismissButton) || children) && (
        <div className="ui-dialog__actions">
          {onDismiss && !hideDismissButton && (
            <Button
              ref={dismissRef}
              variant="secondary"
              disabled={dismissDisabled}
              onClick={onDismiss}
            >
              {dismissLabel}
            </Button>
          )}
          {children}
        </div>
      )}
    </dialog>
  )
}
