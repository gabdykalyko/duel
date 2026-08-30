import { useCallback, useState } from "react"
import { FlatList, Pressable, StyleSheet, Text, View } from "react-native"
import { router, useFocusEffect } from "expo-router"
import { useTranslation } from "react-i18next"
import { acceptConversation, declineConversation, listConversations, type Conversation } from "../../lib/api"

type Tab = "accepted" | "requested"

export default function Chat() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>("accepted")
  const [convos, setConvos] = useState<Conversation[]>([])
  const [requestCount, setRequestCount] = useState(0)
  const [loading, setLoading] = useState(true)

  const refresh = useCallback(() => {
    setLoading(true)
    Promise.all([ listConversations(tab), listConversations("requested") ])
      .then(([ shown, requests ]) => {
        setConvos(shown)
        // An incoming request used to be invisible here: the screen only ever
        // asked for accepted conversations, so nobody knew they had been written to.
        setRequestCount(requests.filter((c) => c.requester_id === c.other_user.id).length)
      })
      .finally(() => setLoading(false))
  }, [tab])

  useFocusEffect(refresh)

  const answer = async (id: number, accept: boolean) => {
    await (accept ? acceptConversation(id) : declineConversation(id))
    refresh()
    if (accept) router.push(`/chat/${id}`)
  }

  return (
    <View style={{ flex: 1, backgroundColor: "#fff" }}>
      <View style={styles.tabs}>
        {([ "accepted", "requested" ] as Tab[]).map((key) => (
          <Pressable key={key} onPress={() => setTab(key)} style={[ styles.tab, tab === key && styles.tabActive ]}>
            <Text style={[ styles.tabText, tab === key && styles.tabTextActive ]}>
              {key === "accepted"
                ? t("chat.accepted", { defaultValue: "Chats" })
                : t("chat.requests", { defaultValue: "Requests" })}
              {key === "requested" && requestCount > 0 ? ` (${requestCount})` : ""}
            </Text>
          </Pressable>
        ))}
      </View>

      {loading ? (
        <View style={styles.center}><Text>{t("common.loading")}</Text></View>
      ) : convos.length === 0 ? (
        <View style={styles.center}>
          <Text style={{ color: "#71717a" }}>
            {tab === "requested"
              ? t("chat.empty_requests", { defaultValue: "No pending requests" })
              : t("chat.empty", { defaultValue: "No conversations yet" })}
          </Text>
        </View>
      ) : (
        <FlatList
          data={convos}
          keyExtractor={(c) => String(c.id)}
          renderItem={({ item }) => {
            const theyAsked = item.status === "requested" && item.requester_id === item.other_user.id
            return (
              <Pressable
                style={styles.row}
                onPress={() => (theyAsked ? undefined : router.push(`/chat/${item.id}`))}
              >
                <View style={styles.avatar}><Text>{(item.other_user.first_name?.[0] || "?").toUpperCase()}</Text></View>
                <View style={{ flex: 1 }}>
                  <Text style={styles.name}>{item.other_user.full_name || "—"}</Text>
                  <Text style={styles.preview} numberOfLines={1}>{item.last_message?.body || ""}</Text>
                  {theyAsked && (
                    <View style={{ flexDirection: "row", gap: 8, marginTop: 8 }}>
                      <Pressable style={styles.primaryBtn} onPress={() => answer(item.id, true)}>
                        <Text style={styles.primaryBtnText}>{t("chat.accept", { defaultValue: "Accept" })}</Text>
                      </Pressable>
                      <Pressable style={styles.ghostBtn} onPress={() => answer(item.id, false)}>
                        <Text style={styles.ghostBtnText}>{t("chat.decline", { defaultValue: "Decline" })}</Text>
                      </Pressable>
                    </View>
                  )}
                  {item.status === "requested" && !theyAsked && (
                    <Text style={styles.pending}>{t("chat.request_pending", { defaultValue: "Waiting for them to accept" })}</Text>
                  )}
                </View>
                {item.unread_count > 0 && (
                  <View style={styles.badge}><Text style={styles.badgeText}>{item.unread_count}</Text></View>
                )}
              </Pressable>
            )
          }}
          ItemSeparatorComponent={() => <View style={{ height: 1, backgroundColor: "#f4f4f5" }} />}
        />
      )}
    </View>
  )
}

const styles = StyleSheet.create({
  center: { flex: 1, justifyContent: "center", alignItems: "center", backgroundColor: "#fff" },
  tabs: { flexDirection: "row", borderBottomWidth: 1, borderBottomColor: "#f4f4f5" },
  tab: { flex: 1, paddingVertical: 12, alignItems: "center", borderBottomWidth: 2, borderBottomColor: "transparent" },
  tabActive: { borderBottomColor: "#7c3aed" },
  tabText: { fontSize: 14, color: "#71717a" },
  tabTextActive: { color: "#7c3aed", fontWeight: "700" },
  row: { flexDirection: "row", padding: 16, gap: 12, alignItems: "center" },
  avatar: { width: 40, height: 40, borderRadius: 20, backgroundColor: "#e4e4e7", justifyContent: "center", alignItems: "center" },
  name: { fontSize: 16, fontWeight: "600" },
  preview: { fontSize: 13, color: "#71717a" },
  pending: { fontSize: 12, color: "#a1a1aa", marginTop: 6, fontStyle: "italic" },
  badge: { backgroundColor: "#7c3aed", borderRadius: 12, minWidth: 24, height: 24, paddingHorizontal: 8, justifyContent: "center", alignItems: "center" },
  badgeText: { color: "#fff", fontSize: 12, fontWeight: "700" },
  primaryBtn: { backgroundColor: "#7c3aed", paddingHorizontal: 14, paddingVertical: 7, borderRadius: 8 },
  primaryBtnText: { color: "#fff", fontWeight: "600", fontSize: 13 },
  ghostBtn: { paddingHorizontal: 14, paddingVertical: 7, borderRadius: 8, borderWidth: 1, borderColor: "#e4e4e7" },
  ghostBtnText: { color: "#3f3f46", fontWeight: "600", fontSize: 13 },
})
