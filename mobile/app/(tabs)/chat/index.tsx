import { useCallback, useState } from "react"
import { FlatList, RefreshControl, StyleSheet, View } from "react-native"
import { Pressable } from "../../../components/Pressable"
import { Text } from "../../../components/Text"
import { router, useFocusEffect } from "expo-router"
import { useTranslation } from "react-i18next"
import Avatar from "../../../components/Avatar"
import OfflineBanner from "../../../components/OfflineBanner"
import { cacheEpoch, readCache, writeCache } from "../../../lib/offline"
import { listConversations, type Conversation } from "../../../lib/api"
import { usePalette, useStyles, type Palette } from "../../../lib/theme"

// One inbox. A conversation nobody has answered is simply a conversation with
// one message in it — the answer is what accepts it, so there is nothing to
// accept and nothing to put in a second tab.
export default function Chat() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const [kept] = useState(() => readCache<Conversation[]>("chats"))
  const [convos, setConvos] = useState<Conversation[]>(kept ?? [])
  const [loading, setLoading] = useState(!kept)
  const [refreshing, setRefreshing] = useState(false)

  const refresh = useCallback(() => {
    const asked = cacheEpoch()
    return listConversations()
      .then((list) => {
        setConvos(list)
        writeCache("chats", list, asked)
      })
      // What was on screen stays; the banner says why it is not moving.
      .catch(() => {})
      .finally(() => setLoading(false))
  }, [])

  useFocusEffect(useCallback(() => { refresh() }, [refresh]))

  const onRefresh = async () => {
    setRefreshing(true)
    try { await refresh() } finally { setRefreshing(false) }
  }

  if (loading) return <View style={styles.center}><Text>{t("common.loading")}</Text></View>

  return (
    <FlatList
      style={{ backgroundColor: colors.bg, flex: 1 }}
      contentInsetAdjustmentBehavior="automatic"
      contentContainerStyle={{ flexGrow: 1 }}
      refreshControl={<RefreshControl refreshing={refreshing} onRefresh={onRefresh} />}
      ListHeaderComponent={<OfflineBanner onRetry={onRefresh} />}
      ListEmptyComponent={
        <View style={styles.center}>
          <Text style={{ color: colors.muted, textAlign: "center", lineHeight: 20, paddingHorizontal: 32 }}>{t("chat.empty")}</Text>
        </View>
      }
      data={convos}
      keyExtractor={(c) => String(c.id)}
      renderItem={({ item }) => (
        <Pressable style={styles.row} onPress={() => router.push(`/chat/${item.id}`)}>
          <Avatar user={item.other_user} size={44} />
          <View style={{ flex: 1, minWidth: 0 }}>
            <Text style={styles.name} numberOfLines={1}>
              {item.other_user.full_name || "—"}
              {item.support ? <Text style={{ color: colors.hotText, fontSize: 12 }}>  {t("support.badge")}</Text> : null}
            </Text>
            <Text style={styles.preview} numberOfLines={1}>{item.last_message?.body || ""}</Text>
          </View>
          {item.unread_count > 0 && (
            <View style={styles.badge}><Text style={styles.badgeText}>{item.unread_count}</Text></View>
          )}
        </Pressable>
      )}
      ItemSeparatorComponent={() => <View style={{ height: 1, backgroundColor: colors.surface2 }} />}
    />
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  center: { flex: 1, justifyContent: "center", alignItems: "center", backgroundColor: colors.surface },
  row: { flexDirection: "row", padding: 16, gap: 12, alignItems: "center" },
  name: { fontSize: 16, fontWeight: "600" },
  preview: { fontSize: 13, color: colors.muted },
  badge: { backgroundColor: colors.hot, borderRadius: 12, minWidth: 24, height: 24, paddingHorizontal: 8, justifyContent: "center", alignItems: "center" },
  badgeText: { color: colors.hotInk, fontSize: 12, fontWeight: "700" },
})
