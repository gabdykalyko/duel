import { useCallback, useEffect, useState } from "react"
import { FlatList, Image, Pressable, RefreshControl, StyleSheet, Text, View } from "react-native"
import { router } from "expo-router"
import { useTranslation } from "react-i18next"
import { listPlayers, type PlayerListItem } from "../../lib/api"

export default function Leaderboard() {
  const { t } = useTranslation()
  const [players, setPlayers] = useState<PlayerListItem[]>([])
  const [loading, setLoading] = useState(true)
  const [refreshing, setRefreshing] = useState(false)

  const load = useCallback(async () => {
    const res = await listPlayers({ sport: "tennis" })
    setPlayers(res.players)
  }, [])

  useEffect(() => {
    load().finally(() => setLoading(false))
  }, [load])

  const onRefresh = async () => {
    setRefreshing(true)
    try { await load() } finally { setRefreshing(false) }
  }

  if (loading) {
    return <View style={styles.center}><Text>{t("common.loading")}</Text></View>
  }
  if (players.length === 0) {
    return <View style={styles.center}><Text>{t("leaderboard.empty")}</Text></View>
  }

  return (
    <FlatList
      style={styles.list}
      data={players}
      keyExtractor={(p) => String(p.user.id)}
      refreshControl={<RefreshControl refreshing={refreshing} onRefresh={onRefresh} />}
      renderItem={({ item }) => (
        <Pressable style={styles.row} onPress={() => router.push(`/players/${item.user.id}`)}>
          <Text style={styles.rank}>{item.rank}</Text>
          {item.user.photo_url ? (
            <Image source={{ uri: item.user.photo_url }} style={styles.avatar} />
          ) : (
            <View style={[styles.avatar, styles.avatarFallback]}>
              <Text style={styles.avatarText}>{(item.user.first_name?.[0] || "?").toUpperCase()}</Text>
            </View>
          )}
          <View style={{ flex: 1 }}>
            <Text style={styles.name}>{item.user.full_name || "—"}</Text>
            {item.user.city && <Text style={styles.city}>{item.user.city}</Text>}
          </View>
          <View style={{ alignItems: "flex-end" }}>
            <Text style={styles.score}>{item.score}</Text>
            <Text style={styles.matches}>{item.matches_played} {t("leaderboard.matches")}</Text>
          </View>
        </Pressable>
      )}
      ItemSeparatorComponent={() => <View style={styles.sep} />}
    />
  )
}

const styles = StyleSheet.create({
  list: { backgroundColor: "#fff", flex: 1 },
  center: { flex: 1, justifyContent: "center", alignItems: "center" },
  row: { flexDirection: "row", alignItems: "center", padding: 16, gap: 12 },
  rank: { width: 32, color: "#71717a", fontWeight: "600" },
  avatar: { width: 40, height: 40, borderRadius: 20, backgroundColor: "#e4e4e7" },
  avatarFallback: { justifyContent: "center", alignItems: "center" },
  avatarText: { fontWeight: "700", color: "#52525b" },
  name: { fontSize: 16, fontWeight: "600" },
  city: { fontSize: 12, color: "#71717a" },
  score: { fontSize: 18, fontWeight: "700" },
  matches: { fontSize: 11, color: "#a1a1aa" },
  sep: { height: 1, backgroundColor: "#f4f4f5" },
})
