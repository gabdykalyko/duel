import { useCallback, useState } from "react"
import { FlatList, Platform, RefreshControl, StyleSheet, View } from "react-native"
import { Pressable } from "../components/Pressable"
import { Text } from "../components/Text"
import { router, Stack, useFocusEffect, type Href } from "expo-router"
import { useTranslation } from "react-i18next"
import {
  listNotifications,
  markAllNotificationsRead,
  markNotificationRead,
  type Notification,
} from "../lib/api"
import { fmtRating } from "../lib/ntrp"
import { usePalette, useStyles, type Palette } from "../lib/theme"

// Same wording the web bell uses, so the two clients say the same thing.
function textKey(n: Notification): string {
  const { kind, data } = n
  if (kind === "match_reported") return data.you_won ? "notifications.match_reported_won" : "notifications.match_reported_lost"
  if (kind === "match_confirmed") return data.you_won ? "notifications.match_confirmed_won" : "notifications.match_confirmed_lost"
  if (kind === "game_reminder") return `notifications.game_reminder_${data.reminder === "soon" ? "soon" : "day"}`
  if (kind === "milestone") return `notifications.milestone_${data.milestone}`
  if (kind === "ladder_moved") return `notifications.ladder_${data.result}`
  return `notifications.${kind}`
}

// "сб, 18 окт., 19:00" — the game's own time, in the reader's language.
function formatGameTime(iso: string | undefined, lang: string): string {
  if (!iso) return ""
  return new Date(iso).toLocaleString(lang, { weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" })
}

function destination(n: Notification): Href | null {
  // The API says where each kind leads (NotificationSerializer#href); the
  // rest is for a server that predates it.
  if (n.href) return n.href as Href
  if (n.kind === "open_game_closed" || n.kind === "open_game_reopened") return "/games" as Href
  if (n.kind === "league_started" || n.kind === "league_finished") return "/league" as Href
  if (n.kind === "milestone") return "/me" as Href
  if (n.kind === "ladder_moved") return "/league" as Href
  if (n.kind === "arena_paired" || n.kind === "arena_finished") return `/arenas/${n.data.arena_id}` as Href
  if (n.kind === "announcement") return (n.data.link || null) as Href | null
  if (n.data.conversation_id) return `/chat/${n.data.conversation_id}` as Href
  if (n.data.challenge_id || n.data.match_id) return "/challenges"
  return null
}

export default function Notifications() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t, i18n } = useTranslation()
  const [items, setItems] = useState<Notification[]>([])
  const [unread, setUnread] = useState(0)
  const [loading, setLoading] = useState(true)

  const [refreshing, setRefreshing] = useState(false)

  const refresh = useCallback(() => {
    return listNotifications()
      .then((res) => {
        setItems(res.notifications)
        setUnread(res.unread_count)
      })
      .catch(() => {
        /* transient */
      })
      .finally(() => setLoading(false))
  }, [])

  useFocusEffect(useCallback(() => { refresh() }, [refresh]))

  const onRefresh = async () => {
    setRefreshing(true)
    try { await refresh() } finally { setRefreshing(false) }
  }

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

  const header = <Stack.Screen options={{ title: t("notifications.title"), headerLargeTitle: Platform.OS === "ios" }} />

  if (loading) return <View style={styles.center}>{header}<Text>{t("common.loading")}</Text></View>

  return (
    <>
      {header}
      <FlatList
        style={{ flex: 1, backgroundColor: colors.bg }}
        contentInsetAdjustmentBehavior="automatic"
        contentContainerStyle={{ flexGrow: 1 }}
        refreshControl={<RefreshControl refreshing={refreshing} onRefresh={onRefresh} />}
        ListHeaderComponent={
          unread > 0 ? (
            <Pressable style={styles.markAll} onPress={markAll}>
              <Text style={styles.markAllText}>{t("notifications.mark_all_read")}</Text>
            </Pressable>
          ) : undefined
        }
        ListEmptyComponent={
          <View style={styles.center}>
            <Text style={{ color: colors.muted, textAlign: "center", lineHeight: 20, paddingHorizontal: 32 }}>{t("notifications.empty")}</Text>
          </View>
        }
        data={items}
        keyExtractor={(n) => String(n.id)}
        renderItem={({ item }) => (
          <Pressable style={[ styles.row, !item.read_at && styles.rowUnread ]} onPress={() => open(item)}>
            <View style={{ flex: 1 }}>
              <Text style={styles.body}>
                {item.kind === "announcement" ? item.data.text : t(textKey(item), {
                  actor: item.data.actor_full_name || "—",
                  sport: item.data.sport_name || "",
                  reported: item.data.reported_name || "—",
                  when: formatGameTime(item.data.scheduled_for, i18n.resolvedLanguage || "ru"),
                  where: item.data.location ? `, ${item.data.location}` : "",
                  season: item.data.season_name || "",
                  division: item.data.division_name || "",
                  opponents: item.data.opponents ?? 0,
                  place: item.data.place ?? "?",
                  players: item.data.players ?? "?",
                  score: item.data.score != null ? fmtRating(item.data.score) : "",
                  gap: item.data.gap != null ? fmtRating(item.data.gap) : "",
                  days: item.data.days ?? "",
                  court_label: item.data.court_label ?? "",
                  matches: item.data.matches ?? "",
                  ladder: item.data.ladder_name ?? "",
                  position: item.data.position ?? "",
                  arena: item.data.arena_name ?? "",
                  court: item.data.court ?? "",
                  points: item.data.points ?? "",
                })}
              </Text>
              <Text style={styles.when}>
                {new Date(item.created_at).toLocaleDateString(i18n.resolvedLanguage || "ru")}
              </Text>
            </View>
            {!item.read_at && <View style={styles.dot} />}
          </Pressable>
        )}
        ItemSeparatorComponent={() => <View style={{ height: 1, backgroundColor: colors.surface2 }} />}
      />
    </>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  center: { flex: 1, justifyContent: "center", alignItems: "center", backgroundColor: colors.surface },
  markAll: { padding: 12, alignItems: "flex-end", borderBottomWidth: 1, borderBottomColor: colors.line },
  markAllText: { color: colors.hotText, fontWeight: "600", fontSize: 13 },
  row: { flexDirection: "row", alignItems: "center", padding: 16, gap: 12 },
  rowUnread: { backgroundColor: colors.hotSoft },
  body: { fontSize: 14, color: colors.text },
  when: { fontSize: 12, color: colors.muted, marginTop: 4 },
  dot: { width: 8, height: 8, borderRadius: 4, backgroundColor: colors.hot },
})
