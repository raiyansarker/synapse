// Assembles what the pages render: the staff routes when this bank has them,
// the signed-in account's own rows when it does not, and a plain reason when
// the bank refuses. Nothing is invented: a route that is missing leaves the
// screen empty and says which route is missing.

import { TXN_ORDER } from "@/lib/status"
import type {
  Customer,
  CustomerActivity,
  CustomerShare,
  CustomersResult,
  DayPoint,
  LedgerEntry,
  LedgerFeed,
  LiveResult,
  Overview,
  OverviewStats,
  SessionUser,
  Source,
  StatusSlice,
  UserCard,
} from "@/lib/types"
import {
  adminResetPin,
  adminTransactions,
  adminUpdateUser,
  adminUsers,
  lookup,
  transaction,
  transactions,
  user,
  type AdminUser,
} from "./bank.server"
import { ApiError, errorInfo } from "./http.server"
import { requireSession, type StoredSession } from "./session.server"

const DAY = 86_400_000
const MONEY = (n: number) => Math.round(n * 100) / 100

/** The bank handle this console is pointed at. Addresses here look like name@city. */
export const HANDLE = "city"

/** A staff route answering 404 or 405 means this deployment does not have it yet. */
const isMissingRoute = (e: unknown) =>
  e instanceof ApiError && (e.status === 404 || e.status === 405)

function isSuccess(status: LedgerEntry["status"]) {
  return status === "SETTLED" || status === "CREDITED"
}

function isFailure(status: LedgerEntry["status"]) {
  return status === "DECLINED" || status === "REVERSED"
}

function startOfToday(now: number) {
  const date = new Date(now)
  date.setHours(0, 0, 0, 0)
  return date.getTime()
}

function toCustomer(user: AdminUser): Customer {
  return {
    id: user.id,
    username: user.username,
    virtualAddress: user.account?.virtualAddress ?? `${user.username}@${HANDLE}`,
    balance: user.account?.balance ?? 0,
    status: user.account?.status ?? "CLOSED",
    role: user.role,
    joinedAt: user.createdAt,
    lastActiveAt: user.updatedAt,
    source: "live",
  }
}

async function liveFeed(token: string, limit: number) {
  try {
    return await transactions(token, limit)
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) throw e
    const info = errorInfo(e)
    return { items: [] as LedgerEntry[], nextCursor: null, error: `${info.title}: ${info.detail}` }
  }
}

/** The whole bank when the staff route exists, the signed-in account's own rows when it does not. */
async function feed(session: StoredSession): Promise<LedgerFeed> {
  try {
    const page = await adminTransactions(session.token, { limit: 100 })
    return { live: { items: page.items, nextCursor: page.nextCursor, scope: "bank" } }
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) throw e
    if (!isMissingRoute(e)) throw e
    const own = await liveFeed(session.token, 100)
    return { live: { ...own, scope: "account" } }
  }
}

/** The staff directory when it exists. A bank without the route gets an empty list and a reason. */
async function directory(session: StoredSession): Promise<CustomersResult> {
  try {
    const page = await adminUsers(session.token, { limit: 100 })
    return {
      items: page.items.map(toCustomer),
      source: "live",
      truncated: page.nextCursor !== null,
    }
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) throw e
    if (!isMissingRoute(e)) throw e
    return {
      items: [],
      source: "live",
      truncated: false,
      note: "This bank has no /api/admin/users route yet, so there is no directory to list. Lookups by address are still live.",
    }
  }
}

export async function listCustomers(): Promise<CustomersResult> {
  return directory(requireSession())
}

export async function overview(): Promise<Overview> {
  const session = requireSession()
  const now = Date.now()
  const feedRows = await feed(session)
  const customers = await directory(session)

  const rows = [...feedRows.live.items].sort((a, b) => b.createdAt.localeCompare(a.createdAt))
  const source: Source = "live"

  const todayStart = startOfToday(now)
  const today = rows.filter((e) => Date.parse(e.createdAt) >= todayStart)
  const finished = today.filter((e) => e.status !== "PENDING")
  const succeeded = finished.filter((e) => isSuccess(e.status))

  const stats: OverviewStats = {
    today: today.length,
    volumeToday: MONEY(succeeded.reduce((n, e) => n + e.amount, 0)),
    successRate: finished.length === 0 ? 0 : (succeeded.length / finished.length) * 100,
    customers: customers.items.length,
    restricted: customers.items.filter((c) => c.status !== "ACTIVE").length,
    joined7d: customers.items.filter((c) => now - Date.parse(c.joinedAt) < 7 * DAY).length,
    pending: rows.filter((e) => e.status === "PENDING").length,
  }

  const series: DayPoint[] = []
  for (let i = 13; i >= 0; i--) {
    const start = todayStart - i * DAY
    const end = start + DAY
    const inDay = rows.filter((e) => {
      const at = Date.parse(e.createdAt)
      return at >= start && at < end
    })
    const settled = inDay.filter((e) => isSuccess(e.status))
    series.push({
      day: new Date(start).toLocaleDateString("en-GB", { day: "2-digit", month: "short" }),
      settled: settled.length,
      failed: inDay.filter((e) => isFailure(e.status)).length,
      volume: MONEY(settled.reduce((n, e) => n + e.amount, 0)),
    })
  }

  const statusMix: StatusSlice[] = TXN_ORDER.map((status) => ({
    status,
    count: rows.filter((e) => e.status === status).length,
  })).filter((slice) => slice.count > 0)

  const attention = rows
    .filter((e) => isFailure(e.status) && now - Date.parse(e.createdAt) < DAY)
    .slice(0, 6)

  const volumes = new Map<string, CustomerShare>()
  for (const entry of rows) {
    if (!isSuccess(entry.status)) continue
    const seen = volumes.get(entry.customer) ?? { username: entry.customer, volume: 0, count: 0 }
    seen.volume += entry.amount
    seen.count += 1
    volumes.set(entry.customer, seen)
  }
  const topCustomers = [...volumes.values()]
    .sort((a, b) => b.volume - a.volume)
    .slice(0, 5)
    .map((share) => ({ ...share, volume: MONEY(share.volume) }))

  return {
    stats,
    series,
    statusMix,
    attention,
    topCustomers,
    source,
    scope: feedRows.live.scope,
    customersTruncated: customers.truncated,
    scanned: rows.length,
    error: feedRows.live.error,
    recent: rows.slice(0, 8),
  }
}

export async function ledgerFeed(): Promise<LedgerFeed> {
  return feed(requireSession())
}

export async function findCustomer(address: string): Promise<LiveResult<UserCard>> {
  const token = requireSession().token
  try {
    return { data: await lookup(token, address.trim()) }
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) throw e
    return { data: null, error: errorInfo(e) }
  }
}

export async function customerProfile(id: string): Promise<LiveResult<SessionUser>> {
  const token = requireSession().token
  try {
    return { data: await user(token, id) }
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) throw e
    return { data: null, error: errorInfo(e) }
  }
}

export async function entryById(id: string): Promise<LiveResult<LedgerEntry>> {
  const session = requireSession()
  try {
    return { data: await transaction(session.token, id) }
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) throw e
    return { data: null, error: errorInfo(e) }
  }
}

/** One customer's rows, from the staff ledger when the bank has that route. */
export async function customerActivity(username: string): Promise<CustomerActivity> {
  const session = requireSession()
  const address = username.includes("@") ? username : `${username}@${HANDLE}`
  const summarise = (rows: LedgerEntry[]): CustomerActivity => {
    const sorted = [...rows].sort((a, b) => b.createdAt.localeCompare(a.createdAt)).slice(0, 30)
    const settled = sorted.filter((row) => isSuccess(row.status))
    return {
      address,
      rows: sorted,
      failed: sorted.filter((row) => isFailure(row.status)).length,
      settled: settled.length,
      volume: MONEY(settled.reduce((sum, row) => sum + row.amount, 0)),
    }
  }

  try {
    const page = await adminTransactions(session.token, { customer: address, limit: 30 })
    return summarise(page.items)
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) throw e
    if (!isMissingRoute(e)) throw e
    const own = username === session.username ? (await liveFeed(session.token, 100)).items : []
    return summarise(own)
  }
}

/** Freeze, unfreeze, close, or change a role. A refusal comes back as data, not a thrown error. */
export async function updateCustomer(
  id: string,
  body: { status?: string; role?: string },
): Promise<LiveResult<AdminUser>> {
  const token = requireSession().token
  try {
    return { data: await adminUpdateUser(token, id, body) }
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) throw e
    return { data: null, error: errorInfo(e) }
  }
}

export async function resetCustomerPin(id: string, pin: string): Promise<LiveResult<AdminUser>> {
  const token = requireSession().token
  try {
    return { data: await adminResetPin(token, id, pin) }
  } catch (e) {
    if (e instanceof ApiError && e.status === 401) throw e
    return { data: null, error: errorInfo(e) }
  }
}
