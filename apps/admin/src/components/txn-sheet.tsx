import { useQuery } from "@tanstack/react-query"
import { Check, Copy, Loader2, RefreshCw } from "lucide-react"
import { useState, type ReactNode } from "react"
import { toast } from "sonner"
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert"
import { Button } from "@/components/ui/button"
import { Sheet, SheetContent, SheetDescription, SheetHeader, SheetTitle } from "@/components/ui/sheet"
import { Skeleton } from "@/components/ui/skeleton"
import { clock, exact, shortId, taka } from "@/lib/format"
import { entryQuery } from "@/lib/queries"
import { TXN_META } from "@/lib/status"
import type { LedgerEntry } from "@/lib/types"
import { SourceBadge } from "./source-badge"
import { TxnStatusBadge } from "./status-badge"

export function TransactionSheet({ entry, onClose }: { entry: LedgerEntry | null; onClose: () => void }) {
  return (
    <Sheet open={entry !== null} onOpenChange={(open) => !open && onClose()}>
      <SheetContent side="right" className="w-full gap-0 overflow-y-auto sm:max-w-md">
        {entry && <TransactionDetail key={entry.id} entry={entry} />}
      </SheetContent>
    </Sheet>
  )
}

function TransactionDetail({ entry }: { entry: LedgerEntry }) {
  const [probing, setProbing] = useState(false)
  const [copied, setCopied] = useState(false)
  const probe = useQuery({ ...entryQuery(entry.id), enabled: probing })
  const meta = TXN_META[entry.status]

  async function copy() {
    try {
      await navigator.clipboard.writeText(entry.id)
      setCopied(true)
      toast.success("Transaction id copied")
      setTimeout(() => setCopied(false), 1500)
    } catch {
      toast.error("This browser blocked the clipboard")
    }
  }

  return (
    <>
      <SheetHeader className="border-b p-4">
        <div className="flex items-center gap-2">
          <SheetTitle className="text-sm font-medium">Transaction</SheetTitle>
          <SourceBadge />
        </div>
        <SheetDescription>{exact(entry.createdAt)}</SheetDescription>
      </SheetHeader>

      <div className="space-y-5 p-4">
        <div className="space-y-2">
          <p className="text-3xl font-semibold tracking-tight tnum">{taka(entry.amount)}</p>
          <p className="text-sm text-muted-foreground">
            <span className="text-foreground">{entry.sva}</span>
            <span aria-hidden> → </span>
            <span className="text-foreground">{entry.rva}</span>
          </p>
          <div className="flex items-center gap-2 pt-1">
            <TxnStatusBadge status={entry.status} />
            <span className="text-xs text-muted-foreground">{meta.hint}</span>
          </div>
        </div>

        <div className="rounded-lg border bg-card px-4">
          <Row label="Direction">{entry.direction === "OUTGOING" ? "Outgoing from City Bank" : "Incoming to City Bank"}</Row>
          <Row label="City Bank customer">{entry.customer}</Row>
          <Row label="Updated">{clock(entry.updatedAt)}</Row>
          <Row label="Source">
            <SourceBadge />
          </Row>
          <Row label="Transaction id">
            <button onClick={copy} className="inline-flex items-center gap-1.5 font-mono text-xs underline-offset-4 hover:underline">
              {shortId(entry.id)}
              {copied ? <Check className="size-3 text-ok" /> : <Copy className="size-3" />}
            </button>
          </Row>
        </div>

        <div className="space-y-2">
          <div className="flex items-center justify-between">
            <p className="text-sm font-medium">Check with the bank</p>
            <Button variant="outline" size="sm" onClick={() => setProbing(true)} disabled={probe.isFetching}>
              {probe.isFetching ? <Loader2 className="animate-spin" /> : <RefreshCw />} Fetch
            </Button>
          </div>
          {!probing && (
            <p className="text-xs leading-relaxed text-muted-foreground">
              {"Reads GET /api/transactions/{id} with your token. Works for your own transactions, and for "}
              any transaction when you signed in as staff.
            </p>
          )}
          {probing && probe.isPending && <Skeleton className="h-16 w-full" />}
          {probe.data?.data && (
            <div className="space-y-1 rounded-lg border bg-card p-3 text-xs">
              <div className="flex items-center justify-between">
                <span className="text-muted-foreground">Bank answered</span>
                <TxnStatusBadge status={probe.data.data.status} />
              </div>
              <p className="tnum text-foreground">{taka(probe.data.data.amount)}</p>
              <p className="text-muted-foreground">Updated {clock(probe.data.data.updatedAt)}</p>
            </div>
          )}
          {probe.data?.error && (
            <Alert variant="destructive" className="bg-card">
              <AlertTitle>{probe.data.error.title}</AlertTitle>
              <AlertDescription>{probe.data.error.detail}</AlertDescription>
            </Alert>
          )}
          {probe.error && (
            <Alert variant="destructive" className="bg-card">
              <AlertTitle>Could not ask the bank</AlertTitle>
              <AlertDescription>{probe.error.message}</AlertDescription>
            </Alert>
          )}
        </div>
      </div>
    </>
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
