import { useCallback, useState } from "react"
import { FlatList, Pressable, StyleSheet, Text, View } from "react-native"
import { router, Stack, useFocusEffect, type Href } from "expo-router"
import { useTranslation } from "react-i18next"
import {
  listNotifications,
  markAllNotificationsRead,
  markNotificationRead,
  type Notification,
  type NotificationKind,
} from "../lib/api"

// Same wording the web bell uses, so the two clients say the same thing.
function textKey(kind: NotificationKind, youWon?: boolean): string {
  if (kind === "match_reported") return youWon ? "notifications.match_reported_won" : "notifications.match_reported_lost"
  if (kind === "match_confirmed") return youWon ? "notifications.match_confirmed_won" : "notifications.match_confirmed_lost"
  return `notifications.${kind}`
}

function destination(n: Notification): Href | null {
  if (n.kind === "open_game_closed") return "/games" as Href
  if (n.data.conversation_id) return `/chat/${n.data.conversation_id}` as Href
  if (n.data.challenge_id || n.data.match_id) return "/challenges"
  return null
}

export default function Notifications() {
  const { t, i18n } = useTranslation()
  const [items, setItems] = useState<Notification[]>([])
  const [unread, setUnread] = useState(0)
  const [loading, setLoading] = useState(true)

  const refresh = useCallback(() => {
    listNotifications()
      .then((res) => {
        setItems(res.notifications)
        setUnread(res.unread_count)
      })
      .catch(() => {
        /* transient */
      })
      .finally(() => setLoading(false))
  }, [])

  useFocusEffect(refresh)

  const open = async (n: Notification) => {
    if (!n.read_at) {
      await markNotificationRead(n.id).catch(() => {})
      refresh()
    }
    const to = destination(n)
    if (to) router.push(to)
  }

  const markAll = async () => {
    await markAllNotificationsRead().catch(() => {})
    refresh()
  }

  const header = <Stack.Screen options={{ title: t("notifications.title", { defaultValue: "Notifications" }) }} />

  if (loading) return <View style={styles.center}>{header}<Text>{t("common.loading")}</Text></View>

  if (items.length === 0) {
    return (
      <View style={styles.center}>
        {header}
        <Text style={{ color: "#71717a" }}>{t("notifications.empty", { defaultValue: "No notifications yet" })}</Text>
      </View>
    )
  }

  return (
    <View style={{ flex: 1, backgroundColor: "#fff" }}>
      {header}
      {unread > 0 && (
        <Pressable style={styles.markAll} onPress={markAll}>
          <Text style={styles.markAllText}>{t("notifications.mark_all_read", { defaultValue: "Mark all read" })}</Text>
        </Pressable>
      )}
      <FlatList
        data={items}
        keyExtractor={(n) => String(n.id)}
        renderItem={({ item }) => (
          <Pressable style={[ styles.row, !item.read_at && styles.rowUnread ]} onPress={() => open(item)}>
            <View style={{ flex: 1 }}>
              <Text style={styles.body}>
                {t(textKey(item.kind, item.data.you_won), {
                  actor: item.data.actor_full_name || "—",
                  sport: item.data.sport_name || "",
                  reported: item.data.reported_name || "—",
                  defaultValue: item.kind,
                })}
              </Text>
              <Text style={styles.when}>
                {new Date(item.created_at).toLocaleDateString(i18n.resolvedLanguage || "ru")}
              </Text>
            </View>
            {!item.read_at && <View style={styles.dot} />}
          </Pressable>
        )}
        ItemSeparatorComponent={() => <View style={{ height: 1, backgroundColor: "#f4f4f5" }} />}
      />
    </View>
  )
}

const styles = StyleSheet.create({
  center: { flex: 1, justifyContent: "center", alignItems: "center", backgroundColor: "#fff" },
  markAll: { padding: 12, alignItems: "flex-end", borderBottomWidth: 1, borderBottomColor: "#f4f4f5" },
  markAllText: { color: "#7c3aed", fontWeight: "600", fontSize: 13 },
  row: { flexDirection: "row", alignItems: "center", padding: 16, gap: 12 },
  rowUnread: { backgroundColor: "#faf5ff" },
  body: { fontSize: 14, color: "#18181b" },
  when: { fontSize: 12, color: "#a1a1aa", marginTop: 4 },
  dot: { width: 8, height: 8, borderRadius: 4, backgroundColor: "#7c3aed" },
})
