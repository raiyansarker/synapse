// City Bank speaks one envelope on every route:
//   { success, data, meta }  on success,  { success, error, meta }  on failure.
// Everything the dashboard reads goes through here, so a route that refuses or
// is missing turns into one predictable error instead of a fetch-shaped surprise.

export class ApiError extends Error {
  readonly title: string
  readonly detail: string
  readonly status: number

  constructor(title: string, detail: string, status: number) {
    super(`${title}: ${detail}`)
    this.name = "ApiError"
    this.title = title
    this.detail = detail
    this.status = status
  }
}

export function errorInfo(e: unknown): { title: string; detail: string; status: number } {
  if (e instanceof ApiError) return { title: e.title, detail: e.detail, status: e.status }
  return {
    title: "City Bank did not answer",
    detail: e instanceof Error ? e.message : String(e),
    status: 0,
  }
}

/** A dead session is not a data problem: it must reach the sign-in screen. */
export function rethrowIfSignedOut(e: unknown) {
  if (e instanceof ApiError && e.status === 401) {
    throw new Error("Unauthorized: This session has ended. Sign in again.")
  }
}

export const bankUrl = () =>
  (process.env.CITY_BANK_URL ?? "https://city.synapse.raiyansarker.com").replace(/\/+$/, "")

interface Envelope<T> {
  success?: boolean
  data?: T
  error?: { title?: string; detail?: string }
  meta?: { requestId?: string }
}

export interface CallOptions {
  method?: "GET" | "POST" | "PUT" | "PATCH" | "DELETE"
  token?: string | null
  body?: unknown
  query?: Record<string, string | number | undefined | null>
}

export async function api<T>(path: string, options: CallOptions = {}): Promise<T> {
  const url = new URL(bankUrl() + path)
  for (const [key, value] of Object.entries(options.query ?? {})) {
    if (value !== undefined && value !== null && value !== "") url.searchParams.set(key, String(value))
  }

  const headers: Record<string, string> = { accept: "application/json" }
  if (options.body !== undefined) headers["content-type"] = "application/json"
  if (options.token) headers.authorization = `Bearer ${options.token}`

  let response: Response
  try {
    response = await fetch(url.toString(), {
      method: options.method ?? "GET",
      headers,
      body: options.body === undefined ? undefined : JSON.stringify(options.body),
      signal: AbortSignal.timeout(12_000),
    })
  } catch (e) {
    throw new ApiError(
      "City Bank is unreachable",
      `No answer from ${url.origin}. ${e instanceof Error ? e.message : String(e)}`,
      0,
    )
  }

  const text = await response.text()
  if (response.status === 204 || text.trim() === "") {
    if (!response.ok) throw new ApiError("Request failed", `${response.status} ${response.statusText}`, response.status)
    return undefined as T
  }

  let envelope: Envelope<T>
  try {
    envelope = JSON.parse(text) as Envelope<T>
  } catch {
    throw new ApiError(
      "Unexpected answer",
      `${url.pathname} answered ${response.status} with something that is not JSON.`,
      response.status,
    )
  }

  if (envelope.success === false) {
    throw new ApiError(
      envelope.error?.title ?? "Request failed",
      envelope.error?.detail ?? `${response.status} ${response.statusText}`,
      response.status,
    )
  }
  if (!response.ok) {
    throw new ApiError("Request failed", `${response.status} ${response.statusText}`, response.status)
  }
  return envelope.data as T
}
