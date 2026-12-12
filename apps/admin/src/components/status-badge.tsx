import { Badge } from "@/components/ui/badge"
import { ACCOUNT_META, TONE_CLASS, TXN_META } from "@/lib/status"
import type { AccountStatus, Role, TxnStatus } from "@/lib/types"
import { cn } from "@/lib/utils"

export function TxnStatusBadge({ status }: { status: TxnStatus }) {
  const meta = TXN_META[status]
  return (
    <Badge variant="outline" className={cn("gap-1.5 font-medium", TONE_CLASS[meta.tone])}>
      <span className={cn("size-1.5 rounded-full bg-current", status === "PENDING" && "animate-pulse")} aria-hidden />
      {meta.label}
    </Badge>
  )
}

export function AccountStatusBadge({ status }: { status: AccountStatus }) {
  const meta = ACCOUNT_META[status]
  return (
    <Badge variant="outline" className={cn("gap-1.5 font-medium", TONE_CLASS[meta.tone])}>
      <span className="size-1.5 rounded-full bg-current" aria-hidden />
      {meta.label}
    </Badge>
  )
}

export function RoleBadge({ role }: { role: Role }) {
  return (
    <Badge
      variant="outline"
      className={cn("border-transparent", role === "STAFF" ? "bg-ok/10 text-ok" : "bg-muted text-muted-foreground")}
    >
      {role === "STAFF" ? "Staff" : "Customer"}
    </Badge>
  )
}
