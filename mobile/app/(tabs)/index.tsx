import { useCallback, useEffect, useState } from "react"
import { FlatList, Image, Pressable, RefreshControl, ScrollView, StyleSheet, Text, View } from "react-native"
import { router } from "expo-router"
import { useTranslation } from "react-i18next"
import { type CityOption, type Level, NTRP_LEVELS, listCities, listPlayers, type PlayerListItem } from "../../lib/api"
import Glyph from "../../components/Glyph"
import { ntrpText, fmtRating } from "../../lib/ntrp"

const LEVELS = NTRP_LEVELS

export default function Leaderboard() {
  const { t } = useTranslation()
  const [players, setPlayers] = useState<PlayerListItem[]>([])
  const [loading, setLoading] = useState(true)
  const [refreshing, setRefreshing] = useState(false)
  const [city, setCity] = useState("")
  const [cities, setCities] = useState<CityOption[]>([])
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
    listCities().then((r) => setCities(r.cities)).catch(() => setCities([]))
  }, [])

  // `loading` starts true; a reload keeps the list on screen until the new one
  // arrives rather than flashing a spinner.
  useEffect(() => {
    Promise.resolve().then(load).finally(() => setLoading(false))
  }, [load])

  const onRefresh = async () => {
    setRefreshing(true)
    try { await load() } finally { setRefreshing(false) }
  }

  return (
    <View style={{ flex: 1, backgroundColor: "#fff" }}>
      <View style={styles.filters}>
        {/* Typed, this filtered on an exact string: "Алма" matched nobody and
            every keystroke was a request. The API compares the canonical name,
            so the canonical names are what we offer — and the rating screen
            never raises a keyboard it cannot put away. */}
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
          <Pressable
            style={[styles.levelChip, city === "" && styles.levelChipActive]}
            onPress={() => setCity("")}
          >
            <Text style={city === "" ? styles.levelChipActiveText : styles.levelChipText}>{t("leaderboard.any_city")}</Text>
          </Pressable>
          {cities.map((c) => (
            <Pressable
              key={c.value}
              style={[styles.levelChip, city === c.value && styles.levelChipActive]}
              onPress={() => setCity(city === c.value ? "" : c.value)}
            >
              <Text style={city === c.value ? styles.levelChipActiveText : styles.levelChipText}>{c.label}</Text>
            </Pressable>
          ))}
        </ScrollView>
        {/* One row, like the cities: wrapped, the levels pushed the table half a
            screen down. */}
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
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
                {t("levels.ntrp", { level: lv })}
              </Text>
            </Pressable>
          ))}
        </ScrollView>
      </View>

      {loading ? (
        <View style={styles.center}><Text>{t("common.loading")}</Text></View>
      ) : players.length === 0 ? (
        <View style={styles.center}><Text style={{ color: "#71717a", textAlign: "center", lineHeight: 20, paddingHorizontal: 32 }}>{t("leaderboard.empty")}</Text></View>
      ) : (
        <FlatList
          data={players}
          keyExtractor={(p) => String(p.user.id)}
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
                {(item.user.city || item.level) && (
                  <Text style={styles.city}>
                    {[ item.user.city, item.level && ntrpText(t, item.level, item.provisional) ].filter(Boolean).join(" · ")}
                  </Text>
                )}
                {item.even_match && <Text style={{ fontSize: 11, color: "#15803d", fontWeight: "600" }}><Glyph name="balance" size={11} color="#15803d" /> {t("players.even_match")}</Text>}
              </View>
              <View style={{ alignItems: "flex-end" }}>
                {item.provisional ? (
                  <Text style={[ styles.score, { color: "#71717a", fontSize: 14, fontWeight: "500" } ]}>{t("rating.calibrating", { defaultValue: "Calibrating" })}</Text>
                ) : (
                  <Text style={styles.score}>{fmtRating(item.score)}</Text>
                )}
                <Text style={styles.matches}>{t("leaderboard.matches_count", { count: item.matches_played })}</Text>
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
  chipRow: { flexDirection: "row", gap: 6, paddingRight: 12 },
  levelChip: { paddingHorizontal: 12, paddingVertical: 8, minHeight: 36, justifyContent: "center", borderRadius: 18, backgroundColor: "#f4f4f5" },
  levelChipActive: { backgroundColor: "#a54a28" },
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
  matches: { fontSize: 11, color: "#71717a" },
  sep: { height: 1, backgroundColor: "#f4f4f5" },
})
