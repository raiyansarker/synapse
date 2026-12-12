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
import { ArrowUpDown, ChevronLeft, ChevronRight, Search } from "lucide-react"
import { useMemo, useState, type FormEvent } from "react"
import { CustomerSheet } from "@/components/customer-sheet"
import { SourceBadge } from "@/components/source-badge"
import { AccountStatusBadge } from "@/components/status-badge"
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card"
import { Input } from "@/components/ui/input"
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select"
import { Skeleton } from "@/components/ui/skeleton"
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table"
import { ago, count, taka, takaShort } from "@/lib/format"
import { customersQuery } from "@/lib/queries"
import type { Customer } from "@/lib/types"

export const Route = createFileRoute("/_authed/customers")({ component: CustomersPage })

// A stable empty row set: a fresh [] on every render makes the table think its
// data changed, which retriggers its page reset and never settles.
const NO_CUSTOMERS: Customer[] = []

const col = createColumnHelper<Customer>()
const columns = [
  col.accessor("username", {
    header: "Customer",
    cell: (cell) => (
      <span className="block">
        <span className="flex items-center gap-2 font-medium">
          {cell.getValue()}
          {cell.row.original.role === "STAFF" && (
            <Badge variant="outline" className="border-transparent bg-ok/10 text-xs text-ok">
              Staff
            </Badge>
          )}
        </span>
        <span className="block text-xs text-muted-foreground">{cell.row.original.virtualAddress}</span>
      </span>
    ),
  }),
  col.accessor("status", {
    header: "Account",
    cell: (cell) => <AccountStatusBadge status={cell.getValue()} />,
    filterFn: "equals",
  }),
  col.accessor("balance", {
    header: () => <div className="text-right">Balance</div>,
    cell: (cell) => <div className="text-right tnum">{taka(cell.getValue())}</div>,
  }),
  col.accessor("transactionCount", {
    header: () => <div className="text-right">Transactions</div>,
    cell: (cell) => (
      <div className="text-right tnum text-muted-foreground">{cell.getValue() ?? "—"}</div>
    ),
  }),
  col.accessor("failed30d", {
    header: () => <div className="text-right">Failed</div>,
    cell: (cell) => {
      const failed = cell.getValue()
      if (failed === undefined) return <div className="text-right text-muted-foreground">—</div>
      return (
        <div className={failed > 0 ? "text-right tnum text-bad" : "text-right tnum text-muted-foreground"}>
          {failed}
        </div>
      )
    },
  }),
  col.accessor("volume30d", {
    header: () => <div className="text-right">Volume</div>,
    cell: (cell) => {
      const volume = cell.getValue()
      return (
        <div className="text-right tnum">
          {volume === undefined ? <span className="text-muted-foreground">—</span> : takaShort(volume)}
        </div>
      )
    },
  }),
  col.accessor("lastActiveAt", {
    header: "Last active",
    cell: (cell) => <span className="text-muted-foreground">{ago(cell.getValue())}</span>,
  }),
]

/** Accepts `nadia` or `nadia@city`; addresses at this bank always end in @city. */
function asAddress(input: string) {
  const value = input.trim().toLowerCase()
  if (!value) return ""
  return value.includes("@") ? value : `${value}@city`
}

function CustomersPage() {
  const customers = useQuery(customersQuery)
  const [query, setQuery] = useState("")
  const [lookup, setLookup] = useState("")
  const [selected, setSelected] = useState<{ address: string } | null>(null)
  const [sorting, setSorting] = useState<SortingState>([{ id: "lastActiveAt", desc: true }])
  const [status, setStatus] = useState<"all" | Customer["status"]>("all")

  const rows = customers.data?.items ?? NO_CUSTOMERS

  const table = useReactTable({
    data: rows,
    columns,
    state: {
      sorting,
      globalFilter: query,
      columnFilters: status === "all" ? [] : [{ id: "status", value: status }],
    },
    onSortingChange: setSorting,
    globalFilterFn: (row, _id, value: string) => {
      const needle = value.trim().toLowerCase()
      const customer = row.original
      return (
        customer.username.includes(needle) ||
        customer.virtualAddress.includes(needle) ||
        customer.status.toLowerCase().includes(needle)
      )
    },
    getCoreRowModel: getCoreRowModel(),
    getFilteredRowModel: getFilteredRowModel(),
    getSortedRowModel: getSortedRowModel(),
    getPaginationRowModel: getPaginationRowModel(),
    initialState: { pagination: { pageSize: 12 } },
    autoResetPageIndex: false,
  })

  const totals = useMemo(() => {
    const all = rows
    return {
      all: all.length,
      active: all.filter((row) => row.status === "ACTIVE").length,
      restricted: all.filter((row) => row.status !== "ACTIVE").length,
      failed: all.filter((row) => (row.failed30d ?? 0) > 0).length,
    }
  }, [rows])

  function submitLookup(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    const address = asAddress(lookup)
    if (!address) return
    setSelected({ address })
  }

  const page = table.getRowModel().rows
  const { pageIndex, pageSize } = table.getState().pagination
  const filtered = table.getFilteredRowModel().rows.length
  const live = customers.data?.source === "live"

  return (
    <div className="space-y-5">
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center justify-between gap-2">
            Look up a customer
            <SourceBadge />
          </CardTitle>
          <CardDescription>
            An exact address, read straight from the bank: GET /api/users/lookup. A name alone becomes
            name@city.
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-3">
          <form onSubmit={submitLookup} className="flex flex-wrap gap-2">
            <div className="relative min-w-0 flex-1">
              <Search className="pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                value={lookup}
                onChange={(event) => setLookup(event.target.value)}
                placeholder="raiyan@city"
                className="bg-card pl-9"
                spellCheck={false}
                autoCapitalize="none"
              />
            </div>
            <Button type="submit" disabled={lookup.trim().length === 0}>
              Look up
            </Button>
          </form>
          <p className="text-xs leading-relaxed text-muted-foreground">
            Another bank's customer answers exactly like an unknown handle: City Bank will not say who exists
            elsewhere. The profile that the lookup found, and every action in it, is staff-only.
          </p>
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle className="flex flex-wrap items-center justify-between gap-2">
            <span>Customer directory</span>
            {customers.data && <SourceBadge />}
          </CardTitle>
          <CardDescription>
            {count(totals.all)}
            {customers.data?.truncated ? "+" : ""} accounts · {count(totals.active)} active ·{" "}
            {count(totals.restricted)} frozen or closed
            {live ? "" : ` · ${count(totals.failed)} with a failed payment`}
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-3">
          {customers.data?.note && (
            <Alert className="bg-card">
              <AlertTitle>The directory route is missing</AlertTitle>
              <AlertDescription>{customers.data.note}</AlertDescription>
            </Alert>
          )}

          <div className="flex flex-wrap items-center gap-2">
            <div className="relative min-w-0 flex-1">
              <Search className="pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
              <Input
                value={query}
                onChange={(event) => {
                  setQuery(event.target.value)
                  table.setPageIndex(0)
                }}
                placeholder="Filter by name, address or status"
                className="bg-card pl-9"
                spellCheck={false}
              />
            </div>
            <Select
              value={status}
              onValueChange={(value) => {
                setStatus(value as "all" | Customer["status"])
                table.setPageIndex(0)
              }}
            >
              <SelectTrigger className="w-40 bg-card">
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                <SelectItem value="all">Every account</SelectItem>
                <SelectItem value="ACTIVE">Active</SelectItem>
                <SelectItem value="FROZEN">Frozen</SelectItem>
                <SelectItem value="CLOSED">Closed</SelectItem>
              </SelectContent>
            </Select>
            <span className="text-xs text-muted-foreground">
              {count(filtered)} of {count(totals.all)}
            </span>
          </div>

          {customers.error && (
            <Alert variant="destructive" className="bg-card">
              <AlertTitle>Could not read the directory</AlertTitle>
              <AlertDescription>{customers.error.message}</AlertDescription>
            </Alert>
          )}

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
                {customers.isPending &&
                  Array.from({ length: 6 }).map((_, index) => (
                    <TableRow key={index}>
                      <TableCell colSpan={columns.length}>
                        <Skeleton className="h-6 w-full" />
                      </TableCell>
                    </TableRow>
                  ))}
                {!customers.isPending && page.length === 0 && (
                  <TableRow>
                    <TableCell colSpan={columns.length} className="py-10 text-center text-sm text-muted-foreground">
                      No customer matches that filter.
                    </TableCell>
                  </TableRow>
                )}
                {page.map((row) => (
                  <TableRow
                    key={row.id}
                    className="cursor-pointer"
                    onClick={() => setSelected({ address: row.original.virtualAddress })}
                  >
                    {row.getVisibleCells().map((cell) => (
                      <TableCell key={cell.id}>{flexRender(cell.column.columnDef.cell, cell.getContext())}</TableCell>
                    ))}
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          </div>

          <div className="flex items-center justify-between gap-2">
            <span className="text-xs text-muted-foreground">
              Page {pageIndex + 1} of {Math.max(1, Math.ceil(filtered / pageSize))}
              {customers.data?.truncated && " · more on the bank than this page shows"}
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

      <CustomerSheet address={selected?.address ?? null} onClose={() => setSelected(null)} />
    </div>
  )
}
