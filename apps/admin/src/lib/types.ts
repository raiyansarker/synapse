// Shapes the dashboard reads. Every row comes from the City Bank API, or it does
// not appear at all.

export type Role = "STAFF" | "CUSTOMER"
export type AccountStatus = "ACTIVE" | "FROZEN" | "CLOSED"
export type TxnStatus = "PENDING" | "DECLINED" | "DEBITED" | "REVERSED" | "SETTLED" | "CREDITED"
export type Direction = "INCOMING" | "OUTGOING"
export type Source = "live"

export interface Account {
  virtualAddress: string
  balance: number
  status: AccountStatus
}

export interface SessionUser {
  id: string
  username: string
  role: Role
  account: Account | null
}

export interface UserCard {
  id: string
  username: string
  virtualAddress: string
  hasAvatar: boolean
}

export interface LedgerEntry {
  id: string
  direction: Direction
  sva: string
  rva: string
  amount: number
  status: TxnStatus
  createdAt: string
  updatedAt: string
  /** The City Bank customer this row belongs to. */
  customer: string
  source: Source
}

export interface Customer {
  id: string
  username: string
  virtualAddress: string
  balance: number
  status: AccountStatus
  role: Role
  joinedAt: string
  lastActiveAt: string
  /** Not in the directory route: the columns show "—" until the bank exposes them. */
  transactionCount?: number
  volume30d?: number
  /** Not in the directory route either. */
  failed30d?: number
  source: Source
}

export interface CustomersResult {
  items: Customer[]
  source: Source
  /** Why the list is not live, when it is not. */
  note?: string
  /** The directory returned a cursor: there are more customers than this page. */
  truncated: boolean
}

export interface SessionState {
  user: SessionUser | null
  expiresAt: string | null
  /** The dashboard could not ask the bank who you are. */
  problem?: { title: string; detail: string }
}

/** A call the bank may refuse or not have yet: the page shows the reason instead of failing. */
export interface LiveResult<T> {
  data: T | null
  error?: { title: string; detail: string; status: number }
}

/** Where a screen's rows come from: every customer's, or only the signed-in one's. */
export type LedgerScope = "bank" | "account"

export interface LedgerFeed {
  live: { items: LedgerEntry[]; nextCursor: string | null; scope: LedgerScope; error?: string }
}

export interface CustomerActivity {
  address: string
  rows: LedgerEntry[]
  failed: number
  settled: number
  volume: number
}

export interface OverviewStats {
  today: number
  volumeToday: number
  successRate: number
  customers: number
  restricted: number
  joined7d: number
  pending: number
}

export interface DayPoint {
  day: string
  settled: number
  failed: number
  volume: number
}

export interface StatusSlice {
  status: TxnStatus
  count: number
}

export interface CustomerShare {
  username: string
  volume: number
  count: number
}

export interface Overview {
  stats: OverviewStats
  series: DayPoint[]
  statusMix: StatusSlice[]
  attention: LedgerEntry[]
  topCustomers: CustomerShare[]
  source: Source
  scope: LedgerScope
  customersTruncated: boolean
  /** Rows this page actually read. */
  scanned: number
  error?: string
  recent: LedgerEntry[]
}
