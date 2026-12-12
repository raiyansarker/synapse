import { useMutation, useQueryClient } from "@tanstack/react-query"
import { Link, Outlet, createFileRoute, redirect, useNavigate, useRouter, useRouterState } from "@tanstack/react-router"
import { ArrowLeftRight, LayoutDashboard, LogOut, Moon, Sun, Users } from "lucide-react"
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { Separator } from "@/components/ui/separator"
import {
  Sidebar,
  SidebarContent,
  SidebarFooter,
  SidebarGroup,
  SidebarGroupContent,
  SidebarGroupLabel,
  SidebarHeader,
  SidebarInset,
  SidebarMenu,
  SidebarMenuButton,
  SidebarMenuItem,
  SidebarProvider,
  SidebarTrigger,
} from "@/components/ui/sidebar"
import { useTheme } from "@/hooks/use-theme"
import { signOut } from "@/lib/api"
import { parseError } from "@/lib/errors"
import { sessionQuery } from "@/lib/queries"

export const Route = createFileRoute("/_authed")({
  beforeLoad: async ({ context }) => {
    const session = await context.queryClient.ensureQueryData(sessionQuery)
    if (session.problem) throw new Error(`${session.problem.title}: ${session.problem.detail}`)
    if (!session.user) throw redirect({ to: "/login" })
    return { user: session.user, expiresAt: session.expiresAt }
  },
  component: Shell,
  errorComponent: ({ error }) => <ShellProblem error={error} />,
})

const NAV = [
  { to: "/overview", label: "Overview", icon: LayoutDashboard },
  { to: "/customers", label: "Customers", icon: Users },
  { to: "/transactions", label: "Transactions", icon: ArrowLeftRight },
] as const

function Shell() {
  const { user, expiresAt } = Route.useRouteContext()
  const pathname = useRouterState({ select: (state) => state.location.pathname })
  const [theme, toggleTheme] = useTheme()
  const navigate = useNavigate()
  const router = useRouter()
  const queryClient = useQueryClient()

  const mutation = useMutation({
    mutationFn: () => signOut(),
    onSuccess: async () => {
      queryClient.clear()
      await router.invalidate()
      await navigate({ to: "/login", replace: true })
    },
  })

  const title = NAV.find((item) => pathname.startsWith(item.to))?.label ?? "City Bank"

  return (
    <SidebarProvider>
      <Sidebar>
        <SidebarHeader className="px-4 py-5">
          <Link to="/overview" className="flex items-baseline gap-2">
            <span className="text-lg font-semibold tracking-tight">city</span>
            <span className="text-xs text-muted-foreground">Operator console</span>
          </Link>
        </SidebarHeader>
        <SidebarContent>
          <SidebarGroup>
            <SidebarGroupLabel>Bank</SidebarGroupLabel>
            <SidebarGroupContent>
              <SidebarMenu>
                {NAV.map(({ to, label, icon: Icon }) => (
                  <SidebarMenuItem key={to}>
                    <SidebarMenuButton asChild isActive={pathname.startsWith(to)}>
                      <Link to={to}>
                        <Icon /> {label}
                      </Link>
                    </SidebarMenuButton>
                  </SidebarMenuItem>
                ))}
              </SidebarMenu>
            </SidebarGroupContent>
          </SidebarGroup>
        </SidebarContent>
        <SidebarFooter className="gap-3 p-4">
          <div className="space-y-1">
            <p className="truncate text-sm font-medium">{user.username}</p>
            <p className="truncate text-xs text-muted-foreground">
              {user.account?.virtualAddress ?? "No account attached"}
            </p>
            <Badge variant="outline" className="border-transparent bg-ok/10 text-ok">
              Staff account
            </Badge>
          </div>
          {expiresAt && (
            <p className="text-[11px] text-muted-foreground">
              Session ends {new Date(expiresAt).toLocaleTimeString("en-GB", { hour: "2-digit", minute: "2-digit" })}
            </p>
          )}
        </SidebarFooter>
      </Sidebar>

      <SidebarInset>
        <header className="flex h-14 items-center gap-3 border-b bg-card px-4">
          <SidebarTrigger />
          <Separator orientation="vertical" className="h-5" />
          <h1 className="text-base font-semibold">{title}</h1>
          <div className="ml-auto flex items-center gap-1">
            <Badge variant="outline" className="mr-2 hidden border-transparent bg-secondary text-xs text-muted-foreground sm:inline-flex">
              Live API
            </Badge>
            <Button
              variant="ghost"
              size="icon"
              onClick={toggleTheme}
              aria-label={theme === "dark" ? "Switch to light mode" : "Switch to dark mode"}
            >
              {theme === "dark" ? <Sun /> : <Moon />}
            </Button>
            <Button variant="ghost" size="sm" onClick={() => mutation.mutate()} disabled={mutation.isPending}>
              <LogOut /> Sign out
            </Button>
          </div>
        </header>

        <main className="mx-auto w-full max-w-6xl space-y-4 p-4 md:p-6">
          <Outlet />
        </main>
      </SidebarInset>
    </SidebarProvider>
  )
}

function ShellProblem({ error }: { error: unknown }) {
  const { title, detail } = parseError(error)
  const navigate = useNavigate()
  const signOutMutation = useMutation({
    mutationFn: () => signOut(),
    onSuccess: () => navigate({ to: "/login", replace: true }),
  })

  return (
    <div className="grid min-h-dvh place-items-center bg-background p-6">
      <div className="w-full max-w-md space-y-4">
        <Alert variant="destructive" className="bg-card">
          <AlertTitle>{title}</AlertTitle>
          <AlertDescription>{detail}</AlertDescription>
        </Alert>
        <div className="flex gap-2">
          <Button variant="outline" onClick={() => window.location.reload()}>
            Try again
          </Button>
          <Button onClick={() => signOutMutation.mutate()} disabled={signOutMutation.isPending}>
            Sign in again
          </Button>
        </div>
      </div>
    </div>
  )
}
