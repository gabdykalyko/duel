import { useEffect, useRef, useState } from "react"
import { useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import {
  listNotifications,
  markAllNotificationsRead,
  markNotificationRead,
  type Notification,
} from "../api"
import { Bell } from "lucide-react"
import { fmtRating } from "../lib/ntrp"

const POLL_MS = 15000

function textKey(n: Notification): string {
  const { kind, data } = n
  if (kind === "match_reported") return data.you_won ? "notifications.match_reported_won" : "notifications.match_reported_lost"
  if (kind === "match_confirmed") return data.you_won ? "notifications.match_confirmed_won" : "notifications.match_confirmed_lost"
  if (kind === "game_reminder") return `notifications.game_reminder_${data.reminder === "soon" ? "soon" : "day"}`
  if (kind === "milestone") return `notifications.milestone_${data.milestone}`
  if (kind === "ladder_moved") return `notifications.ladder_${data.result}`
  return `notifications.${kind}`
}

// "сб, 18 окт., 19:00" — the game's own time, in the reader's language.
function formatGameTime(iso: string | undefined, lang: string): string {
  if (!iso) return ""
  return new Date(iso).toLocaleString(lang, { weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" })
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

  // The browser already knows how to say "5 min ago" in ru and kk.
  const formatTime = (iso: string) => {
    const lang = i18n.resolvedLanguage || "ru"
    const rtf = new Intl.RelativeTimeFormat(lang, { numeric: "auto", style: "short" })
    const minutes = Math.floor((Date.now() - new Date(iso).getTime()) / 60000)
    if (minutes < 60) return rtf.format(-minutes, "minute")
    const hours = Math.floor(minutes / 60)
    if (hours < 24) return rtf.format(-hours, "hour")
    return new Date(iso).toLocaleDateString(lang)
  }

  return (
    <div ref={ref} className="relative">
      <button
        onClick={() => setOpen(!open)}
        className="p-2 rounded-xl text-sm text-foreground hover:bg-secondary relative"
        aria-label={t("notifications.title")}
      >
        <Bell className="size-5" aria-hidden="true" />
        {unread > 0 && (
          <span className="absolute -top-1 -right-1 bg-hot text-hot-ink text-[11px] font-bold rounded-full min-w-5 h-5 px-1.5 flex items-center justify-center">
            {unread}
          </span>
        )}
      </button>

      {open && (
        <div className="fixed inset-x-2 top-14 sm:absolute sm:inset-x-auto sm:top-auto sm:right-0 sm:mt-2 sm:w-96 bg-card border border-border rounded-2xl shadow-lg overflow-hidden z-50 max-h-[80vh] flex flex-col">
          <div className="px-4 py-3 border-b border-border flex justify-between items-center">
            <span className="font-semibold">{t("notifications.title")}</span>
            {unread > 0 && (
              <button onClick={onMarkAll} className="text-xs text-hot-text hover:underline">
                {t("notifications.mark_all_read")}
              </button>
            )}
          </div>

          <div className="overflow-y-auto flex-1">
            {notifications.length === 0 ? (
              <p className="p-6 text-muted-foreground text-sm text-center">{t("notifications.empty")}</p>
            ) : (
              notifications.map((n) => (
                <button
                  key={n.id}
                  onClick={() => onClickItem(n)}
                  className={`w-full text-left px-4 py-3 hover:bg-secondary border-b border-border last:border-0 ${
                    !n.read_at ? "bg-secondary/60" : ""
                  }`}
                >
                  <p className="text-sm">
                    {n.kind === "announcement" ? n.data.text : t(textKey(n), {
                      actor: n.data.actor_full_name || "?",
                      sport: n.data.sport_name || "—",
                      reported: n.data.reported_name || "?",
                      when: formatGameTime(n.data.scheduled_for, i18n.resolvedLanguage || "ru"),
                      where: n.data.location ? `, ${n.data.location}` : "",
                      season: n.data.season_name || "",
                      division: n.data.division_name || "",
                      opponents: n.data.opponents ?? 0,
                      place: n.data.place ?? "?",
                      players: n.data.players ?? "?",
                      score: n.data.score != null ? fmtRating(n.data.score) : "",
                      gap: n.data.gap != null ? fmtRating(n.data.gap) : "",
                      days: n.data.days ?? "",
                      court_label: n.data.court_label ?? "",
                      matches: n.data.matches ?? "",
                      ladder: n.data.ladder_name ?? "",
                      position: n.data.position ?? "",
                      arena: n.data.arena_name ?? "",
                      court: n.data.court ?? "",
                      points: n.data.points ?? "",
                    })}
                  </p>
                  <p className="text-xs text-muted-foreground mt-1">{formatTime(n.created_at)}</p>
                </button>
              ))
            )}
          </div>
        </div>
      )}
    </div>
  )
}
