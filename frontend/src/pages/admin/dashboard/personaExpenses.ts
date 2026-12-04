import type { CmsExpenseInput } from '../../../services/cms'

export const expenseKey = (expense: CmsExpenseInput) =>
  expense.expense_id ?? expense.client_key!
export function alphabeticalExpenses(expenses: readonly CmsExpenseInput[]) {
  return [...expenses].sort(
    (a, b) =>
      Number(!a.name.trim()) - Number(!b.name.trim()) ||
      a.name.trim().localeCompare(b.name.trim(), 'en') ||
      expenseKey(a).localeCompare(expenseKey(b), 'en'),
  )
}
