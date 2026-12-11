import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import {
  Outlet,
  Link,
  createRootRouteWithContext,
  useRouter,
  useRouterState,
  HeadContent,
  Scripts,
} from "@tanstack/react-router";
import { useEffect, type ReactNode } from "react";

import appCss from "../styles.css?url";
import { SiteHeader } from "../components/site/SiteHeader";
import { SiteFooter } from "../components/site/SiteFooter";

import { WhatsAppFloat } from "../components/site/WhatsAppFloat";
import { StickyMobileCTA } from "../components/site/StickyMobileCTA";
import { BackToTop } from "../components/site/BackToTop";
import { InstallPWA } from "../components/site/InstallPWA";
import { Toaster } from "@/components/ui/sonner";
import { supabase } from "@/integrations/supabase/client";
import { ThemeProvider, themeBootScript } from "@/lib/theme";
import { ThemeToggle } from "@/components/ui/theme-toggle";


function NotFoundComponent() {
  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-4">
      <div className="max-w-md text-center">
        <h1 className="text-7xl font-bold text-foreground">404</h1>
        <h2 className="mt-4 text-xl font-semibold text-foreground">Page not found</h2>
        <p className="mt-2 text-sm text-muted-foreground">
          The page you're looking for doesn't exist or has been moved.
        </p>
        <div className="mt-6">
          <Link
            to="/"
            className="inline-flex items-center justify-center rounded-md bg-primary px-4 py-2 text-sm font-medium text-primary-foreground transition-colors hover:bg-primary/90"
          >
            Go home
          </Link>
        </div>
      </div>
    </div>
  );
}

function ErrorComponent({ error, reset }: { error: unknown; reset: () => void }) {
  console.error(error);
  const router = useRouter();

  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-4">
      <div className="max-w-md text-center">
        <h1 className="text-xl font-semibold tracking-tight text-foreground">
          This page didn't load
        </h1>
        <p className="mt-2 text-sm text-muted-foreground">
          Something went wrong on our end. You can try refreshing or head back home.
        </p>
        <div className="mt-6 flex flex-wrap justify-center gap-2">
          <button
            onClick={() => {
              router.invalidate();
              reset();
            }}
            className="inline-flex items-center justify-center rounded-md bg-primary px-4 py-2 text-sm font-medium text-primary-foreground transition-colors hover:bg-primary/90"
          >
            Try again
          </button>
          <a
            href="/"
            className="inline-flex items-center justify-center rounded-md border border-input bg-background px-4 py-2 text-sm font-medium text-foreground transition-colors hover:bg-accent"
          >
            Go home
          </a>
        </div>
      </div>
    </div>
  );
}

export const Route = createRootRouteWithContext<{ queryClient: QueryClient }>()({
  head: () => ({
    meta: [
      { charSet: "utf-8" },
      { name: "viewport", content: "width=device-width, initial-scale=1, viewport-fit=cover" },
      { name: "theme-color", content: "#0B132B" },
      { name: "apple-mobile-web-app-capable", content: "yes" },
      { name: "apple-mobile-web-app-status-bar-style", content: "black-translucent" },
      { name: "apple-mobile-web-app-title", content: "FCIA Academy" },
      { name: "mobile-web-app-capable", content: "yes" },
      { name: "application-name", content: "FCIA Academy" },
      { title: "FCIA Academy — Cursos e Treinamentos com Certificação" },
      { name: "description", content: "Plataforma FCIA Academy: cursos e treinamentos aplicados com certificação digital reconhecida." },
      { name: "author", content: "FCIA Academy" },
      { property: "og:title", content: "FCIA Academy — Cursos e Treinamentos com Certificação" },
      { property: "og:description", content: "Plataforma FCIA Academy: cursos e treinamentos aplicados com certificação digital reconhecida." },
      { property: "og:type", content: "website" },
      { property: "og:site_name", content: "FCIA Academy" },
      { name: "twitter:card", content: "summary_large_image" },
      { name: "twitter:title", content: "FCIA Academy — Cursos e Treinamentos com Certificação" },
      { name: "twitter:description", content: "Plataforma FCIA Academy: cursos e treinamentos aplicados com certificação digital reconhecida." },
    ],
    links: [
      { rel: "stylesheet", href: appCss },
      { rel: "manifest", href: "/manifest.webmanifest" },
      { rel: "icon", type: "image/png", href: "/favicon.png" },
      { rel: "apple-touch-icon", href: "/apple-touch-icon.png" },
      {
        rel: "preload",
        as: "image",
        href: "/assets/fcia-logo-full.webp",
        type: "image/webp",
        fetchPriority: "high",
      },
      { rel: "preconnect", href: "https://fonts.googleapis.com" },
      { rel: "preconnect", href: "https://fonts.gstatic.com", crossOrigin: "anonymous" },
      {
        rel: "stylesheet",
        href: "https://fonts.googleapis.com/css2?family=Inter:wght@400;600;700&family=Space+Grotesk:wght@600;700&display=swap",
      },
    ],
  }),
  shellComponent: RootShell,
  component: RootComponent,
  notFoundComponent: NotFoundComponent,
  errorComponent: ErrorComponent,
});

function RootShell({ children }: { children: ReactNode }) {
  return (
    <html lang="pt-BR" className="dark">
      <head>
        <HeadContent />
        <script dangerouslySetInnerHTML={{ __html: themeBootScript }} />
      </head>
      <body>
        {children}
        <Scripts />
      </body>
    </html>
  );
}

const HIDE_CHROME_PREFIXES = [
  "/login",
  "/register",
  "/forgot-password",
  "/reset-password",
  "/dashboard",
  "/profile",
  "/admin",
  "/evolucao",
  "/settings",
  "/quiz",
  "/curso/",
  "/certificados",
  "/ebook-ia-sem-complicacao",
];
const HIDE_STICKY_PREFIXES = ["/login", "/register", "/forgot-password", "/reset-password", "/dashboard", "/profile", "/admin", "/settings", "/quiz", "/certificados", "/ebook-ia-sem-complicacao"];

function RootComponent() {
  const { queryClient } = Route.useRouteContext();
  const router = useRouter();
  const pathname = useRouterState({ select: (s) => s.location.pathname });
  const hideChrome = HIDE_CHROME_PREFIXES.some((p) => pathname === p || pathname.startsWith(p));
  const hideStickyCTA = HIDE_STICKY_PREFIXES.some((p) => pathname.startsWith(p));


  useEffect(() => {
    const { data: sub } = supabase.auth.onAuthStateChange((event) => {
      if (event !== "SIGNED_IN" && event !== "SIGNED_OUT" && event !== "USER_UPDATED") return;
      router.invalidate();
      if (event !== "SIGNED_OUT") queryClient.invalidateQueries();
    });
    return () => sub.subscription.unsubscribe();
  }, [router, queryClient]);

  const canGoBack = pathname !== "/";

  return (
    <QueryClientProvider client={queryClient}>
      <ThemeProvider>
        <div className="flex min-h-screen flex-col bg-background text-foreground">
          {!hideChrome && <SiteHeader />}
          {!hideChrome && canGoBack && (
            <div className="sticky top-0 z-40 border-b border-border/50 bg-background/80 backdrop-blur supports-[backdrop-filter]:bg-background/60">
              <div className="mx-auto flex max-w-7xl items-center justify-between px-4 py-2">
                <button
                  type="button"
                  onClick={() => {
                    if (typeof window !== "undefined" && window.history.length > 1) {
                      router.history.back();
                    } else {
                      router.navigate({ to: "/" });
                    }
                  }}
                  aria-label="Voltar"
                  className="inline-flex items-center gap-1.5 rounded-md px-2 py-1 text-sm text-muted-foreground hover:bg-accent hover:text-foreground"
                >
                  <svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d="m15 18-6-6 6-6"/></svg>
                  Voltar
                </button>
                <ThemeToggle />
              </div>
            </div>
          )}
          <main className="flex-1">
            <Outlet />
          </main>
          {!hideChrome && <SiteFooter />}
          {!hideStickyCTA && <StickyMobileCTA />}
        </div>
        {!hideChrome && <WhatsAppFloat />}
        {!hideChrome && <BackToTop />}
        <InstallPWA />

        <Toaster />
      </ThemeProvider>
    </QueryClientProvider>
  );
}


