import { Link, NavLink, Outlet, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { useEffect, useState } from "react"
import { useAuth } from "../auth"
import { listConversations } from "../api"
import type { Locale } from "../api"
import NotificationBell from "./NotificationBell"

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

  const linkCls = ({ isActive }: { isActive: boolean }) =>
    `px-3 py-2 rounded text-sm relative ${isActive ? "bg-violet-600 text-white" : "text-zinc-700 hover:bg-zinc-100 dark:text-zinc-300 dark:hover:bg-zinc-800"}`

  return (
    <div className="min-h-screen bg-zinc-50 dark:bg-zinc-950 text-zinc-900 dark:text-zinc-100">
      <header className="border-b border-zinc-200 dark:border-zinc-800 bg-white dark:bg-zinc-900">
        <div className="max-w-5xl mx-auto px-4 py-3 flex items-center gap-4">
          <Link to="/" className="font-bold text-lg text-violet-600">
            {t("app_name")}
          </Link>
          <nav className="flex gap-1 flex-1">
            <NavLink to="/leaderboard" className={linkCls}>{t("nav.leaderboard")}</NavLink>
            {user && <NavLink to="/challenges" className={linkCls}>{t("nav.challenges")}</NavLink>}
            {user && (
              <NavLink to="/chat" className={linkCls}>
                <span>{t("chat.title")}</span>
                {unread > 0 && (
                  <span className="absolute -top-1 -right-1 bg-violet-600 text-white text-xs font-semibold rounded-full min-w-5 h-5 px-1.5 flex items-center justify-center">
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
            className="text-sm bg-transparent border border-zinc-300 dark:border-zinc-700 rounded px-2 py-1"
          >
            <option value="ru">RU</option>
            <option value="kk">KK</option>
            <option value="en">EN</option>
          </select>
          {user && <NotificationBell />}
          {user ? (
            <button onClick={handleLogout} className="text-sm px-3 py-1 rounded hover:bg-zinc-100 dark:hover:bg-zinc-800">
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
      <main className="max-w-5xl mx-auto px-4 py-6">
        <Outlet />
      </main>
    </div>
  )
}
