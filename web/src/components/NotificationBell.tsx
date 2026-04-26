import { useEffect, useRef, useState } from "react"
import { useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import {
  listNotifications,
  markAllNotificationsRead,
  markNotificationRead,
  type Notification,
  type NotificationKind,
} from "../api"

const POLL_MS = 15000

function textKey(kind: NotificationKind, you_won?: boolean): string {
  if (kind === "match_reported") return you_won ? "notifications.match_reported_won" : "notifications.match_reported_lost"
  if (kind === "match_confirmed") return you_won ? "notifications.match_confirmed_won" : "notifications.match_confirmed_lost"
  return `notifications.${kind}`
}

export default function NotificationBell() {
  const { t, i18n } = useTranslation()
  const navigate = useNavigate()
  const [notifications, setNotifications] = useState<Notification[]>([])
  const [unread, setUnread] = useState(0)
  const [open, setOpen] = useState(false)
  const ref = useRef<HTMLDivElement>(null)

  const refresh = async () => {
    try {
      const res = await listNotifications()
      setNotifications(res.notifications)
      setUnread(res.unread_count)
    } catch {
      /* transient */
    }
  }

  useEffect(() => {
    refresh()
    const h = window.setInterval(refresh, POLL_MS)
    return () => window.clearInterval(h)
  }, [])

  // close dropdown on outside click
  useEffect(() => {
    if (!open) return
    const onClick = (e: MouseEvent) => {
      if (ref.current && !ref.current.contains(e.target as Node)) setOpen(false)
    }
    window.addEventListener("mousedown", onClick)
    return () => window.removeEventListener("mousedown", onClick)
  }, [open])

  const onClickItem = async (n: Notification) => {
    if (!n.read_at) await markNotificationRead(n.id).catch(() => {})
    setOpen(false)
    if (n.href) navigate(n.href)
    refresh()
  }

  const onMarkAll = async () => {
    await markAllNotificationsRead()
    refresh()
  }

  const formatTime = (iso: string) => {
    const diffMs = Date.now() - new Date(iso).getTime()
    const minutes = Math.floor(diffMs / 60000)
    if (minutes < 1) return t("common.just_now", { defaultValue: "now" })
    if (minutes < 60) return `${minutes}m`
    const hours = Math.floor(minutes / 60)
    if (hours < 24) return `${hours}h`
    return new Date(iso).toLocaleDateString(i18n.resolvedLanguage || "ru")
  }

  return (
    <div ref={ref} className="relative">
      <button
        onClick={() => setOpen(!open)}
        className="px-3 py-2 rounded text-sm text-zinc-700 hover:bg-zinc-100 dark:text-zinc-300 dark:hover:bg-zinc-800 relative"
        aria-label={t("notifications.title")}
      >
        <span className="text-lg">🔔</span>
        {unread > 0 && (
          <span className="absolute -top-1 -right-1 bg-red-500 text-white text-xs font-semibold rounded-full min-w-5 h-5 px-1.5 flex items-center justify-center">
            {unread}
          </span>
        )}
      </button>

      {open && (
        <div className="absolute right-0 mt-2 w-96 bg-white dark:bg-zinc-900 border border-zinc-200 dark:border-zinc-800 rounded-lg shadow-xl overflow-hidden z-50 max-h-[80vh] flex flex-col">
          <div className="px-4 py-3 border-b border-zinc-200 dark:border-zinc-800 flex justify-between items-center">
            <span className="font-semibold">{t("notifications.title")}</span>
            {unread > 0 && (
              <button onClick={onMarkAll} className="text-xs text-violet-600 hover:underline">
                {t("notifications.mark_all_read")}
              </button>
            )}
          </div>

          <div className="overflow-y-auto flex-1">
            {notifications.length === 0 ? (
              <p className="p-6 text-zinc-500 text-sm text-center">{t("notifications.empty")}</p>
            ) : (
              notifications.map((n) => (
                <button
                  key={n.id}
                  onClick={() => onClickItem(n)}
                  className={`w-full text-left px-4 py-3 hover:bg-zinc-50 dark:hover:bg-zinc-800 border-b border-zinc-100 dark:border-zinc-800 last:border-0 ${
                    !n.read_at ? "bg-violet-50/50 dark:bg-violet-950/20" : ""
                  }`}
                >
                  <p className="text-sm">
                    {t(textKey(n.kind, n.data.you_won), {
                      actor: n.data.actor_full_name || "?",
                      sport: n.data.sport_name || "—",
                    })}
                  </p>
                  <p className="text-xs text-zinc-500 mt-1">{formatTime(n.created_at)}</p>
                </button>
              ))
            )}
          </div>
        </div>
      )}
    </div>
  )
}
