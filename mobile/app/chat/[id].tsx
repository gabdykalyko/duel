import { useEffect, useRef, useState } from "react"
import { ActivityIndicator, FlatList, KeyboardAvoidingView, Platform, Pressable, StyleSheet, Text, TextInput, View } from "react-native"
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
import { useAuth } from "../../lib/auth"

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

  useEffect(() => {
    let cancelled = false
    Promise.all([getConversation(conversationId), listMessages(conversationId)]).then(([c, m]) => {
      if (cancelled) return
      setConvo(c)
      setMessages(m)
      markRead(conversationId).catch(() => {})
    })
    return () => { cancelled = true }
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
    return <View style={styles.center}><ActivityIndicator /></View>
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

      <FlatList
        ref={listRef}
        inverted
        keyboardShouldPersistTaps="handled"
        style={{ flex: 1, backgroundColor: "#fff" }}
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

const styles = StyleSheet.create({
  center: { flex: 1, justifyContent: "center", alignItems: "center" },
  bubbleRow: { marginBottom: 8 },
  bubbleLeft: { alignItems: "flex-start" },
  bubbleRight: { alignItems: "flex-end" },
  bubble: { maxWidth: "75%", paddingHorizontal: 14, paddingVertical: 8, borderRadius: 18 },
  bubbleMine: { backgroundColor: "#a54a28", borderBottomRightRadius: 4 },
  bubbleTheirs: { backgroundColor: "#f4f4f5", borderBottomLeftRadius: 4 },
  bubbleTextMine: { color: "#fff", fontSize: 15 },
  bubbleTextTheirs: { color: "#18181b", fontSize: 15 },
  inputBar: { flexDirection: "row", padding: 8, gap: 8, backgroundColor: "#fff", borderTopWidth: 1, borderTopColor: "#e5e5e5", alignItems: "center" },
  input: { flex: 1, borderWidth: 1, borderColor: "#e5e5e5", borderRadius: 20, paddingHorizontal: 14, paddingVertical: 8, fontSize: 15, backgroundColor: "#fafafa" },
  sendBtn: { width: 40, height: 40, borderRadius: 20, backgroundColor: "#a54a28", justifyContent: "center", alignItems: "center" },
  sendBtnText: { color: "#fff", fontSize: 20, fontWeight: "700" },
  requestBox: { padding: 16, backgroundColor: "#fbf1ed", borderTopWidth: 1, borderTopColor: "#f0d5ca" },
  pendingBar: { padding: 12, backgroundColor: "#fafafa", borderTopWidth: 1, borderTopColor: "#e5e5e5" },
  pendingText: { color: "#71717a", fontStyle: "italic", textAlign: "center", fontSize: 13 },
  primaryBtn: { backgroundColor: "#a54a28", paddingHorizontal: 16, paddingVertical: 10, borderRadius: 8 },
  primaryBtnText: { color: "#fff", fontWeight: "600" },
  secondaryBtn: { backgroundColor: "#fff", paddingHorizontal: 16, paddingVertical: 10, borderRadius: 8, borderWidth: 1, borderColor: "#e5e5e5" },
  secondaryBtnText: { color: "#18181b", fontWeight: "600" },
  error: { color: "#dc2626", fontSize: 13 },
})
