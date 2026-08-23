import { useEffect, useRef, useState } from "react"
import type { FormEvent } from "react"
import { Link, useParams } from "react-router-dom"
import { useTranslation } from "react-i18next"
import {
  acceptConversation,
  type ChatMessage,
  type Conversation,
  declineConversation,
  getConversation,
  listMessages,
  markConversationRead,
  sendMessage,
  unwrapError,
} from "../api"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner } from "../components/ui"

export default function ChatPage() {
  const { id } = useParams()
  const conversationId = Number(id)
  const { t, i18n } = useTranslation()
  const { user } = useAuth()
  const [convo, setConvo] = useState<Conversation | null>(null)
  const [messages, setMessages] = useState<ChatMessage[]>([])
  const [body, setBody] = useState("")
  const [error, setError] = useState<string | null>(null)
  const [sending, setSending] = useState(false)
  const bottomRef = useRef<HTMLDivElement>(null)

  // initial load: conversation + messages, then mark read
  useEffect(() => {
    let cancelled = false
    Promise.all([getConversation(conversationId), listMessages(conversationId)]).then(([c, m]) => {
      if (cancelled) return
      setConvo(c)
      setMessages(m)
      markConversationRead(conversationId).catch(() => {})
    })
    return () => {
      cancelled = true
    }
  }, [conversationId])

  // poll for new messages every 3s using after_id
  useEffect(() => {
    const tick = async () => {
      const lastId = messages[messages.length - 1]?.id
      try {
        const fresh = await listMessages(conversationId, lastId)
        if (fresh.length > 0) {
          setMessages((prev) => [...prev, ...fresh])
          markConversationRead(conversationId).catch(() => {})
        }
      } catch {
        // ignore transient errors
      }
    }
    const handle = window.setInterval(tick, 3000)
    return () => window.clearInterval(handle)
  }, [conversationId, messages])

  // auto-scroll to bottom on new messages
  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: "smooth" })
  }, [messages.length])

  const onSend = async (e: FormEvent) => {
    e.preventDefault()
    const trimmed = body.trim()
    if (!trimmed) return
    setSending(true)
    setError(null)
    try {
      const msg = await sendMessage(conversationId, trimmed)
      setMessages((prev) => [...prev, msg])
      setBody("")
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSending(false)
    }
  }

  const formatTime = (iso: string) =>
    new Date(iso).toLocaleTimeString(i18n.resolvedLanguage || "ru", { hour: "2-digit", minute: "2-digit" })

  if (!convo) return <p className="text-zinc-500">{t("common.loading")}</p>

  const isPending = convo.status === "requested"
  const isRecipient = user?.id !== convo.requester_id
  const canSend = convo.can_send

  const onAccept = async () => {
    const c = await acceptConversation(conversationId)
    setConvo(c)
  }
  const onDecline = async () => {
    const c = await declineConversation(conversationId)
    setConvo(c)
  }

  return (
    <div className="max-w-2xl mx-auto">
      <Link to="/chat" className="text-sm text-violet-600 hover:underline">← {t("chat.title")}</Link>
      <Card className="mt-3 p-0 overflow-hidden flex flex-col" >
        <div className="px-5 py-3 border-b border-zinc-200 dark:border-zinc-800 flex items-center gap-3">
          {convo.other_user.photo_url ? (
            <img src={convo.other_user.photo_url} alt="" className="w-10 h-10 rounded-full object-cover" />
          ) : (
            <div className="w-10 h-10 rounded-full bg-zinc-200 dark:bg-zinc-800 flex items-center justify-center text-sm font-bold">
              {(convo.other_user.first_name?.[0] || "?").toUpperCase()}
            </div>
          )}
          <Link to={`/players/${convo.other_user.id}`} className="font-medium hover:underline">
            {convo.other_user.full_name || "—"}
          </Link>
        </div>

        <div className="px-5 py-4 flex-1 overflow-y-auto" style={{ minHeight: 400, maxHeight: "60vh" }}>
          {messages.map((m) => (
            <div key={m.id} className={`flex mb-3 ${m.is_mine ? "justify-end" : "justify-start"}`}>
              <div
                className={`max-w-[75%] rounded-2xl px-4 py-2 text-sm whitespace-pre-wrap break-words ${
                  m.is_mine
                    ? "bg-violet-600 text-white rounded-br-sm"
                    : "bg-zinc-100 dark:bg-zinc-800 text-zinc-900 dark:text-zinc-100 rounded-bl-sm"
                }`}
              >
                {m.body}
                <div className={`text-xs mt-1 ${m.is_mine ? "text-violet-200" : "text-zinc-500"}`}>
                  {formatTime(m.created_at)}
                </div>
              </div>
            </div>
          ))}
          <div ref={bottomRef} />
        </div>

        {isPending && isRecipient ? (
          <div className="px-5 py-4 border-t border-zinc-200 dark:border-zinc-800 bg-violet-50 dark:bg-violet-950/30">
            <p className="text-sm mb-3">
              <strong>{convo.other_user.full_name || "—"}</strong> {t("chat.request_received")}
            </p>
            <div className="flex gap-2">
              <Button onClick={onAccept}>{t("chat.accept")}</Button>
              <Button variant="ghost" onClick={onDecline}>{t("chat.decline")}</Button>
            </div>
          </div>
        ) : isPending ? (
          <div className="px-5 py-3 border-t border-zinc-200 dark:border-zinc-800 text-sm text-zinc-500 italic">
            {t("chat.request_pending")}
          </div>
        ) : null}

        <form onSubmit={onSend} className="px-5 py-3 border-t border-zinc-200 dark:border-zinc-800 flex gap-2">
          <input
            type="text"
            value={body}
            onChange={(e) => setBody(e.target.value)}
            placeholder={t("chat.write_placeholder")}
            disabled={!canSend}
            className="flex-1 px-3 py-2 rounded border border-zinc-300 dark:border-zinc-700 bg-white dark:bg-zinc-900 focus:outline-none focus:ring-2 focus:ring-violet-500 disabled:bg-zinc-100 dark:disabled:bg-zinc-800 disabled:text-zinc-400"
            autoFocus={canSend}
          />
          <Button type="submit" disabled={sending || !body.trim() || !canSend}>{t("chat.send")}</Button>
        </form>
        {error && <div className="px-5 pb-3"><ErrorBanner message={error} /></div>}
      </Card>
    </div>
  )
}
