import { scenarioProse } from '../../lib/gameplayText'
import type { ReactNode } from 'react'
import { Button } from '../ui/Button'
import { Dialog } from '../ui/Dialog'
import './consequenceDialog.css'

export function ConsequenceDialog({
  description,
  onContinue,
  busy,
  disabled,
  continueLabel = 'Continue',
  children,
}: {
  description: string
  onContinue?: () => void
  busy?: boolean
  disabled?: boolean
  continueLabel?: string
  children?: ReactNode
}) {
  return (
    <Dialog
      open
      focusTitle
      className="consequence-dialog"
      title="Consequence"
      description={scenarioProse(description)}
      content={children}
    >
      {onContinue && (
        <Button loading={busy} disabled={disabled} onClick={onContinue}>
          {continueLabel}
        </Button>
      )}
    </Dialog>
  )
}
