import { useQuery } from "@tanstack/react-query"
import { createFileRoute } from "@tanstack/react-router"
import {
  createColumnHelper,
  flexRender,
  getCoreRowModel,
  getFilteredRowModel,
  getPaginationRowModel,
  getSortedRowModel,
  useReactTable,
  type SortingState,
} from "@tanstack/react-table"
import { ArrowUpDown, ChevronLeft, ChevronRight, RefreshCw, Search, TriangleAlert } from "lucide-react"
import { useMemo, useState } from "react"
import { TxnStatusBadge } from "@/components/status-badge"
import { TransactionSheet } from "@/components/txn-sheet"
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select"
import { Skeleton } from "@/components/ui/skeleton"
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table"
import { ago, clock, count, shortId, taka } from "@/lib/format"
import { ledgerQuery } from "@/lib/queries"
import { TXN_META, TXN_ORDER } from "@/lib/status"
import type { LedgerEntry, TxnStatus } from "@/lib/types"

export const Route = createFileRoute("/_authed/transactions")({ component: TransactionsPage })

const col = createColumnHelper<LedgerEntry>()
const columns = [
  col.accessor("createdAt", {
    header: "When",
    cell: (cell) => <span className="whitespace-nowrap text-muted-foreground tnum">{clock(cell.getValue())}</span>,
  }),
  col.accessor("customer", {
    header: "Customer",
    cell: (cell) => <span className="font-medium">{cell.getValue()}</span>,
  }),
  col.accessor((entry) => (entry.direction === "OUTGOING" ? entry.rva : entry.sva), {
    id: "counterparty",
    header: "Counterparty",
    cell: (cell) => (
      <span className="whitespace-nowrap text-muted-foreground">
        {cell.row.original.direction === "OUTGOING" ? "to " : "from "}
        {cell.getValue()}
      </span>
    ),
  }),
  col.accessor("amount", {
    header: () => <div className="text-right">Amount</div>,
    cell: (cell) => <div className="text-right tnum">{taka(cell.getValue())}</div>,
  }),
  col.accessor("status", {
    header: "Status",
    cell: (cell) => <TxnStatusBadge status={cell.getValue()} />,
    sortingFn: (a, b, id) => TXN_ORDER.indexOf(a.getValue<TxnStatus>(id)) - TXN_ORDER.indexOf(b.getValue<TxnStatus>(id)),
  }),
  col.accessor("id", {
    header: "Id",
    enableSorting: false,
    cell: (cell) => <span className="font-mono text-xs text-muted-foreground">{shortId(cell.getValue())}</span>,
  }),
]

function TransactionsPage() {
  const ledger = useQuery(ledgerQuery)
  const [query, setQuery] = useState("")
  const [status, setStatus] = useState<"all" | TxnStatus>("all")
  const [failedOnly, setFailedOnly] = useState(false)
  const [sorting, setSorting] = useState<SortingState>([{ id: "createdAt", desc: true }])
  const [selected, setSelected] = useState<LedgerEntry | null>(null)

  const rows = useMemo(() => {
    const all = [...(ledger.data?.live.items ?? [])].sort((a, b) =>
      b.createdAt.localeCompare(a.createdAt),
    )
    return failedOnly ? all.filter((row) => row.status === "DECLINED" || row.status === "REVERSED") : all
  }, [ledger.data, failedOnly])

  const columnFilters = useMemo(() => {
    const filters: { id: string; value: unknown }[] = []
    if (status !== "all") filters.push({ id: "status", value: status })
    return filters
  }, [status])

  const table = useReactTable({
    data: rows,
    columns,
    state: { sorting, globalFilter: query, columnFilters },
    onSortingChange: setSorting,
    globalFilterFn: (row, _id, value: string) => {
      const needle = value.trim().toLowerCase()
      const entry = row.original
      return (
        entry.id.includes(needle) ||
        entry.customer.includes(needle) ||
        entry.sva.includes(needle) ||
        entry.rva.includes(needle)
      )
    },
    getCoreRowModel: getCoreRowModel(),
    getFilteredRowModel: getFilteredRowModel(),
    getSortedRowModel: getSortedRowModel(),
    getPaginationRowModel: getPaginationRowModel(),
    initialState: { pagination: { pageSize: 15 } },
    autoResetPageIndex: false,
  })

  const liveCount = ledger.data?.live.items.length ?? 0
  const shown = table.getRowModel().rows
  const filtered = table.getFilteredRowModel().rows.length
  const { pageIndex, pageSize } = table.getState().pagination

  return (
    <div className="space-y-4">
      {ledger.data?.live.error && (
        <Alert className="bg-card">
          <AlertTitle>Live transactions are not available</AlertTitle>
          <AlertDescription>{ledger.data.live.error}</AlertDescription>
        </Alert>
      )}
      {ledger.error && (
        <Alert variant="destructive" className="bg-card">
          <AlertTitle>Could not read the ledger</AlertTitle>
          <AlertDescription>{ledger.error.message}</AlertDescription>
        </Alert>
      )}

      <Card>
        <CardHeader>
          <CardTitle className="flex flex-wrap items-center justify-between gap-2">
            <span>Ledger</span>
            <span className="flex items-center gap-2">
              <Badge variant="outline" className="border-transparent bg-ok/10 text-ok">
                {count(liveCount)} live
              </Badge>
            </span>
          </CardTitle>
          <CardDescription>
            {ledger.data?.live.scope === "bank"
              ? "Every customer's rows, from GET /api/admin/transactions, newest first."
              : "Your own transactions from GET /api/transactions: this bank has no staff ledger route yet, and the customer route only ever returns the signed-in account's rows."}
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-3">
          <div className="flex flex-wrap items-center gap-2">
            <div className="relative min-w-0 flex-1">
              <Search className="pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                value={query}
                onChange={(event) => {
                  setQuery(event.target.value)
                  table.setPageIndex(0)
                }}
                placeholder="Search an id, a customer or an address"
                className="bg-card pl-9"
                spellCheck={false}
              />
            </div>
            <Select
              value={status}
              onValueChange={(value) => {
                setStatus(value as "all" | TxnStatus)
                table.setPageIndex(0)
              }}
            >
              <SelectTrigger className="w-40 bg-card">
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                <SelectItem value="all">Every status</SelectItem>
                {TXN_ORDER.map((value) => (
                  <SelectItem key={value} value={value}>
                    {TXN_META[value].label}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
            <Button
              variant={failedOnly ? "default" : "outline"}
              size="sm"
              onClick={() => {
                setFailedOnly((on) => !on)
                table.setPageIndex(0)
              }}
              aria-pressed={failedOnly}
            >
              <TriangleAlert /> Failed only
            </Button>
            <Button variant="outline" size="icon" onClick={() => ledger.refetch()} aria-label="Refresh the ledger">
              <RefreshCw className={ledger.isFetching ? "animate-spin" : undefined} />
            </Button>
          </div>

          <div className="overflow-x-auto rounded-lg border bg-card">
            <Table>
              <TableHeader>
                {table.getHeaderGroups().map((group) => (
                  <TableRow key={group.id}>
                    {group.headers.map((header) => (
                      <TableHead key={header.id} className="whitespace-nowrap">
                        {header.isPlaceholder ? null : header.column.getCanSort() ? (
                          <button
                            className="inline-flex items-center gap-1 outline-none hover:text-foreground focus-visible:underline"
                            onClick={header.column.getToggleSortingHandler()}
                          >
                            {flexRender(header.column.columnDef.header, header.getContext())}
                            <ArrowUpDown className="size-3 opacity-60" />
                          </button>
                        ) : (
                          flexRender(header.column.columnDef.header, header.getContext())
                        )}
                      </TableHead>
                    ))}
                  </TableRow>
                ))}
              </TableHeader>
              <TableBody>
                {ledger.isPending &&
                  Array.from({ length: 8 }).map((_, index) => (
                    <TableRow key={index}>
                      <TableCell colSpan={columns.length}>
                        <Skeleton className="h-6 w-full" />
                      </TableCell>
                    </TableRow>
                  ))}
                {!ledger.isPending && shown.length === 0 && (
                  <TableRow>
                    <TableCell colSpan={columns.length} className="py-10 text-center text-sm text-muted-foreground">
                      No transaction matches those filters.
                    </TableCell>
                  </TableRow>
                )}
                {shown.map((row) => (
                  <TableRow
                    key={row.id}
                    className="cursor-pointer"
                    onClick={() => setSelected(row.original)}
                  >
                    {row.getVisibleCells().map((cell) => (
                      <TableCell key={cell.id}>{flexRender(cell.column.columnDef.cell, cell.getContext())}</TableCell>
                    ))}
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>

          <div className="flex flex-wrap items-center justify-between gap-2">
            <span className="text-xs text-muted-foreground">
              {count(filtered)} rows · page {pageIndex + 1} of {Math.max(1, Math.ceil(filtered / pageSize))} ·
              updated {ledger.dataUpdatedAt ? ago(new Date(ledger.dataUpdatedAt).toISOString()) : "—"}
            </span>
            <div className="flex gap-1">
              <Button
                variant="outline"
                size="sm"
                onClick={() => table.previousPage()}
                disabled={!table.getCanPreviousPage()}
              >
                <ChevronLeft /> Previous
              </Button>
              <Button variant="outline" size="sm" onClick={() => table.nextPage()} disabled={!table.getCanNextPage()}>
                Next <ChevronRight />
              </Button>
            </div>
          </div>
        </CardContent>
      </Card>

      <TransactionSheet entry={selected} onClose={() => setSelected(null)} />
    </div>
  )
}
