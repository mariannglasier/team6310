import { FieldInfo } from '../../../components/ui/FieldInfo'
import { DeleteControl } from '../../../components/ui/DeleteControl'
import { TextField } from '../../../components/ui/FormFields'
import type { CmsExpenseInput } from '../../../services/cms'

import { NumericalFieldPanel, type NumericalControls } from './NumericalUpdates'
import { expenseKey, alphabeticalExpenses } from './personaExpenses'

// Presentation only: all state and persistence belong to the enclosing Persona form.
export function PersonaExpenseCards({
  expenses,
  onChange,
  onRemove,
  linked,
  numerical,
}: {
  numerical?: NumericalControls
  expenses: CmsExpenseInput[]
  onChange: (expenses: CmsExpenseInput[]) => void
  onRemove: (expense: CmsExpenseInput) => void
  linked: ReadonlySet<string>
}) {
  const update = (key: string, patch: Partial<CmsExpenseInput>) =>
    onChange(
      expenses.map((e) => (expenseKey(e) === key ? { ...e, ...patch } : e)),
    )
  return (
    <>
      {alphabeticalExpenses(expenses).map((expense) => {
        const key = expenseKey(expense)
        const label = expense.name || 'New expense'
        return (
          <article
            className="admin-card cms-expense"
            key={key}
            data-expense-key={key}
          >
            <DeleteControl
              className="cms-expense-remove"
              label={`Remove expense ${label}`}
              onClick={() => onRemove(expense)}
            />
            <details
              onInvalidCapture={(e) => {
                e.currentTarget.open = true
              }}
            >
              <summary>
                <strong>{label}</strong>{' '}
                <span className="admin-muted">
                  {expense.amount === ''
                    ? 'Amount not set'
                    : `$${expense.amount}`}
                  {expense.late_fee_amount !== ''
                    ? ` · Late fee $${expense.late_fee_amount}`
                    : ' · Late fee not set'}
                </span>
              </summary>
              <div className="cms-editor-fields">
                <TextField
                  label="Expense name"
                  value={expense.name}
                  required
                  onChange={(e) => update(key, { name: e.target.value })}
                />
                <div className="cms-inline">
                  <TextField
                    label="Expense amount (USD)"
                    labelAction={
                      <FieldInfo
                        label="Expense amount (USD)"
                        text="Principal charged per occurrence, not a monthly total. Enter a nonnegative exact USD amount with at most two decimal places. It is not deducted when the definition is saved."
                      />
                    }
                    inputMode="decimal"
                    required
                    value={expense.amount}
                    onChange={(e) => update(key, { amount: e.target.value })}
                  />
                  <TextField
                    label="Fixed late fee (USD)"
                    labelAction={
                      <FieldInfo
                        label="Fixed late fee (USD)"
                        text="In individual gameplay, a fixed fee is incurred once for an occurrence when the player chooses Ignore. Ignore does not immediately deduct cash; later full settlement includes principal plus the incurred fee. Enter an explicit amount, including zero when appropriate. This is not a percentage or recurring interest."
                      />
                    }
                    inputMode="decimal"
                    required
                    value={expense.late_fee_amount}
                    onChange={(e) =>
                      update(key, { late_fee_amount: e.target.value })
                    }
                  />
                </div>
                {numerical && (
                  <>
                    <NumericalFieldPanel
                      controls={numerical}
                      row={expense.expense_id}
                      destination={{
                        table: 'persona_expenses',
                        column: 'amount',
                      }}
                    />
                    <NumericalFieldPanel
                      controls={numerical}
                      row={expense.expense_id}
                      destination={{
                        table: 'persona_expenses',
                        column: 'late_fee_amount',
                      }}
                    />
                  </>
                )}
                {expense.expense_id && linked.has(expense.expense_id) && (
                  <p className="admin-muted">
                    Linked to a bill recap. The reference is preserved; this
                    expense cannot be removed while linked.
                  </p>
                )}
              </div>
            </details>
          </article>
        )
      })}
      {!expenses.length && <p>No bills are stored for this persona.</p>}
    </>
  )
}
