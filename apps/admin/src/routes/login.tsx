import { useMutation, useQueryClient } from "@tanstack/react-query"
import { createFileRoute, redirect, useNavigate, useRouter } from "@tanstack/react-router"
import { Eye, EyeOff, Loader2, MoveRight, ShieldCheck } from "lucide-react"
import { useState, type FormEvent } from "react"
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { signIn } from "@/lib/api"
import { parseError } from "@/lib/errors"
import { sessionQuery } from "@/lib/queries"

export const Route = createFileRoute("/login")({
  beforeLoad: async ({ context }) => {
    const session = await context.queryClient.ensureQueryData(sessionQuery)
    if (session.user) throw redirect({ to: "/overview" })
  },
  component: LoginPage,
})

function LoginPage() {
  const [username, setUsername] = useState("")
  const [pin, setPin] = useState("")
  const [reveal, setReveal] = useState(false)
  const navigate = useNavigate()
  const router = useRouter()
  const queryClient = useQueryClient()

  const mutation = useMutation({
    mutationFn: (input: { username: string; pin: string }) => signIn({ data: input }),
    onSuccess: async (session) => {
      queryClient.setQueryData(sessionQuery.queryKey, session)
      await router.invalidate()
      await navigate({ to: "/overview", replace: true })
    },
  })

  const problem = mutation.error ? parseError(mutation.error) : undefined
  const pinComplete = /^[0-9]{5}$/.test(pin)
  const canSubmit = username.trim().length > 0 && pinComplete

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!canSubmit || mutation.isPending) return
    mutation.mutate({ username, pin })
  }

  return (
    <div className="grid min-h-dvh lg:grid-cols-[1.05fr_minmax(0,1fr)]">
      <aside className="relative hidden flex-col justify-between overflow-hidden bg-primary p-10 text-primary-foreground lg:flex">
        <div className="flex items-center gap-2">
          <span className="text-xl font-semibold tracking-tight">city</span>
          <span className="h-4 w-px bg-primary-foreground/30" />
          <span className="text-xs text-primary-foreground/60">Synapse operator console</span>
        </div>

        <div className="space-y-8">
          <div className="space-y-3">
            <p className="text-xs uppercase tracking-[0.2em] text-primary-foreground/50">City Bank · Dhaka</p>
            <h1 className="max-w-sm text-3xl font-semibold leading-tight tracking-tight">
              Every taka that moves, one row at a time.
            </h1>
            <p className="max-w-sm text-sm leading-relaxed text-primary-foreground/70">
              Customers, transactions and the day's figures for City Bank on the Synapse network.
            </p>
          </div>

        </div>

        <div className="flex items-center gap-2 text-[11px] text-primary-foreground/50">
          <ShieldCheck className="size-3.5" aria-hidden />
          Live City Bank API · tokens last 12 hours
        </div>
      </aside>

      <main className="flex flex-col justify-center px-6 py-12 sm:px-10">
        <div className="mx-auto w-full max-w-sm space-y-8">
          <div className="flex items-center gap-2 lg:hidden">
            <span className="text-xl font-semibold tracking-tight">city</span>
            <span className="h-4 w-px bg-border" />
            <span className="text-xs text-muted-foreground">Operator console</span>
          </div>

          <div className="space-y-2">
            <h2 className="text-2xl font-semibold tracking-tight">Sign in</h2>
            <p className="text-sm text-muted-foreground">
              Use the City Bank staff credentials issued to you. There is no sign-up here: the bank creates
              accounts, and only a staff account may open the console.
            </p>
          </div>

          <form className="space-y-5" onSubmit={submit} noValidate>
            <div className="space-y-2">
              <Label htmlFor="username">Username</Label>
              <Input
                id="username"
                name="username"
                value={username}
                onChange={(event) => setUsername(event.target.value.replace(/\s/g, ""))}
                autoComplete="username"
                autoCapitalize="none"
                autoCorrect="off"
                spellCheck={false}
                className="h-11 bg-card"
                placeholder="fahim"
                required
              />
            </div>

            <div className="space-y-2">
              <div className="flex items-baseline justify-between">
                <Label htmlFor="pin">PIN</Label>
                <span className="text-xs text-muted-foreground">5 digits</span>
              </div>
              <div className="relative">
                <Input
                  id="pin"
                  name="pin"
                  type={reveal ? "text" : "password"}
                  inputMode="numeric"
                  autoComplete="current-password"
                  maxLength={5}
                  value={pin}
                  onChange={(event) => setPin(event.target.value.replace(/\D/g, "").slice(0, 5))}
                  aria-describedby="pin-hint"
                  className="h-11 bg-card pr-11 text-lg tracking-[0.5em] tnum"
                  required
                />
                <Button
                  type="button"
                  variant="ghost"
                  size="icon-sm"
                  className="absolute right-1.5 top-1/2 -translate-y-1/2 text-muted-foreground"
                  onClick={() => setReveal((on) => !on)}
                  aria-label={reveal ? "Hide PIN" : "Show PIN"}
                >
                  {reveal ? <EyeOff /> : <Eye />}
                </Button>
              </div>
              <p id="pin-hint" className="text-xs text-muted-foreground">
                The PIN the bank issued with the account. Five digits, no letters.
              </p>
            </div>

            {problem && (
              <Alert variant="destructive" className="bg-card">
                <AlertTitle>{problem.title}</AlertTitle>
                <AlertDescription>{problem.detail}</AlertDescription>
              </Alert>
            )}

            <Button type="submit" size="lg" className="w-full" disabled={!canSubmit || mutation.isPending}>
              {mutation.isPending ? (
                <>
                  <Loader2 className="animate-spin" /> Signing in
                </>
              ) : (
                <>
                  Sign in <MoveRight />
                </>
              )}
            </Button>
          </form>

          <p className="text-xs leading-relaxed text-muted-foreground">
            Staff accounts only. A customer signing in here is sent back to the wallet app — the bank
            authenticates them, and this console then refuses the session.
          </p>
        </div>
      </main>
    </div>
  )
}
