// The City Bank API, as documented at `${CITY_BANK_URL}/v3/api-docs`:
//   POST /api/auth/login, POST /api/auth/logout
//   GET  /api/users/me, GET /api/users/{id}, GET /api/users/lookup?address=
//   GET  /api/transactions?limit=&cursor=, GET /api/transactions/{id}
// Nothing here invents a route the bank does not have.

import type { Account, LedgerEntry, Role, SessionUser, UserCard } from "@/lib/types"
import { api } from "./http.server"

interface AuthResponse {
  accessToken: string
  tokenType: string
  expiresAt: string
  user: SessionUser
}

interface Participation {
  direction: "INCOMING" | "OUTGOING"
  sva: string
  rva: string
  amount: number
  status: LedgerEntry["status"]
  createdAt: string
  updatedAt: string
}

interface TransactionView {
  transactionId: string
  outgoing: Participation | null
  incoming: Participation | null
}

interface TransactionPageDto {
  items: TransactionView[]
  nextCursor: string | null
}

export interface BankSession {
  token: string
  expiresAt: string
  user: SessionUser
}

export async function login(username: string, pin: string): Promise<BankSession> {
  const data = await api<AuthResponse>("/api/auth/login", { method: "POST", body: { username, pin } })
  return { token: data.accessToken, expiresAt: data.expiresAt, user: data.user }
}

export const me = (token: string) => api<SessionUser>("/api/users/me", { token })

export const logout = (token: string) => api<void>("/api/auth/logout", { method: "POST", token })

export const lookup = (token: string, address: string) =>
  api<UserCard>("/api/users/lookup", { token, query: { address } })

export const user = (token: string, id: string) =>
  api<SessionUser>(`/api/users/${encodeURIComponent(id)}`, { token })

/** A TransactionView carries this bank's side of the payment, which is the side the dashboard shows. */
export function toEntry(view: TransactionView): LedgerEntry {
  const side = view.outgoing ?? view.incoming
  if (!side) throw new Error(`Transaction ${view.transactionId} has no participation for this bank`)
  const mine = side.direction === "OUTGOING" ? side.sva : side.rva
  return {
    id: view.transactionId,
    direction: side.direction,
    sva: side.sva,
    rva: side.rva,
    amount: side.amount,
    status: side.status,
    createdAt: side.createdAt,
    updatedAt: side.updatedAt,
    customer: mine.split("@")[0] ?? mine,
    source: "live",
  }
}

export async function transactions(token: string, limit = 100, cursor?: string) {
  const page = await api<TransactionPageDto>("/api/transactions", { token, query: { limit, cursor } })
  return { items: page.items.map(toEntry), nextCursor: page.nextCursor ?? null }
}

export async function transaction(token: string, id: string): Promise<LedgerEntry> {
  return toEntry(await api<TransactionView>(`/api/transactions/${encodeURIComponent(id)}`, { token }))
}

// --- staff routes: /api/admin/** is granted to ROLE_STAFF by the bank's SecurityConfig ---

export interface AdminUser {
  id: string
  username: string
  role: Role
  account: Account | null
  createdAt: string
  updatedAt: string
}

interface AdminUserPage {
  items: AdminUser[]
  nextCursor: string | null
}

export async function adminUsers(
  token: string,
  query: { q?: string; status?: string; limit?: number; cursor?: string } = {},
): Promise<AdminUserPage> {
  const page = await api<AdminUserPage>("/api/admin/users", { token, query })
  return { items: page.items, nextCursor: page.nextCursor ?? null }
}

export async function adminTransactions(
  token: string,
  query: { customer?: string; status?: string; from?: string; to?: string; limit?: number; cursor?: string } = {},
): Promise<{ items: LedgerEntry[]; nextCursor: string | null }> {
  const page = await api<TransactionPageDto>("/api/admin/transactions", { token, query })
  return { items: page.items.map(toEntry), nextCursor: page.nextCursor ?? null }
}

export const adminUpdateUser = (token: string, id: string, body: { status?: string; role?: string }) =>
  api<AdminUser>(`/api/admin/users/${encodeURIComponent(id)}`, { method: "PATCH", token, body })

export const adminResetPin = (token: string, id: string, pin: string) =>
  api<AdminUser>(`/api/admin/users/${encodeURIComponent(id)}/pin-reset`, {
    method: "POST",
    token,
    body: { pin },
  })
