import { useEffect, useState } from "react"
import { FlatList, Pressable, StyleSheet, Text, View } from "react-native"
import { router } from "expo-router"
import { useTranslation } from "react-i18next"
import { listConversations, type Conversation } from "../../lib/api"

export default function Chat() {
  const { t } = useTranslation()
  const [convos, setConvos] = useState<Conversation[]>([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    listConversations("accepted")
      .then(setConvos)
      .finally(() => setLoading(false))
  }, [])

  if (loading) return <View style={styles.center}><Text>{t("common.loading")}</Text></View>
  if (convos.length === 0) return <View style={styles.center}><Text style={{ color: "#71717a" }}>No conversations yet</Text></View>

  return (
    <FlatList
      style={{ backgroundColor: "#fff", flex: 1 }}
      data={convos}
      keyExtractor={(c) => String(c.id)}
      renderItem={({ item }) => (
        <Pressable style={styles.row} onPress={() => router.push(`/chat/${item.id}`)}>
          <View style={styles.avatar}><Text>{(item.other_user.first_name?.[0] || "?").toUpperCase()}</Text></View>
          <View style={{ flex: 1 }}>
            <Text style={styles.name}>{item.other_user.full_name || "—"}</Text>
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
  badge: { backgroundColor: "#7c3aed", borderRadius: 12, minWidth: 24, height: 24, paddingHorizontal: 8, justifyContent: "center", alignItems: "center" },
  badgeText: { color: "#fff", fontSize: 12, fontWeight: "700" },
})
