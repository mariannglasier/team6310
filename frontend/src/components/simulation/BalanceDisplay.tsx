import { useEffect, useRef, useState } from 'react'
import { formatUsd } from '../../lib/money'
import { usdCents, type UsdCents } from '../../types/domain'

// Animation is presentation only; the accessible balance is always committed.
export function BalanceDisplay({
  balance,
  incomeKey,
  income,
  missedDays,
  label = 'Current balance',
  animateDecrease = false,
}: {
  balance: UsdCents | null
  incomeKey?: string
  income: UsdCents
  missedDays?: number | string | null
  label?: string
  animateDecrease?: boolean
}) {
  const [shown, setShown] = useState(balance)
  const [notification, setNotification] = useState<{
    key: string
    amount: UsdCents
    detail?: string
  } | null>(null)
  const previous = useRef(balance)
  const announced = useRef<string | undefined>(undefined)
  const days = Number(missedDays)
  const incomeDetail =
    Number.isFinite(days) && days > 0
      ? `-${days} ${days === 1 ? 'day' : 'days'}`
      : undefined
  useEffect(() => {
    const payday = incomeKey !== undefined && announced.current !== incomeKey
    const from =
      payday && balance !== null ? balance - income : previous.current
    const animateChange =
      payday ||
      (animateDecrease && from !== null && balance !== null && balance < from)
    previous.current = balance
    const reduced = window.matchMedia?.(
      '(prefers-reduced-motion: reduce)',
    ).matches
    let frame = 0
    let start: number | undefined
    const animate = (time: number) => {
      const firstFrame = start === undefined
      start ??= time
      const duration = payday ? 2250 : 900
      const progress = Math.min((time - start) / duration, 1)
      setShown(
        balance !== null && from !== null && animateChange && !reduced
          ? usdCents(Math.round(from + (balance - from) * progress))
          : balance,
      )
      if (payday && firstFrame) {
        announced.current = incomeKey
        setNotification({
          key: incomeKey,
          amount: income,
          detail: incomeDetail,
        })
      }
      if (progress < 1 && animateChange && !reduced)
        frame = requestAnimationFrame(animate)
    }
    frame = requestAnimationFrame(animate)
    return () => {
      cancelAnimationFrame(frame)
    }
  }, [balance, incomeKey, income, incomeDetail, animateDecrease])
  useEffect(() => {
    if (!notification) return
    const timer = window.setTimeout(() => setNotification(null), 6000)
    return () => window.clearTimeout(timer)
  }, [notification])
  const visible = incomeKey || animateDecrease ? shown : balance
  return (
    <>
      <strong
        className="finance-balance"
        aria-label={
          balance === null
            ? 'Balance unavailable'
            : `${label} ${formatUsd(balance)}`
        }
      >
        <span aria-hidden="true">
          {visible === null ? 'Unavailable' : formatUsd(visible)}
        </span>
      </strong>
      <span className="sr-only" aria-live="polite">
        {balance === null
          ? 'Balance unavailable'
          : `${label} ${formatUsd(balance)}`}
      </span>
      {notification !== null && (
        <p
          key={notification.key}
          className="finance-income-toast"
          role="status"
        >
          +{formatUsd(notification.amount)} received
          {notification.detail && (
            <span className="finance-income-detail">{notification.detail}</span>
          )}
        </p>
      )}
    </>
  )
}
