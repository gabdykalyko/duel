import { useEffect, useRef, useState } from "react"
import { ActivityIndicator, FlatList, KeyboardAvoidingView, Platform, Pressable, StyleSheet, Text, TextInput, View } from "react-native"
import { Stack, useLocalSearchParams } from "expo-router"
import { useTranslation } from "react-i18next"
import {
  acceptConversation,
  type ChatMessage,
  type Conversation,
  declineConversation,
  getConversation,
  listMessages,
  markRead,
  sendMessage,
  unwrapError,
} from "../../lib/api"
import { useAuth } from "../../lib/auth"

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
  const listRef = useRef<FlatList<ChatMessage>>(null)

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

  useEffect(() => {
    const tick = async () => {
      const lastId = messages[messages.length - 1]?.id
      try {
        const fresh = await listMessages(conversationId, lastId)
        if (fresh.length > 0) {
          setMessages((prev) => [...prev, ...fresh])
          markRead(conversationId).catch(() => {})
        }
      } catch { /* transient */ }
    }
    const h = setInterval(tick, 3000)
    return () => clearInterval(h)
  }, [conversationId, messages])

  if (!convo) {
    return <View style={styles.center}><ActivityIndicator /></View>
  }

  const isPending = convo.status === "requested"
  const isRecipient = user?.id !== convo.requester_id
  const canSend = convo.can_send

  const onSend = async () => {
    const trimmed = body.trim()
    if (!trimmed) return
    setSending(true)
    setError(null)
    try {
      const msg = await sendMessage(conversationId, trimmed)
      setMessages((prev) => [...prev, msg])
      setBody("")
      setTimeout(() => listRef.current?.scrollToEnd({ animated: true }), 50)
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSending(false)
    }
  }

  const onAccept = async () => { setConvo(await acceptConversation(conversationId)) }
  const onDecline = async () => { setConvo(await declineConversation(conversationId)) }

  return (
    <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === "ios" ? "padding" : undefined} keyboardVerticalOffset={80}>
      <Stack.Screen options={{ title: convo.other_user.full_name || "" }} />

      <FlatList
        ref={listRef}
        style={{ flex: 1, backgroundColor: "#fff" }}
        data={messages}
        keyExtractor={(m) => String(m.id)}
        contentContainerStyle={{ padding: 12, paddingBottom: 20 }}
        onContentSizeChange={() => listRef.current?.scrollToEnd({ animated: false })}
        renderItem={({ item }) => (
          <View style={[styles.bubbleRow, item.is_mine ? styles.bubbleRight : styles.bubbleLeft]}>
            <View style={[styles.bubble, item.is_mine ? styles.bubbleMine : styles.bubbleTheirs]}>
              <Text style={item.is_mine ? styles.bubbleTextMine : styles.bubbleTextTheirs}>{item.body}</Text>
            </View>
          </View>
        )}
      />

      {isPending && isRecipient && (
        <View style={styles.requestBox}>
          <Text style={{ marginBottom: 8 }}>
            <Text style={{ fontWeight: "600" }}>{convo.other_user.full_name || "—"}</Text>{" "}
            {t("chat.request_received", { defaultValue: "wants to chat" })}
          </Text>
          <View style={{ flexDirection: "row", gap: 8 }}>
            <Pressable style={styles.primaryBtn} onPress={onAccept}>
              <Text style={styles.primaryBtnText}>{t("chat.accept", { defaultValue: "Accept" })}</Text>
            </Pressable>
            <Pressable style={styles.secondaryBtn} onPress={onDecline}>
              <Text style={styles.secondaryBtnText}>{t("chat.decline", { defaultValue: "Decline" })}</Text>
            </Pressable>
          </View>
        </View>
      )}
      {isPending && !isRecipient && (
        <View style={styles.pendingBar}>
          <Text style={styles.pendingText}>{t("chat.request_pending", { defaultValue: "Waiting for them to accept" })}</Text>
        </View>
      )}

      <View style={styles.inputBar}>
        <TextInput
          style={styles.input}
          value={body}
          onChangeText={setBody}
          placeholder={t("chat.write_placeholder", { defaultValue: "Write a message…" })}
          editable={canSend}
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
  bubbleMine: { backgroundColor: "#7c3aed", borderBottomRightRadius: 4 },
  bubbleTheirs: { backgroundColor: "#f4f4f5", borderBottomLeftRadius: 4 },
  bubbleTextMine: { color: "#fff", fontSize: 15 },
  bubbleTextTheirs: { color: "#18181b", fontSize: 15 },
  inputBar: { flexDirection: "row", padding: 8, gap: 8, backgroundColor: "#fff", borderTopWidth: 1, borderTopColor: "#e5e5e5", alignItems: "center" },
  input: { flex: 1, borderWidth: 1, borderColor: "#e5e5e5", borderRadius: 20, paddingHorizontal: 14, paddingVertical: 8, fontSize: 15, backgroundColor: "#fafafa" },
  sendBtn: { width: 40, height: 40, borderRadius: 20, backgroundColor: "#7c3aed", justifyContent: "center", alignItems: "center" },
  sendBtnText: { color: "#fff", fontSize: 20, fontWeight: "700" },
  requestBox: { padding: 16, backgroundColor: "#f5f3ff", borderTopWidth: 1, borderTopColor: "#e9d5ff" },
  pendingBar: { padding: 12, backgroundColor: "#fafafa", borderTopWidth: 1, borderTopColor: "#e5e5e5" },
  pendingText: { color: "#71717a", fontStyle: "italic", textAlign: "center", fontSize: 13 },
  primaryBtn: { backgroundColor: "#7c3aed", paddingHorizontal: 16, paddingVertical: 10, borderRadius: 8 },
  primaryBtnText: { color: "#fff", fontWeight: "600" },
  secondaryBtn: { backgroundColor: "#fff", paddingHorizontal: 16, paddingVertical: 10, borderRadius: 8, borderWidth: 1, borderColor: "#e5e5e5" },
  secondaryBtnText: { color: "#18181b", fontWeight: "600" },
  error: { color: "#dc2626", fontSize: 13 },
})
