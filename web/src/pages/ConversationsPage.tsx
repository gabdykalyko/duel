import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import Avatar from "../components/Avatar"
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
      <h1 className="heading text-[26px] mb-4">{t("sections.chats")}</h1>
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
                className={`flex items-center gap-3 p-4 hover:bg-secondary ${i > 0 ? "border-t border-border" : ""}`}
              >
                <Avatar user={c.other_user} size={44} />
                <div className="flex-1 min-w-0">
                  <div className="flex justify-between items-baseline gap-2">
                    <span className={`font-semibold min-w-0 truncate ${c.unread_count > 0 ? "text-foreground" : ""}`}>
                      {c.other_user.full_name || "—"}
                      {c.support && <span className="ml-2 text-xs font-medium text-hot-text">{t("support.badge")}</span>}
                    </span>
                    <span className="text-xs text-muted-foreground shrink-0">{formatTime(c.last_message_at)}</span>
                  </div>
                  {c.last_message && (
                    <p className={`text-sm truncate ${c.unread_count > 0 ? "text-foreground font-medium" : "text-muted-foreground"}`}>
                      {c.last_message.body}
                    </p>
                  )}
                </div>
                {c.unread_count > 0 && (
                  <span className="bg-hot text-hot-ink text-xs font-bold rounded-full min-w-5 h-5 px-1.5 flex items-center justify-center">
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
