import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { listConversations, type Conversation } from "../api"
import { useAuth } from "../auth"
import { Card } from "../components/ui"

type Tab = "accepted" | "requested"

export default function ConversationsPage() {
  const { t, i18n } = useTranslation()
  const { user } = useAuth()
  const [tab, setTab] = useState<Tab>("accepted")
  const [convos, setConvos] = useState<Conversation[]>([])
  const [requestCount, setRequestCount] = useState(0)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    setLoading(true)
    listConversations(tab)
      .then(setConvos)
      .finally(() => setLoading(false))
  }, [tab])

  // also fetch request count for tab badge
  useEffect(() => {
    listConversations("requested").then((cs) => {
      // only count requests where the current user is the recipient (i.e. not the requester)
      setRequestCount(cs.filter((c) => c.requester_id !== user?.id).length)
    })
  }, [user, tab])

  const formatTime = (iso: string | null) => {
    if (!iso) return ""
    return new Date(iso).toLocaleString(i18n.resolvedLanguage || "ru", {
      month: "short",
      day: "numeric",
      hour: "2-digit",
      minute: "2-digit",
    })
  }

  const tabBtn = (key: Tab, label: string, badge?: number) => (
    <button
      onClick={() => setTab(key)}
      className={`relative px-3 py-1.5 rounded text-sm font-medium ${
        tab === key
          ? "bg-violet-600 text-white"
          : "bg-zinc-100 dark:bg-zinc-800 text-zinc-700 dark:text-zinc-300"
      }`}
    >
      {label}
      {badge && badge > 0 && (
        <span className="ml-1.5 inline-flex items-center justify-center bg-red-500 text-white text-xs rounded-full min-w-5 h-5 px-1.5">
          {badge}
        </span>
      )}
    </button>
  )

  return (
    <div>
      <h1 className="text-2xl font-bold mb-4">{t("chat.title")}</h1>
      <div className="flex gap-1 mb-4">
        {tabBtn("accepted", t("chat.accepted"))}
        {tabBtn("requested", t("chat.requests"), requestCount)}
      </div>

      {loading ? (
        <p className="text-zinc-500">{t("common.loading")}</p>
      ) : convos.length === 0 ? (
        <p className="text-zinc-500">{tab === "requested" ? t("chat.empty_requests") : t("chat.empty")}</p>
      ) : (
        <Card className="p-0 overflow-hidden">
          {convos.map((c, i) => {
            const isPending = c.status === "requested"
            const youSent = isPending && c.requester_id === user?.id
            return (
              <Link
                key={c.id}
                to={`/chat/${c.id}`}
                className={`flex items-center gap-3 p-4 hover:bg-zinc-50 dark:hover:bg-zinc-800 ${i > 0 ? "border-t border-zinc-100 dark:border-zinc-800" : ""}`}
              >
                {c.other_user.photo_url ? (
                  <img src={c.other_user.photo_url} alt="" className="w-10 h-10 rounded-full object-cover" />
                ) : (
                  <div className="w-10 h-10 rounded-full bg-zinc-200 dark:bg-zinc-800 flex items-center justify-center text-sm font-bold">
                    {(c.other_user.first_name?.[0] || "?").toUpperCase()}
                  </div>
                )}
                <div className="flex-1 min-w-0">
                  <div className="flex justify-between items-baseline">
                    <span className={`font-medium ${c.unread_count > 0 ? "text-zinc-900 dark:text-zinc-100" : ""}`}>
                      {c.other_user.full_name || "—"}
                    </span>
                    <span className="text-xs text-zinc-500">{formatTime(c.last_message_at)}</span>
                  </div>
                  {isPending ? (
                    <p className="text-sm text-violet-600 italic">
                      {youSent ? t("chat.request_sent") : `${t("chat.request_received")}…`}
                    </p>
                  ) : (
                    c.last_message && (
                      <p className={`text-sm truncate ${c.unread_count > 0 ? "text-zinc-900 dark:text-zinc-100 font-medium" : "text-zinc-500"}`}>
                        {c.last_message.body}
                      </p>
                    )
                  )}
                </div>
                {c.unread_count > 0 && (
                  <span className="bg-violet-600 text-white text-xs font-semibold rounded-full min-w-5 h-5 px-1.5 flex items-center justify-center">
                    {c.unread_count}
                  </span>
                )}
              </Link>
            )
          })}
        </Card>
      )}
    </div>
  )
}
