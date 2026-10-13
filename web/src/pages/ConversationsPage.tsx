import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { listConversations, type Conversation } from "../api"
import { Card } from "../components/ui"

export default function ConversationsPage() {
  const { t, i18n } = useTranslation()
  const [convos, setConvos] = useState<Conversation[]>([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    setLoading(true)
    listConversations()
      .then(setConvos)
      .finally(() => setLoading(false))
  }, [])

  const formatTime = (iso: string | null) => {
    if (!iso) return ""
    return new Date(iso).toLocaleString(i18n.resolvedLanguage || "ru", {
      month: "short",
      day: "numeric",
      hour: "2-digit",
      minute: "2-digit",
    })
  }

  return (
    <div>
      <h1 className="text-2xl font-bold mb-4">{t("chat.title")}</h1>
      {loading ? (
        <p className="text-muted-foreground">{t("common.loading")}</p>
      ) : convos.length === 0 ? (
        <p className="text-muted-foreground">{t("chat.empty")}</p>
      ) : (
        <Card className="p-0 overflow-hidden">
          {convos.map((c, i) => {
            return (
              <Link
                key={c.id}
                to={`/chat/${c.id}`}
                className={`flex items-center gap-3 p-4 hover:bg-muted dark:hover:bg-secondary ${i > 0 ? "border-t border-border" : ""}`}
              >
                {c.other_user.photo_url ? (
                  <img src={c.other_user.photo_url} alt="" className="w-10 h-10 rounded-full object-cover" />
                ) : (
                  <div className="w-10 h-10 rounded-full bg-secondary flex items-center justify-center text-sm font-bold">
                    {(c.other_user.first_name?.[0] || "?").toUpperCase()}
                  </div>
                )}
                <div className="flex-1 min-w-0">
                  <div className="flex justify-between items-baseline">
                    <span className={`font-medium ${c.unread_count > 0 ? "text-foreground" : ""}`}>
                      {c.other_user.full_name || "—"}
                      {c.support && <span className="ml-2 text-xs font-medium text-primary">{t("support.badge")}</span>}
                    </span>
                    <span className="text-xs text-muted-foreground">{formatTime(c.last_message_at)}</span>
                  </div>
                  {c.last_message && (
                    <p className={`text-sm truncate ${c.unread_count > 0 ? "text-foreground font-medium" : "text-muted-foreground"}`}>
                      {c.last_message.body}
                    </p>
                  )}
                </div>
                {c.unread_count > 0 && (
                  <span className="bg-primary text-white text-xs font-semibold rounded-full min-w-5 h-5 px-1.5 flex items-center justify-center">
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
