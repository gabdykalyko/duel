import { useCallback, useEffect, useState } from "react"
import { FlatList, Image, Pressable, RefreshControl, StyleSheet, Text, TextInput, View } from "react-native"
import { router } from "expo-router"
import { useTranslation } from "react-i18next"
import { type Level, listPlayers, type PlayerListItem } from "../../lib/api"

const LEVELS: Level[] = ["beginner", "intermediate", "advanced", "pro"]

export default function Leaderboard() {
  const { t } = useTranslation()
  const [players, setPlayers] = useState<PlayerListItem[]>([])
  const [loading, setLoading] = useState(true)
  const [refreshing, setRefreshing] = useState(false)
  const [city, setCity] = useState("")
  const [level, setLevel] = useState<Level | null>(null)

  const load = useCallback(async () => {
    const res = await listPlayers({
      sport: "tennis",
      city: city || undefined,
      level: level || undefined,
    })
    setPlayers(res.players)
  }, [city, level])

  useEffect(() => {
    setLoading(true)
    load().finally(() => setLoading(false))
  }, [load])

  const onRefresh = async () => {
    setRefreshing(true)
    try { await load() } finally { setRefreshing(false) }
  }

  return (
    <View style={{ flex: 1, backgroundColor: "#fff" }}>
      <View style={styles.filters}>
        <TextInput
          style={styles.cityInput}
          placeholder={t("leaderboard.filter_city")}
          value={city}
          onChangeText={setCity}
        />
        <View style={styles.levelRow}>
          <Pressable
            style={[styles.levelChip, level === null && styles.levelChipActive]}
            onPress={() => setLevel(null)}
          >
            <Text style={level === null ? styles.levelChipActiveText : styles.levelChipText}>{t("leaderboard.any_level")}</Text>
          </Pressable>
          {LEVELS.map((lv) => (
            <Pressable
              key={lv}
              style={[styles.levelChip, level === lv && styles.levelChipActive]}
              onPress={() => setLevel(lv === level ? null : lv)}
            >
              <Text style={level === lv ? styles.levelChipActiveText : styles.levelChipText}>
                {t(`levels.${lv}`)}
              </Text>
            </Pressable>
          ))}
        </View>
      </View>

      {loading ? (
        <View style={styles.center}><Text>{t("common.loading")}</Text></View>
      ) : players.length === 0 ? (
        <View style={styles.center}><Text>{t("leaderboard.empty")}</Text></View>
      ) : (
        <FlatList
          data={players}
          keyExtractor={(p) => String(p.user.id)}
          // Without this the first tap after typing a city only dismisses the
          // keyboard, and the row underneath never opens.
          keyboardShouldPersistTaps="handled"
          refreshControl={<RefreshControl refreshing={refreshing} onRefresh={onRefresh} />}
          renderItem={({ item }) => (
            <Pressable style={styles.row} onPress={() => router.push(`/players/${item.user.id}`)}>
              <Text style={styles.rank}>{item.rank ?? "—"}</Text>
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
                {item.provisional ? (
                  <Text style={[ styles.score, { color: "#a1a1aa", fontSize: 14, fontWeight: "500" } ]}>{t("rating.calibrating", { defaultValue: "Calibrating" })}</Text>
                ) : (
                  <Text style={styles.score}>{item.score}</Text>
                )}
                <Text style={styles.matches}>{item.matches_played} {t("leaderboard.matches")}</Text>
              </View>
            </Pressable>
          )}
          ItemSeparatorComponent={() => <View style={styles.sep} />}
        />
      )}
    </View>
  )
}

const styles = StyleSheet.create({
  center: { flex: 1, justifyContent: "center", alignItems: "center" },
  filters: { padding: 12, gap: 8, backgroundColor: "#fafafa", borderBottomWidth: 1, borderBottomColor: "#f4f4f5" },
  cityInput: { borderWidth: 1, borderColor: "#e5e5e5", borderRadius: 6, padding: 8, fontSize: 14, backgroundColor: "#fff" },
  levelRow: { flexDirection: "row", flexWrap: "wrap", gap: 6 },
  levelChip: { paddingHorizontal: 10, paddingVertical: 6, borderRadius: 14, backgroundColor: "#f4f4f5" },
  levelChipActive: { backgroundColor: "#7c3aed" },
  levelChipText: { color: "#52525b", fontSize: 12, fontWeight: "600" },
  levelChipActiveText: { color: "#fff", fontSize: 12, fontWeight: "600" },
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
