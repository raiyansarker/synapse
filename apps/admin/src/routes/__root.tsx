/// <reference types="vite/client" />
import type { QueryClient } from "@tanstack/react-query"
import { HeadContent, Link, Outlet, Scripts, createRootRouteWithContext } from "@tanstack/react-router"
import type { ReactNode } from "react"
import { Toaster } from "@/components/ui/sonner"
import { useTheme } from "@/hooks/use-theme"
import appCss from "@/index.css?url"

// Runs before first paint so dark users never see a light flash.
const THEME_SCRIPT = `try{var t=localStorage.getItem("theme");if(t==="dark"||(!t&&matchMedia("(prefers-color-scheme: dark)").matches))document.documentElement.classList.add("dark")}catch(e){}`

export const Route = createRootRouteWithContext<{ queryClient: QueryClient }>()({
  head: () => ({
    meta: [
      { charSet: "utf-8" },
      { name: "viewport", content: "width=device-width, initial-scale=1" },
      { title: "City Bank · Operator console" },
      { name: "description", content: "Customers, transactions and daily figures for City Bank on the Synapse network." },
    ],
    links: [{ rel: "stylesheet", href: appCss }],
    scripts: [{ children: THEME_SCRIPT }],
  }),
  shellComponent: RootDocument,
  component: Root,
  notFoundComponent: () => (
    <div className="grid min-h-dvh place-items-center p-6 text-center text-sm text-muted-foreground">
      <div className="space-y-2">
        <p>That page does not exist.</p>
        <Link to="/overview" className="font-medium text-foreground underline underline-offset-4">
          Back to the overview
        </Link>
      </div>
    </div>
  ),
})

function RootDocument({ children }: { children: ReactNode }) {
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        <HeadContent />
      </head>
      <body>
        {children}
        <Scripts />
      </body>
    </html>
  )
}

function Root() {
  const [theme] = useTheme()
  return (
    <>
      <Outlet />
      <Toaster theme={theme} />
    </>
  )
}
