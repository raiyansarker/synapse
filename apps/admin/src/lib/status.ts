import type { AccountStatus, TxnStatus } from "./types"

export type Tone = "ok" | "warn" | "bad" | "muted" | "info"

// Statuses are one bank's participation on the transaction, so they read from
// this bank's side: the payer is Debited or Settled here, the payee is Credited.
export const TXN_META: Record<TxnStatus, { label: string; tone: Tone; hint: string }> = {
  PENDING: { label: "Pending", tone: "warn", hint: "Sent to the switch, no answer yet" },
  DEBITED: { label: "Debited", tone: "info", hint: "Payer debited, waiting on the payee's bank" },
  SETTLED: { label: "Settled", tone: "ok", hint: "Payer debited here, payee credited" },
  CREDITED: { label: "Credited", tone: "ok", hint: "Payee credited at this bank" },
  DECLINED: { label: "Declined", tone: "muted", hint: "No money moved" },
  REVERSED: { label: "Reversed", tone: "bad", hint: "Credit failed, the debit was refunded" },
}

export const TXN_ORDER: TxnStatus[] = ["PENDING", "DEBITED", "SETTLED", "CREDITED", "DECLINED", "REVERSED"]

export const ACCOUNT_META: Record<AccountStatus, { label: string; tone: Tone; hint: string }> = {
  ACTIVE: { label: "Active", tone: "ok", hint: "Can send and receive" },
  FROZEN: { label: "Frozen", tone: "warn", hint: "Sending is blocked" },
  CLOSED: { label: "Closed", tone: "muted", hint: "Account closed" },
}

export const TONE_CLASS: Record<Tone, string> = {
  ok: "bg-ok/10 text-ok border-transparent",
  warn: "bg-warn/10 text-warn border-transparent",
  bad: "bg-bad text-white border-transparent",
  muted: "bg-muted text-muted-foreground border-transparent",
  info: "bg-secondary text-foreground border-transparent",
}
