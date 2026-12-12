import { createServerFn } from "@tanstack/react-start"
import type {
  CustomerActivity,
  CustomersResult,
  LedgerEntry,
  LedgerFeed,
  LiveResult,
  Overview,
  SessionState,
  SessionUser,
  UserCard,
} from "./types"

// Every data call runs on the dashboard's server: the browser never talks to the
// bank, so CITY_BANK_URL stays server-side and the bank needs no CORS headers.
// Server modules are imported inside each handler, keeping them out of the bundle.

export const getSession = createServerFn({ method: "GET" }).handler(async (): Promise<SessionState> => {
  const session = await import("@/server/session.server")
  const stored = session.readSession()
  if (!stored) return { user: null, expiresAt: null }
  try {
    const { me } = await import("@/server/bank.server")
    const user = await me(stored.token)
    if (user.role !== "STAFF") {
      // Customers sign in from the wallet. A customer token is not a console session.
      session.clearSession()
      return {
        user: null,
        expiresAt: null,
        problem: {
          title: "Staff accounts only",
          detail: "This console is for City Bank staff. Customer accounts sign in from the wallet app.",
        },
      }
    }
    return { user, expiresAt: stored.expiresAt }
  } catch (e) {
    const { ApiError, errorInfo } = await import("@/server/http.server")
    if (e instanceof ApiError && e.status === 401) {
      session.clearSession()
      return { user: null, expiresAt: null }
    }
    // The bank is unreachable or refused the token for another reason: keep the
    // cookie and tell the operator, instead of silently signing them out.
    const info = errorInfo(e)
    return { user: null, expiresAt: stored.expiresAt, problem: { title: info.title, detail: info.detail } }
  }
})

export const signIn = createServerFn({ method: "POST" })
  .validator((input: { username: string; pin: string }) => input)
  .handler(async ({ data }): Promise<SessionState> => {
    const bank = await import("@/server/bank.server")
    const session = await import("@/server/session.server")
    const result = await bank.login(data.username.trim().toLowerCase(), data.pin)
    if (result.user.role !== "STAFF") {
      // The bank authenticated them, but this console is for staff. Drop the token it just issued.
      try {
        await bank.logout(result.token)
      } catch {
        // Nothing to clean up if the revoke fails; the token expires on its own.
      }
      throw new Error(
        "Forbidden: This console is for City Bank staff. Customer accounts sign in from the wallet app.",
      )
    }
    session.writeSession({ token: result.token, expiresAt: result.expiresAt, username: result.user.username })
    return { user: result.user, expiresAt: result.expiresAt }
  })

export const signOut = createServerFn({ method: "POST" }).handler(async () => {
  const session = await import("@/server/session.server")
  const stored = session.readSession()
  session.clearSession()
  if (stored) {
    try {
      const { logout } = await import("@/server/bank.server")
      await logout(stored.token)
    } catch {
      // The cookie is gone either way; the token expires on its own.
    }
  }
  return { ok: true as const }
})

export const getOverview = createServerFn({ method: "GET" }).handler(
  async (): Promise<Overview> => (await import("@/server/data.server")).overview(),
)

export const getCustomers = createServerFn({ method: "GET" }).handler(
  async (): Promise<CustomersResult> => (await import("@/server/data.server")).listCustomers(),
)

export const getLedger = createServerFn({ method: "GET" }).handler(
  async (): Promise<LedgerFeed> => (await import("@/server/data.server")).ledgerFeed(),
)

export const findCustomer = createServerFn({ method: "GET" })
  .validator((address: string) => address)
  .handler(async ({ data }): Promise<LiveResult<UserCard>> => (await import("@/server/data.server")).findCustomer(data))

export const getCustomerProfile = createServerFn({ method: "GET" })
  .validator((id: string) => id)
  .handler(async ({ data }): Promise<LiveResult<SessionUser>> => (await import("@/server/data.server")).customerProfile(data))

export const getCustomerActivity = createServerFn({ method: "GET" })
  .validator((username: string) => username)
  .handler(async ({ data }): Promise<CustomerActivity> => (await import("@/server/data.server")).customerActivity(data))

export const updateCustomer = createServerFn({ method: "POST" })
  .validator((input: { id: string; body: { status?: string; role?: string } }) => input)
  .handler(async ({ data }) => (await import("@/server/data.server")).updateCustomer(data.id, data.body))

export const resetCustomerPin = createServerFn({ method: "POST" })
  .validator((input: { id: string; pin: string }) => input)
  .handler(async ({ data }) => (await import("@/server/data.server")).resetCustomerPin(data.id, data.pin))

export const getEntry = createServerFn({ method: "GET" })
  .validator((id: string) => id)
  .handler(async ({ data }): Promise<LiveResult<LedgerEntry>> => (await import("@/server/data.server")).entryById(data))
