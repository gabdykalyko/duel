import { useCallback, useState } from "react"
import { FlatList, Pressable, StyleSheet, Text, View } from "react-native"
import { router, useFocusEffect } from "expo-router"
import { useTranslation } from "react-i18next"
import { listConversations, type Conversation } from "../../lib/api"

// One inbox. A conversation nobody has answered is simply a conversation with
// one message in it — the answer is what accepts it, so there is nothing to
// accept and nothing to put in a second tab.
export default function Chat() {
  const { t } = useTranslation()
  const [convos, setConvos] = useState<Conversation[]>([])
  const [loading, setLoading] = useState(true)

  const refresh = useCallback(() => {
    listConversations()
      .then(setConvos)
      .catch(() => setConvos([]))
      .finally(() => setLoading(false))
  }, [])

  useFocusEffect(refresh)

  if (loading) return <View style={styles.center}><Text>{t("common.loading")}</Text></View>

  if (convos.length === 0) {
    return (
      <View style={styles.center}>
        <Text style={{ color: "#71717a", textAlign: "center", lineHeight: 20, paddingHorizontal: 32 }}>{t("chat.empty")}</Text>
      </View>
    )
  }

  return (
    <FlatList
      style={{ backgroundColor: "#fff", flex: 1 }}
      data={convos}
      keyExtractor={(c) => String(c.id)}
      renderItem={({ item }) => (
        <Pressable style={styles.row} onPress={() => router.push(`/chat/${item.id}`)}>
          <View style={styles.avatar}>
            <Text>{(item.other_user.first_name?.[0] || "?").toUpperCase()}</Text>
          </View>
          <View style={{ flex: 1, minWidth: 0 }}>
            <Text style={styles.name} numberOfLines={1}>
              {item.other_user.full_name || "—"}
              {item.support ? <Text style={{ color: "#a54a28", fontSize: 12 }}>  {t("support.badge")}</Text> : null}
            </Text>
            <Text style={styles.preview} numberOfLines={1}>{item.last_message?.body || ""}</Text>
          </View>
          {item.unread_count > 0 && (
            <View style={styles.badge}><Text style={styles.badgeText}>{item.unread_count}</Text></View>
          )}
        </Pressable>
      )}
      ItemSeparatorComponent={() => <View style={{ height: 1, backgroundColor: "#f4f4f5" }} />}
    />
  )
}

const styles = StyleSheet.create({
  center: { flex: 1, justifyContent: "center", alignItems: "center", backgroundColor: "#fff" },
  row: { flexDirection: "row", padding: 16, gap: 12, alignItems: "center" },
  avatar: { width: 40, height: 40, borderRadius: 20, backgroundColor: "#e4e4e7", justifyContent: "center", alignItems: "center" },
  name: { fontSize: 16, fontWeight: "600" },
  preview: { fontSize: 13, color: "#71717a" },
  badge: { backgroundColor: "#a54a28", borderRadius: 12, minWidth: 24, height: 24, paddingHorizontal: 8, justifyContent: "center", alignItems: "center" },
  badgeText: { color: "#fff", fontSize: 12, fontWeight: "700" },
})
