import { Link, NavLink, Outlet, useLocation, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { useEffect, useState } from "react"
import { CalendarDays, MessageCircle, Plus, Trophy, Users } from "lucide-react"
import { useAuth } from "../auth"
import { listConversations } from "../api"
import type { Locale } from "../api"
import NotificationBell from "./NotificationBell"
import TermsGate from "./TermsGate"
import WriteToDeveloper from "./WriteToDeveloper"
import ChallengeSheet from "./ChallengeSheet"
import Avatar from "./Avatar"
import { useChangelogUnseen } from "../lib/changelog"
import { TELEGRAM } from "../pages/AboutPage"

// The sections carry one set of names in both clients (sections.* in i18n):
// Рейтинг · Кто свободен · Игры · Лига · Чаты · Профиль.
export function Logo() {
  return (
    <span className="heading text-[20px] tracking-tight">
      DUEL<span className="text-hot">.</span>
    </span>
  )
}

export default function Layout() {
  const { t, i18n } = useTranslation()
  const { user, logout } = useAuth()
  const changelogUnseen = useChangelogUnseen()
  const nav = useNavigate()
  const { pathname } = useLocation()
  const [unread, setUnread] = useState(0)
  const [sheet, setSheet] = useState(false)

  // poll unread count every 10s while logged in
  useEffect(() => {
    if (!user) return
    let cancelled = false
    const tick = async () => {
      try {
        const cs = await listConversations()
        if (cancelled) return
        setUnread(cs.reduce((sum, c) => sum + c.unread_count, 0))
      } catch {
        // ignore transient
      }
    }
    tick()
    const h = window.setInterval(tick, 10000)
    return () => {
      cancelled = true
      window.clearInterval(h)
    }
  }, [user])

  const handleLogout = async () => {
    await logout()
    nav("/login")
  }

  // A chat thread is a screen of its own on a phone: its input sits where the
  // tab bar would be.
  const inThread = /^\/chat\/\d+/.test(pathname)

  // The active section reads as a raised surface rather than a slab of brand
  // colour: the accent is reserved for what you should press.
  const linkCls = ({ isActive }: { isActive: boolean }) =>
    `px-3 py-2 rounded-xl text-sm font-medium relative whitespace-nowrap shrink-0 transition-colors ${isActive ? "bg-secondary text-foreground" : "text-muted-foreground hover:text-foreground"}`

  const badge = (n: number) =>
    n > 0 && (
      <span className="absolute -top-1 -right-1 bg-hot text-hot-ink text-[11px] font-bold rounded-full min-w-5 h-5 px-1.5 flex items-center justify-center">
        {n}
      </span>
    )

  const langSelect = (
    <select
      value={i18n.resolvedLanguage}
      aria-label="Language"
      onChange={(e) => i18n.changeLanguage(e.target.value as Locale)}
      className="text-sm bg-transparent border border-input rounded-lg px-2 py-1 outline-none focus-visible:ring-3 focus-visible:ring-ring/50"
    >
      <option value="ru">RU</option>
      <option value="kk">KK</option>
      <option value="en">EN</option>
    </select>
  )

  return (
    <div className="min-h-dvh flex flex-col bg-background text-foreground">
      <header className="sticky top-0 z-40 border-b border-border bg-background">
        <div className="max-w-5xl mx-auto px-4 h-14 flex items-center gap-3">
          <Link to="/" aria-label={t("app_name")} className="shrink-0">
            <Logo />
          </Link>
          {/* From 640px up the sections sit in the header; below, in the tab bar. */}
          <nav className="hidden sm:flex flex-1 gap-1 min-w-0 overflow-x-auto">
            <NavLink to="/leaderboard" className={linkCls}>{t("sections.rating")}</NavLink>
            {user && <NavLink to="/games" className={linkCls}>{t("sections.free")}</NavLink>}
            {user && <NavLink to="/challenges" className={linkCls}>{t("sections.games")}</NavLink>}
            {user && <NavLink to="/league" className={linkCls}>{t("sections.league")}</NavLink>}
            {user && (
              <NavLink to="/chat" className={linkCls}>
                <span>{t("sections.chats")}</span>
                {badge(unread)}
              </NavLink>
            )}
            {user && <NavLink to="/me" className={linkCls}>{t("sections.profile")}</NavLink>}
          </nav>
          <div className="ml-auto flex items-center gap-1 shrink-0">
            {/* On a phone the language lives in the profile, beside sign-out. */}
            <span className={user ? "hidden sm:inline-flex" : "inline-flex"}>{langSelect}</span>
            {user && <NotificationBell />}
            {user && (
              <Link to="/me" aria-label={t("sections.profile")} className="sm:hidden p-1 rounded-full">
                <Avatar user={user} size={32} />
              </Link>
            )}
            {user ? (
              <button onClick={handleLogout} className="hidden sm:inline-flex text-sm px-3 py-1.5 rounded-lg text-muted-foreground hover:text-foreground hover:bg-secondary transition-colors">
                {t("nav.logout")}
              </button>
            ) : (
              <NavLink to="/login" className={linkCls}>{t("nav.login")}</NavLink>
            )}
          </div>
        </div>
      </header>

      <main className={`flex-1 w-full max-w-5xl mx-auto px-4 py-5 sm:py-6 ${user && !inThread ? "pb-28 sm:pb-6" : ""}`}>
        <Outlet />
        <TermsGate />
      </main>

      {/* Signed in, a phone has the tab bar instead: the footer's links are in
          the profile. Signed out, the footer is how the rules and terms are
          reached. */}
      <footer className={`border-t border-border ${user ? "hidden sm:block" : ""}`}>
        <div className="max-w-5xl mx-auto px-4 py-5 flex flex-wrap items-center gap-x-5 gap-y-2 text-sm text-muted-foreground">
          <FooterLinks unseen={changelogUnseen} signedIn={!!user} />
          <a
            href={`https://t.me/${TELEGRAM}`}
            target="_blank"
            rel="noreferrer"
            className="ml-auto hover:text-foreground transition-colors"
          >
            @{TELEGRAM}
          </a>
        </div>
      </footer>

      {user && !inThread && (
        <nav
          aria-label={t("app_name")}
          className="sm:hidden fixed bottom-0 inset-x-0 z-40 bg-tabbar border-t border-border pb-[env(safe-area-inset-bottom)]"
        >
          <div className="grid grid-cols-5 h-16">
            <TabLink to="/leaderboard" icon={<Trophy className="size-[22px]" />} label={t("sections.rating")} />
            <TabLink to="/games" icon={<Users className="size-[22px]" />} label={t("sections.free")} />
            <button
              type="button"
              onClick={() => setSheet(true)}
              className="flex flex-col items-center justify-start gap-1 text-[11px] font-semibold text-foreground"
            >
              <span className="-mt-5 size-[52px] rounded-2xl bg-hot text-hot-ink flex items-center justify-center ring-4 ring-background">
                <Plus className="size-7" strokeWidth={2.5} aria-hidden="true" />
              </span>
              <span className="leading-tight">{t("sections.challenge")}</span>
            </button>
            <TabLink to="/challenges" icon={<CalendarDays className="size-[22px]" />} label={t("sections.games")} />
            <TabLink to="/chat" icon={<MessageCircle className="size-[22px]" />} label={t("sections.chats")} badge={unread} />
          </div>
        </nav>
      )}
      {sheet && <ChallengeSheet onClose={() => setSheet(false)} />}
    </div>
  )
}

function TabLink({ to, icon, label, badge = 0 }: { to: string; icon: React.ReactNode; label: string; badge?: number }) {
  return (
    <NavLink
      to={to}
      className={({ isActive }) =>
        `relative flex flex-col items-center justify-center gap-1 text-[10.5px] tracking-[-0.01em] font-semibold leading-tight text-center ${isActive ? "text-win" : "text-muted-foreground"}`
      }
    >
      <span className="relative">
        {icon}
        {badge > 0 && (
          <span className="absolute -top-1.5 -right-2.5 bg-hot text-hot-ink text-[10px] font-bold rounded-full min-w-4 h-4 px-1 flex items-center justify-center">
            {badge}
          </span>
        )}
      </span>
      <span className="max-w-full whitespace-nowrap">{label}</span>
    </NavLink>
  )
}

// The links the footer carries; the profile repeats them on a phone.
export function FooterLinks({ unseen, signedIn, className = "hover:text-foreground transition-colors" }: { unseen: boolean; signedIn: boolean; className?: string }) {
  const { t } = useTranslation()
  return (
    <>
      <Link to="/about" className={className}>{t("nav.about")}</Link>
      <Link to="/rules" className={className}>{t("nav.rules")}</Link>
      <Link to="/rating" className={className}>{t("rating.title")}</Link>
      <Link to="/faq" className={className}>{t("faq.title")}</Link>
      <Link to="/terms" className={className}>{t("legal.terms")}</Link>
      <Link to="/privacy" className={className}>{t("legal.privacy")}</Link>
      <Link to="/whats-new" className={`${className} relative`}>
        {t("whats_new.title")}
        {unseen && <span className="absolute -top-0.5 -right-2 size-1.5 rounded-full bg-primary" aria-label={t("whats_new.new")} />}
      </Link>
      {signedIn && <WriteToDeveloper className={className} />}
    </>
  )
}
