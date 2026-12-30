import { useCallback, useState } from "react"
import { RefreshControl, ScrollView, StyleSheet, View } from "react-native"
import { Pressable } from "../components/Pressable"
import { Text } from "../components/Text"
import { router, Stack, useFocusEffect, type Href } from "expo-router"
import { useTranslation } from "react-i18next"
import {
  joinLeagueSeason,
  leaveLeagueSeason,
  listLeagueSeasons,
  type LeagueSeason,
  type LeagueStandingRow,
  unwrapError,
} from "../lib/api"
import { useAuth } from "../lib/auth"
import Ladders from "../components/Ladders"
import Arenas from "../components/Arenas"
import SeasonRecap from "../components/SeasonRecap"
import { usePalette, useStyles, type Palette } from "../lib/theme"

function formatDay(iso: string, lang: string) {
  return new Date(iso).toLocaleDateString(lang, { day: "numeric", month: "long" })
}

export default function LeagueScreen() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const { user } = useAuth()
  const [seasons, setSeasons] = useState<LeagueSeason[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [refreshing, setRefreshing] = useState(false)

  const load = useCallback(() => listLeagueSeasons().then(setSeasons).catch((e) => setError(unwrapError(e).message)), [])
  useFocusEffect(useCallback(() => { load() }, [load]))

  if (!user) return null
  // The player's own city first: a season elsewhere is something to know
  // about, not something to sign up for by mistake.
  const sorted = [...(seasons ?? [])].sort((a, b) => Number(b.city === user.city) - Number(a.city === user.city))

  return (
    <ScrollView
      contentInsetAdjustmentBehavior="automatic"
      style={{ flex: 1, backgroundColor: colors.bg }}
      contentContainerStyle={{ padding: 12, gap: 12 }}
      refreshControl={<RefreshControl refreshing={refreshing} onRefresh={async () => { setRefreshing(true); await load(); setRefreshing(false) }} />}
    >
      <Stack.Screen options={{ title: t("league.title") }} />
      <Text style={styles.lead}>{t("league.lead")}</Text>
      {error && <Text style={styles.error}>{error}</Text>}
      {seasons === null ? (
        <Text style={styles.muted}>{t("common.loading")}</Text>
      ) : sorted.length === 0 ? (
        <View style={styles.card}><Text style={styles.muted}>{t("league.empty")}</Text></View>
      ) : (
        sorted.map((s) => <SeasonCard key={s.id} season={s} userId={user.id} onChange={load} setError={setError} />)
      )}
      <Arenas />
      <Ladders />
    </ScrollView>
  )
}

function SeasonCard({ season, userId, onChange, setError }: {
  season: LeagueSeason
  userId: number
  onChange: () => void
  setError: (e: string | null) => void
}) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t, i18n } = useTranslation()
  const lang = i18n.resolvedLanguage || "ru"
  const [busy, setBusy] = useState(false)
  const [showOthers, setShowOthers] = useState(false)
  const mine = season.divisions.find((d) => d.id === season.my_entry?.division_id)
  const others = season.divisions.filter((d) => d !== mine)

  const act = async (fn: () => Promise<unknown>) => {
    setBusy(true)
    setError(null)
    try { await fn(); onChange() } catch (e) { setError(unwrapError(e).message) } finally { setBusy(false) }
  }

  return (
    <View style={styles.card}>
      <Text style={styles.title}>{season.name}</Text>
      <Text style={styles.muted}>{season.city} · {formatDay(season.starts_at, lang)} — {formatDay(season.ends_at, lang)}</Text>
      <Text style={styles.badge}>{t(`league.status_${season.status}`)}</Text>

      {season.status === "registration" && (
        <>
          <Text style={{ marginTop: 10 }}>{t("league.signed_up", { count: season.entries_count })}</Text>
          {season.my_entry && <Text style={[styles.muted, { marginTop: 4 }]}>{t("league.you_are_in", { size: season.division_size })}</Text>}
          <Pressable
            style={[season.my_entry ? styles.secondaryBtn : styles.primaryBtn, busy && { opacity: 0.5 }]}
            disabled={busy}
            onPress={() => act(() => (season.my_entry ? leaveLeagueSeason(season.id) : joinLeagueSeason(season.id)))}
          >
            <Text style={season.my_entry ? styles.secondaryBtnText : styles.primaryBtnText}>
              {t(season.my_entry ? "league.leave" : "league.join")}
            </Text>
          </Pressable>
        </>
      )}

      {season.status === "finished" && season.my_entry?.final_place && mine && (
        <Text style={{ marginTop: 10, fontWeight: "600" }}>
          🏆 {t("league.place_final", { place: season.my_entry.final_place, players: mine.standings.length, division: mine.name })}
        </Text>
      )}

      {season.status === "active" && mine && (
        <Pressable onPress={() => router.push("/challenges" as Href)} style={{ marginTop: 10 }}>
          <Text>{t("league.deadline", { date: formatDay(season.ends_at, lang) })} <Text style={{ color: colors.hotText, fontWeight: "600" }}>{t("league.my_games")}</Text></Text>
        </Pressable>
      )}

      {mine && season.status !== "registration" && <SeasonRecap seasonId={season.id} />}
      {mine && (
        <View style={{ marginTop: 12 }}>
          <Text style={styles.sub}>{t("league.division", { name: mine.name })} · {t("league.your_division")}</Text>
          <Standings rows={mine.standings} userId={userId} />
        </View>
      )}

      {others.length > 0 && (
        <View style={{ marginTop: 12 }}>
          <Pressable onPress={() => setShowOthers(!showOthers)}>
            <Text style={styles.muted}>{showOthers || !mine ? "▾" : "▸"} {t("league.other_divisions")}</Text>
          </Pressable>
          {(showOthers || !mine) && others.map((d) => (
            <View key={d.id} style={{ marginTop: 10 }}>
              <Text style={styles.sub}>{t("league.division", { name: d.name })}</Text>
              <Standings rows={d.standings} userId={userId} />
            </View>
          ))}
        </View>
      )}

      {season.divisions.length > 0 && <Text style={[styles.muted, { fontSize: 11, marginTop: 10 }]}>{t("league.scoring")}</Text>}
    </View>
  )
}

// Narrow on purpose: place, name, played, wins–losses, sets, points.
function Standings({ rows, userId }: { rows: LeagueStandingRow[]; userId: number }) {
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  return (
    <View>
      <View style={[styles.row, styles.head]}>
        <Text style={[styles.cPlace, styles.headText]}>#</Text>
        <Text style={[styles.cName, styles.headText]}>{t("league.col_player")}</Text>
        <Text style={[styles.cNum, styles.headText]}>{t("league.col_played")}</Text>
        <Text style={[styles.cWide, styles.headText]}>{t("league.col_wins")}–{t("league.col_losses")}</Text>
        <Text style={[styles.cWide, styles.headText]}>{t("league.col_sets")}</Text>
        <Text style={[styles.cNum, styles.headText]}>{t("league.col_points")}</Text>
      </View>
      {rows.map((r) => (
        <View key={r.user.id} style={[styles.row, r.user.id === userId && styles.meRow]}>
          <Text style={[styles.cPlace, styles.muted]}>{r.place}</Text>
          <Text
            style={[styles.cName, r.user.deleted && styles.muted]}
            numberOfLines={1}
            onPress={r.user.deleted ? undefined : () => router.push(`/players/${r.user.id}` as Href)}
          >
            {r.user.full_name || "—"}
          </Text>
          <Text style={styles.cNum}>{r.played}</Text>
          <Text style={styles.cWide}>{r.wins}–{r.losses}</Text>
          <Text style={styles.cWide}>{r.sets_won}:{r.sets_lost}</Text>
          <Text style={[styles.cNum, { fontWeight: "700" }]}>{r.points}</Text>
        </View>
      ))}
    </View>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  lead: { fontSize: 13, color: colors.muted, lineHeight: 19 },
  card: { backgroundColor: colors.surface, borderRadius: 10, padding: 14, borderWidth: 1, borderColor: colors.line },
  title: { fontSize: 17, fontWeight: "700" },
  sub: { fontSize: 13, fontWeight: "600", marginBottom: 4 },
  muted: { color: colors.muted, fontSize: 13 },
  badge: { alignSelf: "flex-start", marginTop: 6, backgroundColor: colors.surface2, color: colors.text, fontSize: 11, fontWeight: "600", paddingHorizontal: 8, paddingVertical: 2, borderRadius: 999, overflow: "hidden" },
  error: { color: colors.loss },
  primaryBtn: { backgroundColor: colors.hot, padding: 12, borderRadius: 8, alignItems: "center", marginTop: 12 },
  primaryBtnText: { color: colors.hotInk, fontWeight: "600" },
  secondaryBtn: { backgroundColor: colors.surface2, padding: 12, borderRadius: 8, alignItems: "center", marginTop: 12 },
  secondaryBtnText: { color: colors.text, fontWeight: "600" },
  row: { flexDirection: "row", alignItems: "center", paddingVertical: 6, borderTopWidth: 1, borderTopColor: colors.line },
  head: { borderTopWidth: 0 },
  headText: { color: colors.muted, fontSize: 11 },
  meRow: { backgroundColor: colors.hotSoft },
  cPlace: { width: 22, fontVariant: ["tabular-nums"] },
  cName: { flex: 1, paddingRight: 6, fontSize: 13 },
  cNum: { width: 40, textAlign: "right", fontVariant: ["tabular-nums"], fontSize: 13 },
  cWide: { width: 48, textAlign: "right", fontVariant: ["tabular-nums"], fontSize: 13 },
})
