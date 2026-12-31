import { useEffect, useRef, useState } from "react"
import { ActivityIndicator, FlatList, KeyboardAvoidingView, Platform, StyleSheet, View } from "react-native"
import { Pressable } from "../../components/Pressable"
import { Text, TextInput } from "../../components/Text"
import { Stack, useLocalSearchParams } from "expo-router"
import { useHeaderHeight } from "expo-router/react-navigation"
import { useTranslation } from "react-i18next"
import {
  type ChatMessage,
  type Conversation,
  getConversation,
  listMessages,
  markRead,
  sendMessage,
  unwrapError,
} from "../../lib/api"
import { subscribeToConversation } from "../../lib/cable"
import OfflineBanner from "../../components/OfflineBanner"
import { cacheEpoch, readCache, writeCache } from "../../lib/offline"
import { useAuth } from "../../lib/auth"
import { usePalette, useStyles, type Palette } from "../../lib/theme"

// A message can reach this screen three ways — the POST response, the socket
// and the fallback poll — in any order: the socket's copy often lands before
// the sender's own POST has answered. Every path goes through here, so each
// message shows once.
function mergeMessages(prev: ChatMessage[], incoming: ChatMessage[]): ChatMessage[] {
  const seen = new Set(prev.map((m) => m.id))
  const fresh = incoming.filter((m) => !seen.has(m.id))
  return fresh.length ? [...prev, ...fresh] : prev
}

export default function ChatThread() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { id } = useLocalSearchParams<{ id: string }>()
  const conversationId = Number(id)
  const { t } = useTranslation()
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
  const listRef = useRef<FlatList<ChatMessage>>(null)
  const headerHeight = useHeaderHeight()

  // Bumped by "retry" in the offline banner.
  const [attempt, setAttempt] = useState(0)

  useEffect(() => {
    let cancelled = false
    const asked = cacheEpoch()
    // What was read here before, until the server answers (or instead).
    const kept = readCache<{ convo: Conversation; messages: ChatMessage[] }>(`chat-${conversationId}`)
    Promise.resolve().then(() => {
      if (cancelled || !kept) return
      setConvo((current) => current ?? kept.convo)
      setMessages((current) => (current.length ? current : kept.messages))
    })
    Promise.all([getConversation(conversationId), listMessages(conversationId)]).then(([c, m]) => {
      if (cancelled) return
      setConvo(c)
      setMessages(m)
      writeCache(`chat-${conversationId}`, { convo: c, messages: m }, asked)
      markRead(conversationId).catch(() => {})
    }).catch(() => {})
    return () => { cancelled = true }
  }, [conversationId, attempt])

  // Messages arrive over the socket. The server broadcasts one payload to both
  // people, so whether a message is mine is decided here.
  useEffect(() => {
    if (!user) return
    return subscribeToConversation(conversationId, {
      onConnected: () => setLiveFor(conversationId),
      onDisconnected: () => setLiveFor(null),
      onMessage: (incoming) => {
        setMessages((prev) => mergeMessages(prev, [{ ...incoming, is_mine: incoming.sender_id === user.id }]))
        markRead(conversationId).catch(() => {})
      },
    })
  }, [conversationId, user])

  // The fallback, and the reason the socket is an improvement rather than a
  // risk: on a tunnel that eats WebSockets, or a dropped connection, the old
  // three-second poll comes back until the socket is live again.
  useEffect(() => {
    if (live) return
    const tick = async () => {
      const lastId = messages[messages.length - 1]?.id
      try {
        const fresh = await listMessages(conversationId, lastId)
        if (fresh.length > 0) {
          setMessages((prev) => mergeMessages(prev, fresh))
          markRead(conversationId).catch(() => {})
        }
      } catch { /* transient */ }
    }
    const h = setInterval(tick, 3000)
    return () => clearInterval(h)
  }, [conversationId, messages, live])

  if (!convo) {
    // Never read here and no connection: say that rather than spin in silence.
    return (
      <View style={{ flex: 1 }}>
        <Stack.Screen options={{ title: "" }} />
        <OfflineBanner onRetry={() => setAttempt((n) => n + 1)} />
        <View style={styles.center}><ActivityIndicator /></View>
      </View>
    )
  }

  const canSend = convo.can_send
  // Nobody has answered yet and you are the one who wrote: one message is all
  // you get until they do.
  const awaitingAnswer = !canSend && convo.status === "requested" && user?.id === convo.requester_id
  // The list is inverted, so it wants the newest first.
  const ordered = [...messages].reverse()

  const onSend = async () => {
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


  return (
    <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === "ios" ? "padding" : undefined} keyboardVerticalOffset={headerHeight}>
      <Stack.Screen options={{ title: convo.other_user.full_name || "" }} />

      <OfflineBanner onRetry={() => setAttempt((n) => n + 1)} />

      <FlatList
        ref={listRef}
        inverted
        keyboardShouldPersistTaps="handled"
        style={{ flex: 1, backgroundColor: colors.bg }}
        data={ordered}
        keyExtractor={(m) => String(m.id)}
        contentContainerStyle={{ padding: 12, paddingTop: 20 }}
        renderItem={({ item }) => (
          <View style={[styles.bubbleRow, item.is_mine ? styles.bubbleRight : styles.bubbleLeft]}>
            <View style={[styles.bubble, item.is_mine ? styles.bubbleMine : styles.bubbleTheirs]}>
              <Text style={item.is_mine ? styles.bubbleTextMine : styles.bubbleTextTheirs}>{item.body}</Text>
            </View>
          </View>
        )}
      />

      {awaitingAnswer && (
        <View style={styles.pendingBar}>
          <Text style={styles.pendingText}>
            {t("chat.awaiting_answer", { defaultValue: "Sent. You can write again once they answer." })}
          </Text>
        </View>
      )}

      <View style={styles.inputBar}>
        <TextInput
          style={styles.input}
          value={body}
          onChangeText={setBody}
          placeholder={t("chat.write_placeholder", { defaultValue: "Write a message…" })}
          editable={canSend}
          // Only when there is nothing to read. Opening a thread is as often a
          // read as a write, which is why no messenger raises the keyboard on
          // every open — but a conversation with no messages in it was opened
          // to start one.
          autoFocus={canSend && messages.length === 0}
        />
        <Pressable style={[styles.sendBtn, (!body.trim() || sending || !canSend) && { opacity: 0.4 }]} onPress={onSend} disabled={!body.trim() || sending || !canSend}>
          <Text style={styles.sendBtnText}>↑</Text>
        </Pressable>
      </View>
      {error && <Text style={[styles.error, { padding: 8 }]}>{error}</Text>}
    </KeyboardAvoidingView>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  center: { flex: 1, justifyContent: "center", alignItems: "center" },
  bubbleRow: { marginBottom: 8 },
  bubbleLeft: { alignItems: "flex-start" },
  bubbleRight: { alignItems: "flex-end" },
  bubble: { maxWidth: "75%", paddingHorizontal: 14, paddingVertical: 8, borderRadius: 18 },
  bubbleMine: { backgroundColor: colors.hot, borderBottomRightRadius: 4 },
  bubbleTheirs: { backgroundColor: colors.surface2, borderBottomLeftRadius: 4 },
  bubbleTextMine: { color: colors.hotInk, fontSize: 15 },
  bubbleTextTheirs: { color: colors.text, fontSize: 15 },
  inputBar: { flexDirection: "row", padding: 8, gap: 8, backgroundColor: colors.surface, borderTopWidth: 1, borderTopColor: colors.line, alignItems: "center" },
  input: { flex: 1, borderWidth: 1, borderColor: colors.line, borderRadius: 20, paddingHorizontal: 14, paddingVertical: 8, fontSize: 15, backgroundColor: colors.bg },
  sendBtn: { width: 40, height: 40, borderRadius: 20, backgroundColor: colors.hot, justifyContent: "center", alignItems: "center" },
  sendBtnText: { color: colors.hotInk, fontSize: 20, fontWeight: "700" },
  requestBox: { padding: 16, backgroundColor: colors.hotSoft, borderTopWidth: 1, borderTopColor: colors.hot },
  pendingBar: { padding: 12, backgroundColor: colors.bg, borderTopWidth: 1, borderTopColor: colors.line },
  pendingText: { color: colors.muted, fontStyle: "italic", textAlign: "center", fontSize: 13 },
  primaryBtn: { backgroundColor: colors.hot, paddingHorizontal: 16, paddingVertical: 10, borderRadius: 8 },
  primaryBtnText: { color: colors.hotInk, fontWeight: "600" },
  secondaryBtn: { backgroundColor: colors.surface, paddingHorizontal: 16, paddingVertical: 10, borderRadius: 8, borderWidth: 1, borderColor: colors.line },
  secondaryBtnText: { color: colors.text, fontWeight: "600" },
  error: { color: colors.loss, fontSize: 13 },
})
