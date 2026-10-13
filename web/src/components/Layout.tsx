import { Link, NavLink, Outlet, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { useEffect, useState } from "react"
import { useAuth } from "../auth"
import { listConversations } from "../api"
import type { Locale } from "../api"
import NotificationBell from "./NotificationBell"
import { TELEGRAM } from "../pages/AboutPage"

export default function Layout() {
  const { t, i18n } = useTranslation()
  const { user, logout } = useAuth()
  const nav = useNavigate()
  const [unread, setUnread] = useState(0)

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

  // The active tab reads as a raised surface rather than a slab of brand colour:
  // the accent is reserved for what you should press, not for where you are.
  const linkCls = ({ isActive }: { isActive: boolean }) =>
    `px-3 py-2 rounded-lg text-sm relative transition-colors ${isActive ? "bg-secondary text-secondary-foreground font-medium" : "text-muted-foreground hover:text-foreground"}`

  return (
    <div className="min-h-screen flex flex-col bg-background text-foreground">
      <header className="border-b border-border bg-background">
        <div className="max-w-5xl mx-auto px-4 py-3 flex items-center gap-4">
          <Link to="/" className="flex items-center gap-2 font-semibold text-base tracking-tight">
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" className="text-primary" aria-hidden="true">
              <path d="M4 20L20 4M9 4h11v11" />
            </svg>
            {t("app_name")}
          </Link>
          <nav className="flex gap-1 flex-1">
            <NavLink to="/leaderboard" className={linkCls}>{t("nav.leaderboard")}</NavLink>
            {user && <NavLink to="/games" className={linkCls}>{t("nav.games")}</NavLink>}
            {user && <NavLink to="/challenges" className={linkCls}>{t("nav.challenges")}</NavLink>}
            {user && (
              <NavLink to="/chat" className={linkCls}>
                <span>{t("chat.title")}</span>
                {unread > 0 && (
                  <span className="absolute -top-1 -right-1 bg-primary text-primary-foreground text-xs font-semibold rounded-full min-w-5 h-5 px-1.5 flex items-center justify-center">
                    {unread}
                  </span>
                )}
              </NavLink>
            )}
            {user && <NavLink to="/me" className={linkCls}>{t("nav.me")}</NavLink>}
          </nav>
          <select
            value={i18n.resolvedLanguage}
            onChange={(e) => i18n.changeLanguage(e.target.value as Locale)}
            className="text-sm bg-transparent border border-input rounded-lg px-2 py-1 outline-none focus-visible:ring-3 focus-visible:ring-ring/50"
          >
            <option value="ru">RU</option>
            <option value="kk">KK</option>
            <option value="en">EN</option>
          </select>
          {user && <NotificationBell />}
          {user ? (
            <button onClick={handleLogout} className="text-sm px-3 py-1.5 rounded-lg text-muted-foreground hover:text-foreground hover:bg-secondary transition-colors">
              {t("nav.logout")}
            </button>
          ) : (
            <div className="flex gap-1">
              <NavLink to="/login" className={linkCls}>{t("nav.login")}</NavLink>
              <NavLink to="/signup" className={linkCls}>{t("nav.signup")}</NavLink>
            </div>
          )}
        </div>
      </header>
      <main className="flex-1 w-full max-w-5xl mx-auto px-4 py-6">
        <Outlet />
      </main>

      <footer className="border-t border-border">
        <div className="max-w-5xl mx-auto px-4 py-5 flex flex-wrap items-center gap-x-5 gap-y-2 text-sm text-muted-foreground">
          <Link to="/about" className="hover:text-foreground transition-colors">{t("nav.about")}</Link>
          <Link to="/rules" className="hover:text-foreground transition-colors">{t("nav.rules")}</Link>
          <Link to="/rating" className="hover:text-foreground transition-colors">{t("rating.title")}</Link>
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
    </div>
  )
}
