import { useEffect, useRef, useState } from "react"
import type { FormEvent } from "react"
import { Link, useParams } from "react-router-dom"
import { useTranslation } from "react-i18next"
import {
  type ChatMessage,
  type Conversation,
  getConversation,
  listMessages,
  markConversationRead,
  sendMessage,
  unwrapError,
} from "../api"
import { subscribeToConversation } from "../cable"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner } from "../components/ui"

// A message can reach this screen three ways — the POST response, the socket
// and the fallback poll — in any order: the socket's copy often lands before
// the sender's own POST has answered. Every path goes through here, so each
// message shows once.
function mergeMessages(prev: ChatMessage[], incoming: ChatMessage[]): ChatMessage[] {
  const seen = new Set(prev.map((m) => m.id))
  const fresh = incoming.filter((m) => !seen.has(m.id))
  return fresh.length ? [...prev, ...fresh] : prev
}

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
  // Which conversation the socket is confirmed for, rather than a bare flag:
  // opening another chat makes `live` false on its own, so the fallback poll
  // covers the gap before the new subscription is confirmed.
  const [liveFor, setLiveFor] = useState<number | null>(null)
  const live = liveFor === conversationId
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

  // Messages arrive over the socket. The server broadcasts one payload to both
  // people, so whether a message is mine is decided here.
  useEffect(() => {
    if (!user) return
    return subscribeToConversation(conversationId, {
      onConnected: () => setLiveFor(conversationId),
      onDisconnected: () => setLiveFor(null),
      onMessage: (incoming) => {
        setMessages((prev) => mergeMessages(prev, [{ ...incoming, is_mine: incoming.sender_id === user.id }]))
        markConversationRead(conversationId).catch(() => {})
      },
    })
  }, [conversationId, user])

  // The fallback, and the reason the socket is an improvement rather than a
  // risk: behind a proxy that eats WebSockets, or on a dropped connection, the
  // old three-second poll comes back until the socket is live again.
  useEffect(() => {
    if (live) return
    const tick = async () => {
      const lastId = messages[messages.length - 1]?.id
      try {
        const fresh = await listMessages(conversationId, lastId)
        if (fresh.length > 0) {
          setMessages((prev) => mergeMessages(prev, fresh))
          markConversationRead(conversationId).catch(() => {})
        }
      } catch {
        // ignore transient errors
      }
    }
    const handle = window.setInterval(tick, 3000)
    return () => window.clearInterval(handle)
  }, [conversationId, messages, live])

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
      setMessages((prev) => mergeMessages(prev, [msg]))
      setBody("")
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSending(false)
    }
  }

  const formatTime = (iso: string) =>
    new Date(iso).toLocaleTimeString(i18n.resolvedLanguage || "ru", { hour: "2-digit", minute: "2-digit" })

  if (!convo) return <p className="text-muted-foreground">{t("common.loading")}</p>

  const canSend = convo.can_send
  // Nobody has answered yet and you are the one who wrote: one message is all
  // you get until they do.
  const awaitingAnswer = !canSend && convo.status === "requested" && user?.id === convo.requester_id

  return (
    <div className="max-w-2xl mx-auto">
      <Link to="/chat" className="text-sm text-primary hover:underline">← {t("chat.title")}</Link>
      <Card className="mt-3 p-0 overflow-hidden flex flex-col" >
        <div className="px-5 py-3 border-b border-border flex items-center gap-3">
          {convo.other_user.photo_url ? (
            <img src={convo.other_user.photo_url} alt="" className="w-10 h-10 rounded-full object-cover" />
          ) : (
            <div className="w-10 h-10 rounded-full bg-secondary flex items-center justify-center text-sm font-bold">
              {(convo.other_user.first_name?.[0] || "?").toUpperCase()}
            </div>
          )}
          <Link to={`/players/${convo.other_user.id}`} className="font-medium hover:underline">
            {convo.other_user.full_name || "—"}
            {convo.support && <span className="ml-2 text-xs font-medium text-primary">{t("support.badge")}</span>}
          </Link>
        </div>

        <div className="px-5 py-4 flex-1 overflow-y-auto" style={{ minHeight: 400, maxHeight: "60vh" }}>
          {messages.map((m) => (
            <div key={m.id} className={`flex mb-3 ${m.is_mine ? "justify-end" : "justify-start"}`}>
              <div
                className={`max-w-[75%] rounded-2xl px-4 py-2 text-sm whitespace-pre-wrap break-words ${
                  m.is_mine
                    ? "bg-primary text-white rounded-br-sm"
                    : "bg-secondary text-foreground rounded-bl-sm"
                }`}
              >
                {m.body}
                <div className={`text-xs mt-1 ${m.is_mine ? "text-primary-foreground/70" : "text-muted-foreground"}`}>
                  {formatTime(m.created_at)}
                </div>
              </div>
            </div>
          ))}
          <div ref={bottomRef} />
        </div>

        {awaitingAnswer && (
          <div className="px-5 py-3 border-t border-border text-sm text-muted-foreground">
            {t("chat.awaiting_answer")}
          </div>
        )}

        <form onSubmit={onSend} className="px-5 py-3 border-t border-border flex gap-2">
          <input
            type="text"
            value={body}
            onChange={(e) => setBody(e.target.value)}
            placeholder={t("chat.write_placeholder")}
            disabled={!canSend}
            className="flex-1 px-3 py-2 rounded border border-input bg-background focus:outline-none focus-visible:ring-3 focus-visible:ring-ring/50 disabled:bg-secondary dark:disabled:bg-secondary disabled:text-muted-foreground"
            autoFocus={canSend}
          />
          <Button type="submit" disabled={sending || !body.trim() || !canSend}>{t("chat.send")}</Button>
        </form>
        {error && <div className="px-5 pb-3"><ErrorBanner message={error} /></div>}
      </Card>
    </div>
  )
}
