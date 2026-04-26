import { Link, NavLink, Outlet, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { useAuth } from "../auth"
import type { Locale } from "../api"

export default function Layout() {
  const { t, i18n } = useTranslation()
  const { user, logout } = useAuth()
  const nav = useNavigate()

  const handleLogout = async () => {
    await logout()
    nav("/login")
  }

  const changeLang = (lng: Locale) => {
    i18n.changeLanguage(lng)
  }

  const linkCls = ({ isActive }: { isActive: boolean }) =>
    `px-3 py-2 rounded text-sm ${isActive ? "bg-violet-600 text-white" : "text-zinc-700 hover:bg-zinc-100 dark:text-zinc-300 dark:hover:bg-zinc-800"}`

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
            {user && <NavLink to="/me" className={linkCls}>{t("nav.me")}</NavLink>}
          </nav>
          <select
            value={i18n.resolvedLanguage}
            onChange={(e) => changeLang(e.target.value as Locale)}
            className="text-sm bg-transparent border border-zinc-300 dark:border-zinc-700 rounded px-2 py-1"
          >
            <option value="ru">RU</option>
            <option value="kk">KK</option>
            <option value="en">EN</option>
          </select>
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
