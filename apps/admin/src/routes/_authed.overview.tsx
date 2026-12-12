import { useQuery } from "@tanstack/react-query"
import { createFileRoute, Link } from "@tanstack/react-router"
import { ArrowLeftRight, Radio, TriangleAlert } from "lucide-react"
import { useState } from "react"
import { Bar, BarChart, CartesianGrid, XAxis } from "recharts"
import { SourceBadge } from "@/components/source-badge"
import { AccountStatusBadge, RoleBadge, TxnStatusBadge } from "@/components/status-badge"
import { TransactionSheet } from "@/components/txn-sheet"
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { ChartContainer, ChartTooltip, ChartTooltipContent, type ChartConfig } from "@/components/ui/chart"
import { Skeleton } from "@/components/ui/skeleton"
import { ago, clock, count, percent, shortId, taka, takaShort } from "@/lib/format"
import { overviewQuery, sessionQuery } from "@/lib/queries"
import { TXN_META } from "@/lib/status"
import type { LedgerEntry } from "@/lib/types"

export const Route = createFileRoute("/_authed/overview")({ component: OverviewPage })

const chartConfig = {
  settled: { label: "Settled or credited", color: "var(--chart-2)" },
  failed: { label: "Failed", color: "var(--chart-3)" },
} satisfies ChartConfig

function Kpi({
  label,
  value,
  hint,
  loading,
}: {
  label: string
  value: string
  hint: string
  loading: boolean
}) {
  return (
    <Card>
      <CardHeader>
        <CardDescription className="flex items-center justify-between gap-2">
          {label}
          {!loading && <SourceBadge />}
        </CardDescription>
        {loading ? <Skeleton className="h-9 w-24" /> : <CardTitle className="text-3xl tnum">{value}</CardTitle>}
        <p className="text-xs text-muted-foreground">{hint}</p>
      </CardHeader>
    </Card>
  )
}

function OverviewPage() {
  const overview = useQuery(overviewQuery)
  const session = useQuery(sessionQuery)
  const [selected, setSelected] = useState<LedgerEntry | null>(null)

  const data = overview.data
  const user = session.data?.user
  const bankWide = data?.scope === "bank"

  return (
    <div className="space-y-5">
      {overview.error && (
        <Alert variant="destructive" className="bg-card">
          <AlertTitle>Could not read the dashboard</AlertTitle>
          <AlertDescription>{overview.error.message}</AlertDescription>
        </Alert>
      )}
      {data?.error && (
        <Alert className="bg-card">
          <TriangleAlert />
          <AlertTitle>The ledger route did not answer</AlertTitle>
          <AlertDescription>{data.error}</AlertDescription>
        </Alert>
      )}
      {data && !bankWide && (
        <Alert className="bg-card">
          <TriangleAlert />
          <AlertTitle>This bank has no staff ledger route yet</AlertTitle>
          <AlertDescription>
            Every figure below counts only your own account's live rows. Deploy{" "}
            <code className="text-xs">GET /api/admin/transactions</code> and this page reads the whole bank.
          </AlertDescription>
        </Alert>
      )}

      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <Kpi
          label="Transactions today"
          value={count(data?.stats.today ?? 0)}
          hint="Since midnight, bank time"
          loading={overview.isPending}
        />
        <Kpi
          label="Moved today"
          value={takaShort(data?.stats.volumeToday ?? 0)}
          hint="Settled or credited only"
          loading={overview.isPending}
        />
        <Kpi
          label="Success rate"
          value={percent(data?.stats.successRate ?? 0)}
          hint="Of everything that finished"
          loading={overview.isPending}
        />
        <Kpi
          label="Customers"
          value={count(data?.stats.customers ?? 0)}
          hint={
            data?.customersTruncated
              ? `${count(data.stats.restricted)} restricted · first page only`
              : `${count(data?.stats.restricted ?? 0)} frozen or closed`
          }
          loading={overview.isPending}
        />
      </div>

      <div className="grid gap-4 xl:grid-cols-5">
        <Card className="xl:col-span-3 xl:self-start">
          <CardHeader>
            <CardTitle className="flex items-center justify-between gap-2">
              Finished transactions
              <SourceBadge />
            </CardTitle>
            <CardDescription>Last 14 days, by the day the bank booked them</CardDescription>
          </CardHeader>
          <CardContent>
            <ChartContainer config={chartConfig} className="h-56 w-full">
              <BarChart data={data?.series ?? []} margin={{ left: 4, right: 4 }}>
                <CartesianGrid vertical={false} />
                <XAxis dataKey="day" tickLine={false} axisLine={false} interval={1} />
                <ChartTooltip content={<ChartTooltipContent />} />
                <Bar dataKey="settled" stackId="a" fill="var(--color-settled)" radius={[0, 0, 3, 3]} />
                <Bar dataKey="failed" stackId="a" fill="var(--color-failed)" radius={[3, 3, 0, 0]} />
              </BarChart>
            </ChartContainer>
            <div className="mt-4 grid grid-cols-2 gap-4 border-t pt-4">
              <div>
                <p className="text-xs text-muted-foreground">Pending with the switch</p>
                <p className="text-lg font-semibold tnum">{count(data?.stats.pending ?? 0)}</p>
              </div>
              <div>
                <p className="text-xs text-muted-foreground">Opened in the last 7 days</p>
                <p className="text-lg font-semibold tnum">{count(data?.stats.joined7d ?? 0)}</p>
              </div>
            </div>
          </CardContent>
        </Card>

        <div className="space-y-4 xl:col-span-2">
          <Card>
            <CardHeader>
              <CardTitle className="flex items-center justify-between gap-2">
                <span className="flex items-center gap-2">
                  <Radio className="size-4 text-ok" aria-hidden /> Live from City Bank
                </span>
                <SourceBadge />
              </CardTitle>
              <CardDescription>
                {bankWide
                  ? "Every customer's rows, from GET /api/admin/transactions"
                  : "Your own rows only: GET /api/transactions is scoped to you"}
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-3">
              {session.isPending ? (
                <Skeleton className="h-14 w-full" />
              ) : user ? (
                <div className="space-y-1">
                  <p className="text-sm font-medium">{user.username}</p>
                  <p className="text-xs text-muted-foreground">{user.account?.virtualAddress ?? "No account attached"}</p>
                  <div className="flex flex-wrap items-center gap-2 pt-1">
                    <RoleBadge role={user.role} />
                    {user.account && <AccountStatusBadge status={user.account.status} />}
                    {user.account && <span className="text-sm tnum">{taka(user.account.balance)}</span>}
                  </div>
                </div>
              ) : (
                <p className="text-sm text-muted-foreground">No session.</p>
              )}

              <div className="grid grid-cols-2 gap-3 border-t pt-3 text-sm">
                <div>
                  <p className="text-xs text-muted-foreground">Rows read</p>
                  <p className="font-semibold tnum">{count(data?.scanned ?? 0)}</p>
                </div>
                <div>
                  <p className="text-xs text-muted-foreground">Moved today</p>
                  <p className="font-semibold tnum">{takaShort(data?.stats.volumeToday ?? 0)}</p>
                </div>
              </div>

              {data && data.recent.length > 0 ? (
                <ul className="divide-y border-t pt-1">
                  {data.recent.slice(0, 3).map((entry) => (
                    <li key={entry.id}>
                      <button
                        onClick={() => setSelected(entry)}
                        className="flex w-full items-center justify-between gap-2 py-2 text-left text-xs outline-none hover:text-foreground focus-visible:bg-accent"
                      >
                        <span className="truncate">
                          <span className="tnum">{taka(entry.amount)}</span>{" "}
                          <span className="text-muted-foreground">
                            {entry.direction === "OUTGOING" ? `to ${entry.rva}` : `from ${entry.sva}`}
                          </span>
                        </span>
                        <TxnStatusBadge status={entry.status} />
                      </button>
                    </li>
                  ))}
                </ul>
              ) : (
                <p className="border-t pt-3 text-xs leading-relaxed text-muted-foreground">
                  The bank returned no transactions. Start a payment, or check the ledger page.
                </p>
              )}
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle className="flex items-center justify-between gap-2">
                Most active customers
                <SourceBadge />
              </CardTitle>
              <CardDescription>By settled volume in the rows this page read</CardDescription>
            </CardHeader>
            <CardContent>
              <ul className="divide-y">
                {(data?.topCustomers ?? []).map((share) => (
                  <li key={share.username} className="flex items-center justify-between gap-3 py-2 text-sm">
                    <span className="truncate">{share.username}</span>
                    <span className="tnum text-muted-foreground">
                      {taka(share.volume)} <span className="text-xs">· {share.count}</span>
                    </span>
                  </li>
                ))}
                {data && data.topCustomers.length === 0 && (
                  <li className="py-2 text-sm text-muted-foreground">No settled volume yet.</li>
                )}
              </ul>
            </CardContent>
          </Card>
        </div>
      </div>

      <div className="grid gap-4 xl:grid-cols-5">
        <Card className="xl:col-span-3">
          <CardHeader>
            <CardTitle>Recent activity</CardTitle>
            <CardDescription>
              {bankWide ? "Every row the bank returned, newest first" : "Your own rows, newest first"}
            </CardDescription>
          </CardHeader>
          <CardContent>
            <ul className="divide-y">
              {(data?.recent ?? []).map((entry) => (
                <li key={entry.id}>
                  <button
                    onClick={() => setSelected(entry)}
                    className="flex w-full items-center gap-3 py-2.5 text-left text-sm outline-none hover:bg-accent/40 focus-visible:bg-accent"
                  >
                    <SourceBadge />
                    <span className="min-w-0 flex-1 truncate">
                      <span className="font-medium tnum">{taka(entry.amount)}</span>{" "}
                      <span className="text-muted-foreground">{entry.customer}</span>{" "}
                      <span className="text-muted-foreground">
                        {entry.direction === "OUTGOING" ? `to ${entry.rva}` : `from ${entry.sva}`}
                      </span>
                    </span>
                    <TxnStatusBadge status={entry.status} />
                    <span className="w-16 text-right text-xs text-muted-foreground">{ago(entry.createdAt)}</span>
                  </button>
                </li>
              ))}
              {overview.isPending && (
                <li className="py-3">
                  <Skeleton className="h-6 w-full" />
                </li>
              )}
            </ul>
            <Link
              to="/transactions"
              className="mt-3 inline-flex items-center gap-1.5 text-sm font-medium underline-offset-4 hover:underline"
            >
              <ArrowLeftRight className="size-4" /> Open the full ledger
            </Link>
          </CardContent>
        </Card>

        <Card className="xl:col-span-2">
          <CardHeader>
            <CardTitle className="flex items-center justify-between gap-2">
              Needs attention
              <SourceBadge />
            </CardTitle>
            <CardDescription>Reversals and declines in the last 24 hours</CardDescription>
          </CardHeader>
          <CardContent>
            {data && data.attention.length === 0 && (
              <p className="py-4 text-sm text-muted-foreground">Nothing needs attention right now.</p>
            )}
            <ul className="divide-y">
              {(data?.attention ?? []).map((entry) => (
                <li key={entry.id}>
                  <button
                    onClick={() => setSelected(entry)}
                    className="flex w-full items-center justify-between gap-3 py-2.5 text-left text-sm outline-none hover:bg-accent/40 focus-visible:bg-accent"
                  >
                    <span className="min-w-0">
                      <span className="block font-medium tnum">
                        {taka(entry.amount)}{" "}
                        <span className="font-normal text-muted-foreground">{shortId(entry.id)}</span>
                      </span>
                      <span className="text-xs text-muted-foreground">
                        {entry.customer} · {TXN_META[entry.status].hint} · {clock(entry.createdAt)}
                      </span>
                    </span>
                    <TxnStatusBadge status={entry.status} />
                  </button>
                </li>
              ))}
            </ul>
          </CardContent>
        </Card>
      </div>

      <TransactionSheet entry={selected} onClose={() => setSelected(null)} />
    </div>
  )
}
