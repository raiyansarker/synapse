import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query"
import { KeyRound, Loader2, ShieldCheck, ShieldOff, Snowflake, Sun, XCircle } from "lucide-react"
import { useState, type ReactNode } from "react"
import { toast } from "sonner"
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { Sheet, SheetContent, SheetDescription, SheetHeader, SheetTitle } from "@/components/ui/sheet"
import { Skeleton } from "@/components/ui/skeleton"
import { resetCustomerPin, updateCustomer } from "@/lib/api"
import { ago, shortId, taka } from "@/lib/format"
import { activityQuery, lookupQuery, profileQuery } from "@/lib/queries"
import { AccountStatusBadge, RoleBadge, TxnStatusBadge } from "./status-badge"

type Outcome = { ok: boolean; title: string; detail?: string }

export function CustomerSheet({ address, onClose }: { address: string | null; onClose: () => void }) {
  return (
    <Sheet open={address !== null} onOpenChange={(open) => !open && onClose()}>
      <SheetContent side="right" className="w-full gap-0 overflow-y-auto sm:max-w-lg">
        {address && <CustomerDetail key={address} address={address} />}
      </SheetContent>
    </Sheet>
  )
}

function CustomerDetail({ address }: { address: string }) {
  const lookup = useQuery(lookupQuery(address))
  const [profiling, setProfiling] = useState(false)
  const [pin, setPin] = useState("")
  const [outcome, setOutcome] = useState<Outcome | null>(null)
  const card = lookup.data?.data
  const username = card?.username ?? address.split("@")[0]
  const profile = useQuery({ ...profileQuery(card?.id ?? ""), enabled: profiling && Boolean(card?.id) })
  const activity = useQuery(activityQuery(username))
  const queryClient = useQueryClient()

  const accountStatus = profile.data?.data?.account?.status
  const role = profile.data?.data?.role

  const refresh = async () => {
    await queryClient.invalidateQueries()
  }

  const edit = useMutation({
    mutationFn: (body: { status?: string; role?: string }) =>
      updateCustomer({ data: { id: card?.id ?? "", body } }),
    onSuccess: async (result, body) => {
      if (result.data) {
        setOutcome({
          ok: true,
          title: body.status
            ? `Account is now ${body.status.toLowerCase()}`
            : `Role is now ${body.role?.toLowerCase()}`,
          detail: "City Bank accepted the change.",
        })
        setProfiling(true)
        await refresh()
        toast.success(body.status ? `Account ${body.status.toLowerCase()}` : `Role ${body.role?.toLowerCase()}`)
      } else {
        setOutcome({
          ok: false,
          title: result.error?.title ?? "The bank refused",
          detail: result.error?.detail,
        })
      }
    },
    onError: (error) => setOutcome({ ok: false, title: "Could not reach the bank", detail: error.message }),
  })

  const resetPin = useMutation({
    mutationFn: () => resetCustomerPin({ data: { id: card?.id ?? "", pin } }),
    onSuccess: async (result) => {
      if (result.data) {
        setPin("")
        setOutcome({
          ok: true,
          title: "PIN replaced",
          detail: "The old PIN and that customer's session no longer work.",
        })
        await refresh()
        toast.success("PIN replaced")
      } else {
        setOutcome({ ok: false, title: result.error?.title ?? "The bank refused", detail: result.error?.detail })
      }
    },
    onError: (error) => setOutcome({ ok: false, title: "Could not reach the bank", detail: error.message }),
  })

  const id = card?.id
  const busy = edit.isPending || resetPin.isPending
  const canAct = Boolean(id) && !busy

  return (
    <>
      <SheetHeader className="border-b p-4">
        <SheetTitle className="text-base">{username}</SheetTitle>
        <SheetDescription className="flex items-center gap-2">
          {address}
          {role && <RoleBadge role={role} />}
        </SheetDescription>
      </SheetHeader>

      <div className="space-y-6 p-4">
        <section className="space-y-2">
          <SectionHeading title="City Bank API" note="GET /api/users/lookup" />
          {lookup.isPending && <Skeleton className="h-20 w-full" />}
          {lookup.data?.data && (
            <div className="rounded-lg border bg-card px-4">
              <Row label="Username">{lookup.data.data.username}</Row>
              <Row label="Address">{lookup.data.data.virtualAddress}</Row>
              <Row label="Avatar">{lookup.data.data.hasAvatar ? "Uploaded" : "None"}</Row>
              <Row label="User id">
                <span className="font-mono text-xs">{lookup.data.data.id}</span>
              </Row>
            </div>
          )}
          {lookup.data?.error && (
            <Alert className="bg-card">
              <AlertTitle>
                {lookup.data.error.status === 404 ? "Not on the live API" : lookup.data.error.title}
              </AlertTitle>
              <AlertDescription>
                {lookup.data.error.status === 404
                  ? "The bank has no customer at this address."
                  : lookup.data.error.detail}
              </AlertDescription>
            </Alert>
          )}
          {lookup.error && (
            <Alert variant="destructive" className="bg-card">
              <AlertTitle>Could not reach the bank</AlertTitle>
              <AlertDescription>{lookup.error.message}</AlertDescription>
            </Alert>
          )}
        </section>

        <section className="space-y-2">
          <SectionHeading
            title="Account"
            note="GET /api/users/{id}"
            action={
              <Button variant="outline" size="xs" onClick={() => setProfiling(true)} disabled={!card || profile.isFetching}>
                {profile.isFetching ? <Loader2 className="animate-spin" /> : <ShieldCheck />} Open
              </Button>
            }
          />
          {profiling && profile.isPending && <Skeleton className="h-24 w-full" />}
          {profile.data?.data && (
            <div className="rounded-lg border bg-card px-4">
              <Row label="Role">
                <RoleBadge role={profile.data.data.role} />
              </Row>
              <Row label="Address">{profile.data.data.account?.virtualAddress ?? "No account"}</Row>
              <Row label="Balance">
                <span className="tnum">{profile.data.data.account ? taka(profile.data.data.account.balance) : "—"}</span>
              </Row>
              <Row label="Status">
                {profile.data.data.account ? <AccountStatusBadge status={profile.data.data.account.status} /> : "—"}
              </Row>
            </div>
          )}
          {profile.data?.error && (
            <Alert className="bg-card">
              <AlertTitle>{profile.data.error.title}</AlertTitle>
              <AlertDescription>{profile.data.error.detail}</AlertDescription>
            </Alert>
          )}
          {!profiling && (
            <p className="text-xs leading-relaxed text-muted-foreground">
              Role, account status and balance are live. City Bank lets a staff token read any customer's
              profile by id.
            </p>
          )}
        </section>

        <section className="space-y-2">
          <SectionHeading title="Actions" note="staff routes" />
          <div className="grid grid-cols-2 gap-2">
            {accountStatus !== "FROZEN" ? (
              <Button variant="outline" size="sm" disabled={!canAct} onClick={() => edit.mutate({ status: "FROZEN" })}>
                <Snowflake /> {edit.isPending ? "Freezing…" : "Freeze"}
              </Button>
            ) : (
              <Button variant="outline" size="sm" disabled={!canAct} onClick={() => edit.mutate({ status: "ACTIVE" })}>
                <Sun /> {edit.isPending ? "Opening…" : "Unfreeze"}
              </Button>
            )}
            <Button variant="outline" size="sm" disabled={!canAct} onClick={() => edit.mutate({ status: "CLOSED" })}>
              <XCircle /> Close
            </Button>
            {role === "STAFF" ? (
              <Button variant="outline" size="sm" disabled={!canAct} onClick={() => edit.mutate({ role: "CUSTOMER" })}>
                <ShieldOff /> Make customer
              </Button>
            ) : (
              <Button variant="outline" size="sm" disabled={!canAct} onClick={() => edit.mutate({ role: "STAFF" })}>
                <ShieldCheck /> Make staff
              </Button>
            )}
            <div className="col-span-2 flex gap-2">
              <Input
                value={pin}
                onChange={(event) => setPin(event.target.value.replace(/\D/g, "").slice(0, 5))}
                inputMode="numeric"
                placeholder="New 5 digit PIN"
                aria-label="New PIN"
                className="h-8 bg-card text-sm tracking-[0.3em] tnum"
              />
              <Button
                variant="outline"
                size="sm"
                disabled={!id || pin.length !== 5 || resetPin.isPending}
                onClick={() => resetPin.mutate()}
              >
                <KeyRound /> {resetPin.isPending ? "Saving…" : "Reset PIN"}
              </Button>
            </div>
          </div>

          {outcome && (
            <Alert variant={outcome.ok ? "default" : "destructive"} className="bg-card">
              <AlertTitle>{outcome.title}</AlertTitle>
              {outcome.detail && <AlertDescription>{outcome.detail}</AlertDescription>}
            </Alert>
          )}

          <p className="text-xs leading-relaxed text-muted-foreground">
            These call <code className="text-xs">PATCH /api/admin/users/{"{id}"}</code> and{" "}
            <code className="text-xs">POST /api/admin/users/{"{id}"}/pin-reset</code>, which this console ships
            with. If the bank has not been redeployed yet, the answer above says the route is missing — nothing
            changing is the correct result.
          </p>
        </section>

        <section className="space-y-2">
          <SectionHeading title="Recent transactions" note={`${activity.data?.rows.length ?? 0} rows`} />
          {activity.data && (
            <div className="flex flex-wrap gap-2 text-xs text-muted-foreground">
              <span>{activity.data.settled} settled</span>
              <span aria-hidden>·</span>
              <span className={activity.data.failed > 0 ? "text-bad" : undefined}>{activity.data.failed} failed</span>
              <span aria-hidden>·</span>
              <span className="tnum">{taka(activity.data.volume)} moved</span>
            </div>
          )}
          {activity.isPending && <Skeleton className="h-24 w-full" />}
          {activity.data && activity.data.rows.length > 0 && (
            <div className="divide-y rounded-lg border bg-card">
              {activity.data.rows.slice(0, 12).map((row) => (
                <div key={row.id} className="flex items-center gap-2 px-3 py-2 text-xs">
                  <span className="min-w-0 flex-1 truncate">
                    <span className="tnum text-foreground">{taka(row.amount)}</span>{" "}
                    <span className="text-muted-foreground">
                      {row.direction === "OUTGOING" ? `to ${row.rva}` : `from ${row.sva}`}
                    </span>
                  </span>
                  <TxnStatusBadge status={row.status} />
                  <span className="w-14 text-right text-muted-foreground">{ago(row.createdAt)}</span>
                  <span className="hidden font-mono text-muted-foreground sm:inline">{shortId(row.id)}</span>
                </div>
              ))}
            </div>
          )}
          {activity.data && activity.data.rows.length === 0 && (
            <p className="text-xs text-muted-foreground">No transactions this console can see.</p>
          )}
          <p className="text-xs leading-relaxed text-muted-foreground">
            Read from <code className="text-xs">GET /api/admin/transactions?customer=</code>. Without that route
            only your own account's rows can be read.
          </p>
        </section>

      </div>
    </>
  )
}

function SectionHeading({ title, note, action }: { title: string; note: string; action?: ReactNode }) {
  return (
    <div className="flex items-center justify-between gap-2">
      <h3 className="text-sm font-medium">{title}</h3>
      <span className="flex items-center gap-2 text-xs text-muted-foreground">
        {note}
        {action}
      </span>
    </div>
  )
}

function Row({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="flex items-baseline justify-between gap-4 border-b py-2.5 text-sm last:border-0">
      <span className="text-muted-foreground">{label}</span>
      <span className="min-w-0 truncate text-right">{children}</span>
    </div>
  )
}
