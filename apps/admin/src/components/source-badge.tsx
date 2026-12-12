import { Badge } from "@/components/ui/badge"
import { cn } from "@/lib/utils"

/** Says a number was read from the bank. Nothing on this console is invented. */
export function SourceBadge({ className }: { className?: string }) {
  return (
    <Badge variant="outline" className={cn("border-transparent bg-ok/10 text-xs text-ok", className)}>
      <span className="size-1.5 rounded-full bg-ok" aria-hidden />
      Live
    </Badge>
  )
}
