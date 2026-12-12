import { deleteCookie, getCookie, getRequest, setCookie } from "@tanstack/react-start/server"

// The bank's bearer token lives in an httpOnly cookie: the browser holds it but
// no script can read it, and every data call is made from this server anyway.
export const COOKIE = "city_admin"

export interface StoredSession {
  token: string
  expiresAt: string
  username: string
}

export function readSession(): StoredSession | null {
  const raw = getCookie(COOKIE)
  if (!raw) return null
  try {
    // cookie-es encodes on the way out and decodes on the way in, so this is the JSON we wrote.
    const parsed = JSON.parse(raw) as StoredSession
    if (!parsed.token || !parsed.expiresAt) return null
    // Tokens live for 12 hours. A minute of slack stops a request racing its own expiry.
    if (Date.parse(parsed.expiresAt) - Date.now() < 60_000) return null
    return parsed
  } catch {
    return null
  }
}

export function writeSession(session: StoredSession) {
  const maxAge = Math.max(60, Math.floor((Date.parse(session.expiresAt) - Date.now()) / 1000) - 30)
  setCookie(COOKIE, JSON.stringify(session), {
    httpOnly: true,
    sameSite: "lax",
    path: "/",
    maxAge,
    secure: isHttps(),
  })
}

export function clearSession() {
  deleteCookie(COOKIE, { path: "/" })
}

export function requireSession(): StoredSession {
  const session = readSession()
  if (!session) throw new Error("Unauthorized: Sign in to City Bank to use the console.")
  return session
}

function isHttps() {
  try {
    const request = getRequest()
    return new URL(request.url).protocol === "https:" || request.headers.get("x-forwarded-proto") === "https"
  } catch {
    return false
  }
}
