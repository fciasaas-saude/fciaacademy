import { Link } from "@tanstack/react-router";
import { ArrowUpRight, LayoutDashboard } from "lucide-react";
import { Logo } from "@/components/site/Logo";
import { useAuth } from "@/lib/use-auth";
import { ThemeToggle } from "@/components/ui/theme-toggle";

const nav = [
  { to: "/cursos", label: "Cursos" },
] as const;


export function SiteHeader() {
  const { user, loading } = useAuth();
  const isAuthed = Boolean(user);

  return (
    <header
      className="mode-ribbon sticky top-0 z-50"
      style={{ ["--mode-tone" as string]: "var(--mode-public)" }}
      data-mode="public"
    >
      <div className="glass-navbar absolute inset-0 -z-10" />
      <div className="absolute inset-x-0 bottom-0 -z-10 h-px bg-gradient-to-r from-transparent via-primary/40 to-transparent" />

      <div className="mx-auto grid h-16 max-w-7xl grid-cols-[1fr_auto_1fr] items-center gap-3 px-4 sm:gap-6 sm:px-6">
        <Link to="/" className="group flex items-center gap-2.5 justify-self-start">
          <Logo size={36} priority />
          <span className="mode-chip hidden sm:inline-flex">Vitrine</span>
        </Link>

        <nav className="hidden items-center gap-1 rounded-full border border-white/10 bg-white/5 px-1.5 py-1 backdrop-blur md:flex">
          {nav.map((item) => (
            <Link
              key={item.to}
              to={item.to}
              className="rounded-full px-4 py-1.5 text-[13.5px] font-medium text-muted-foreground transition-all hover:text-foreground"
              activeProps={{
                className:
                  "text-foreground bg-white/8 ring-1 ring-inset ring-primary/30",
              }}
            >
              {item.label}
            </Link>
          ))}
        </nav>

        <div className="flex items-center gap-2 justify-self-end">
          <ThemeToggle />
          {loading ? null : isAuthed ? (
            <Link
              to="/dashboard"
              className="group relative inline-flex items-center gap-1.5 whitespace-nowrap shrink-0 rounded-full bg-gradient-to-r from-primary to-accent px-3 py-1.5 text-xs font-semibold text-primary-foreground ring-glow transition-all hover:-translate-y-0.5 sm:px-4 sm:py-2 sm:text-sm"
            >
              <LayoutDashboard className="h-3.5 w-3.5 shrink-0" />
              Meu painel
            </Link>
          ) : (
            <>
              <Link
                to="/login"
                className="hidden rounded-full px-3 py-2 text-[13.5px] font-medium text-muted-foreground transition-colors hover:text-foreground sm:inline-flex"
              >
                Entrar
              </Link>
              <Link
                to="/register"
                className="group relative inline-flex items-center gap-1.5 whitespace-nowrap shrink-0 rounded-full bg-gradient-to-r from-primary to-accent px-3 py-1.5 text-xs font-semibold text-primary-foreground ring-glow transition-all hover:-translate-y-0.5 sm:px-4 sm:py-2 sm:text-sm"
              >
                Criar conta
                <ArrowUpRight className="h-3.5 w-3.5 shrink-0 transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5" />
              </Link>
            </>
          )}
        </div>
      </div>
    </header>
  );
}
