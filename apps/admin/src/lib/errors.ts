/** Server errors arrive as "Title: detail", which is how the bank's envelope is shaped. */
export function parseError(e: unknown): { title: string; detail: string } {
  const msg = e instanceof Error ? e.message : String(e)
  const i = msg.indexOf(": ")
  if (i === -1) return { title: "Something went wrong", detail: msg }
  const title = msg.slice(0, i)
  return { title: title === "Unauthorized" ? "Sign-in failed" : title, detail: msg.slice(i + 2) }
}
