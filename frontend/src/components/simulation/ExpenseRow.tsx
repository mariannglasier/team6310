import type { ReactNode } from 'react'
import { formatUsd } from '../../lib/money'
import type { UsdCents } from '../../types/domain'

// Shared sidebar presentation for upcoming and overdue bills.
export function ExpenseRow({
  name,
  dueLabel,
  amount,
  detail,
  actions,
  variant,
}: {
  name: string
  dueLabel?: string
  amount: UsdCents | null
  detail?: ReactNode
  actions?: ReactNode
  variant?: 'overdue'
}) {
  return (
    <li
      className={`finance-expense-row${variant ? ` finance-expense--${variant}` : ''}`}
    >
      {actions ? (
        <div className="finance-expense-leading bill-actions">{actions}</div>
      ) : (
        <span className="finance-expense-leading">
          <span className="finance-bill-icon">
            <svg
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              strokeWidth="1.7"
              aria-hidden="true"
            >
              <rect x="4" y="5" width="16" height="15" rx="2" />
              <path d="M8 3v4m8-4v4M4 10h16m-12 4h3m2 0h3" />
            </svg>
          </span>
        </span>
      )}
      <div className="finance-expense-details">
        {dueLabel && <small>{dueLabel}</small>}
        <strong>{name}</strong>
        {detail}
      </div>
      <span className="finance-expense-amount">
        {amount === null ? 'Amount unavailable' : formatUsd(amount)}
      </span>
    </li>
  )
}
