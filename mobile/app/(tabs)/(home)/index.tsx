import { useEffect, useMemo, useState } from "react"
import { FlatList, Platform, RefreshControl, ScrollView, StyleSheet, View } from "react-native"
import { useSafeAreaInsets } from "react-native-safe-area-context"
import { Pressable } from "../../../components/Pressable"
import { router } from "expo-router"
import { useTranslation } from "react-i18next"
import { type CityOption, listCities } from "../../../lib/api"
import { $api, type Ok, type Schemas } from "../../../lib/client"
import { useAuth } from "../../../lib/auth"
import Glyph from "../../../components/Glyph"
import Avatar from "../../../components/Avatar"
import Ladders from "../../../components/Ladders"
import OfflineBanner from "../../../components/OfflineBanner"
import { cacheEpoch, readCache, writeCache } from "../../../lib/offline"
import { Text } from "../../../components/Text"
import { ntrpText, fmtRating } from "../../../lib/ntrp"
import { fonts, type Palette, usePalette, useStyles } from "../../../lib/theme"
import { useLargeText } from "../../../lib/largeText"

type Tab = "rating" | "ladder" | "newcomers"
type PlayerListItem = Schemas["PlayerListItem"]
type Standing = NonNullable<Schemas["Standing"]>

// The rating per direction A («Ночной корт»), as on the web: a podium for the
// top three, the table, the viewer's own place pinned to the bottom with the
// gap to the next place and who is catching them up (meta.you from the API).
// No ▲▼ yet: there is no weekly snapshot to compare with, and an arrow made up
// on the phone would be a lie.
export default function Leaderboard() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const styles = useStyles(makeStyles)
  const [tab, setTab] = useState<Tab>("rating")
  const [refreshing, setRefreshing] = useState(false)
  const [city, setCity] = useState("")
  const [cities, setCities] = useState<CityOption[]>([])
  const [myLevel, setMyLevel] = useState(false)
  // Very large system text: three columns of podium and a plaque pinned over
  // the list leave no room for either, so both become part of the list.
  const large = useLargeText()

  const mine = user?.ratings.find((r) => r.sport_slug === "tennis")
  const level = myLevel ? mine?.ntrp ?? undefined : undefined

  // Through the generated client and TanStack Query: a change of tab, city
  // or level is a new query, and coming back to one shows the cached table
  // at once while it refreshes.
  const players$ = $api.useQuery(
    "get",
    "/players",
    {
      params: {
        query: {
          sport: "tennis",
          city: city || undefined,
          level,
          standing: tab === "newcomers" ? "calibrating" : "ranked",
          per_page: 100,
        },
      },
    },
    { enabled: tab !== "ladder", placeholderData: (previous) => previous },
  )
  // The table as it was last seen, for when it cannot be fetched.
  const cacheKey = `rating-${tab}-${city}-${level ?? ""}`
  const kept = useMemo(() => readCache<Ok<"/players", "get">>(cacheKey), [cacheKey])
  // While another filter's table is still standing in, this one's own copy wins.
  const res = (players$.isPlaceholderData ? (kept ?? players$.data) : (players$.data ?? kept)) ?? undefined
  const loading = players$.isPending && !res && tab !== "ladder"
  const fresh = players$.isPlaceholderData ? undefined : players$.data
  useEffect(() => {
    if (fresh) writeCache(cacheKey, fresh, cacheEpoch())
  }, [fresh, cacheKey])

  useEffect(() => {
    listCities().then((r) => setCities(r.cities)).catch(() => setCities([]))
  }, [])

  const onRefresh = async () => {
    setRefreshing(true)
    try { await players$.refetch() } finally { setRefreshing(false) }
  }

  const players = res?.players ?? []
  const you = res?.meta.you ?? null
  const calibrating = res?.meta.calibrating
  const podium = !large && tab === "rating" && players.length >= 3 ? players.slice(0, 3) : []
  const rows = podium.length ? players.slice(3) : players

  const own = tab === "rating" && user ? (you ? <YouBar you={you} name={user.first_name} /> : mine?.provisional ? <CalibratingBar count={mine.matches_to_calibrate} /> : null) : null

  const header = (
    <View>
      <OfflineBanner onRetry={onRefresh} />
      {/* The competitions side by side, chips that scroll sideways: «Жаңадан
          келгендер» does not fit a phone beside three others. */}
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
        <Chip on={tab === "rating"} label={t("sections.rating")} onPress={() => setTab("rating")} />
        <Chip on={tab === "ladder"} label={t("sections.ladder")} onPress={() => setTab("ladder")} />
        <Chip on={false} label={t("sections.league")} onPress={() => router.push("/league")} />
        <Chip
          on={tab === "newcomers"}
          label={calibrating ? `${t("sections.newcomers")} · ${calibrating}` : t("sections.newcomers")}
          onPress={() => setTab("newcomers")}
        />
      </ScrollView>
      {tab !== "ladder" && (
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
          <Chip on={!city && !myLevel} label={t("board.all")} onPress={() => { setCity(""); setMyLevel(false) }} />
          {mine?.ntrp && <Chip on={myLevel} label={t("board.my_level")} onPress={() => setMyLevel(!myLevel)} />}
          {cities.map((c) => (
            <Chip key={c.value} on={city === c.value} label={c.label} onPress={() => setCity(city === c.value ? "" : c.value)} />
          ))}
        </ScrollView>
      )}
      {tab === "newcomers" && <Text style={styles.hint}>{t("board.newcomers_hint")}</Text>}
      {podium.length > 0 && <Podium players={podium} />}
      {large && own}
    </View>
  )

  // One list for every state, and nothing around it: iOS ties the header to the
  // screen's first scroll view, and a view swapped in after loading left the
  // list sliding under a header that did not know about it.
  const ladder = tab === "ladder"
  return (
    <>
      <FlatList
        style={styles.screen}
        contentInsetAdjustmentBehavior="automatic"
        data={ladder || loading ? [] : rows}
        keyExtractor={(p) => String(p.user.id)}
        ListHeaderComponent={header}
        ListFooterComponent={ladder ? <View style={{ paddingHorizontal: 16 }}><Ladders /></View> : undefined}
        ListEmptyComponent={
          ladder || (!loading && podium.length) ? undefined : loading ? (
            <View style={styles.center}><Text style={styles.muted}>{t("common.loading")}</Text></View>
          ) : (
            <View style={styles.emptyBox}>
              <Text style={styles.muted}>
                {/* 5 is Rating::PROVISIONAL_AFTER. */}
                {tab === "rating" && calibrating ? t("board.ranked_empty", { count: 5 }) : t("leaderboard.empty")}
              </Text>
              {tab === "rating" && !!calibrating && (
                <Pressable style={styles.cta} onPress={() => setTab("newcomers")} accessibilityRole="button">
                  <Text style={styles.ctaText}>{t("board.see_newcomers")}</Text>
                </Pressable>
              )}
            </View>
          )
        }
        refreshControl={ladder ? undefined : <RefreshControl refreshing={refreshing} onRefresh={onRefresh} />}
        contentContainerStyle={{ paddingBottom: !large && !ladder && (you || mine?.provisional) ? 110 : 24 }}
        renderItem={({ item, index }) => <Row p={item} me={item.user.id === user?.id} first={index === 0} last={index === rows.length - 1} />}
      />
      {!large && own}
    </>
  )
}

// iOS draws the tab bar over the screen, and tells each tab how tall it is
// through its safe area; Android keeps the screen above its own bar.
function useTabBarInset() {
  const insets = useSafeAreaInsets()
  return Platform.OS === "ios" ? insets.bottom : 0
}

function Chip({ on, label, onPress }: { on: boolean; label: string; onPress: () => void }) {
  const styles = useStyles(makeStyles)
  return (
    <Pressable style={[styles.chip, on && styles.chipOn]} onPress={onPress} accessibilityRole="button" accessibilityState={{ selected: on }}>
      <Text style={[styles.chipText, on && styles.chipTextOn]}>{label}</Text>
    </Pressable>
  )
}

function Podium({ players }: { players: PlayerListItem[] }) {
  const { t } = useTranslation()
  const styles = useStyles(makeStyles)
  const colors = usePalette()
  // Second, first, third: the champion stands in the middle.
  const order = [players[1], players[0], players[2]]
  return (
    <View style={styles.podium}>
      {order.map((p) => {
        const first = p.rank === 1
        return (
          <Pressable key={p.user.id} style={[styles.pod, first && styles.podFirst]} onPress={() => router.push(`/players/${p.user.id}`)}>
            <Text style={[styles.podRank, first && { color: colors.win }]}>#{p.rank}</Text>
            {first && <Text style={[styles.champion, { color: colors.win }]}>{t("board.champion")}</Text>}
            <View style={{ marginVertical: 8 }}>
              <Avatar user={p.user} size={first ? 60 : 48} ring={first ? colors.ball : undefined} />
            </View>
            <Text style={styles.podName} numberOfLines={2}>{p.user.full_name || "—"}</Text>
            <Text style={[styles.podScore, first && { color: colors.win, fontSize: 22 }]}>{fmtRating(p.score)}</Text>
          </Pressable>
        )
      })}
    </View>
  )
}

function Row({ p, me, first, last }: { p: PlayerListItem; me: boolean; first: boolean; last: boolean }) {
  const { t } = useTranslation()
  const styles = useStyles(makeStyles)
  const colors = usePalette()
  const large = useLargeText()
  const score = p.provisional ? (
    <Text style={[styles.calibrating, large && styles.under]}>{t("rating.calibrating")}</Text>
  ) : (
    <Text style={[styles.score, large && styles.under]}>{fmtRating(p.score)}</Text>
  )
  const sub = p.provisional && p.level
    ? [ntrpText(t, p.level, true), t("rating.calibrating_hint", { count: p.matches_to_calibrate })].join(" · ")
    : [p.user.district || p.user.city, t("leaderboard.matches_count", { count: p.matches_played })].filter(Boolean).join(" · ")
  // Spelled out: built from the children, the label takes in the icon, which
  // VoiceOver reads as a private-use symbol.
  return (
    <Pressable accessibilityLabel={[p.rank, p.user.full_name, p.even_match ? t("players.even_match") : null, sub, p.provisional ? t("rating.calibrating") : fmtRating(p.score)].filter((part) => part != null && part !== "").join(", ")} style={[styles.row, large && styles.stacked, !first && styles.rowLine, first && styles.rowFirst, last && styles.rowLast, me && { backgroundColor: colors.ballSoft }]} onPress={() => router.push(`/players/${p.user.id}`)}>
      {/* At the largest sizes the name takes the whole width, under the rank
          and the face: beside them long words broke in the middle. */}
      <View style={styles.lead}>
        <Text style={styles.rank}>{p.rank ?? "—"}</Text>
        <Avatar user={p.user} size={40} />
      </View>
      <View style={large ? styles.full : styles.rest}>
        <Text style={styles.name}>{p.user.full_name || "—"}</Text>
        {p.even_match && (
          <View style={styles.even}>
            <Glyph name="balance" size={12} color={colors.win} />
            <Text style={styles.evenText}>{t("players.even_match")}</Text>
          </View>
        )}
        <Text style={styles.sub} numberOfLines={large ? undefined : 1}>{sub}</Text>
        {large && score}
      </View>
      {!large && score}
    </Pressable>
  )
}

function YouBar({ you, name }: { you: Standing; name: string | null }) {
  const { t } = useTranslation()
  const styles = useStyles(makeStyles)
  const large = useLargeText()
  const bar = useTabBarInset()
  return (
    <View style={large ? styles.youInline : [styles.youWrap, { bottom: 12 + bar }]} pointerEvents="box-none">
      {/* A column at the largest sizes: between the rank and the score the
          name was left one letter wide. */}
      <View style={[styles.you, large && styles.stacked]}>
        <Text style={styles.youRank}>{large ? `#${you.rank}` : you.rank}</Text>
        <View style={large ? styles.full : styles.rest}>
          <Text style={styles.youName} numberOfLines={large ? undefined : 1}>{[t("board.you"), name].filter(Boolean).join(" · ")}</Text>
          <Text style={styles.youLine}>
            {you.ahead ? t("board.to_next", { rank: you.ahead.rank, gap: you.ahead.gap.toFixed(2) }) : t("board.top")}
          </Text>
          {you.behind && (
            <Text style={styles.youLine} numberOfLines={large ? undefined : 1}>
              {t("board.chaser", { name: you.behind.user.first_name || you.behind.user.full_name, gap: you.behind.gap.toFixed(2) })}
            </Text>
          )}
        </View>
        <Text style={styles.youScore}>{fmtRating(you.score)}</Text>
      </View>
    </View>
  )
}

function CalibratingBar({ count }: { count: number }) {
  const { t } = useTranslation()
  const styles = useStyles(makeStyles)
  const large = useLargeText()
  const bar = useTabBarInset()
  return (
    <View style={large ? styles.youInline : [styles.youWrap, { bottom: 12 + bar }]} pointerEvents="box-none">
      <View style={styles.calBar}>
        <Text style={{ fontSize: 13 }}>
          <Text style={{ fontWeight: "700" }}>{t("board.you")}</Text> · {t("rating.calibrating_hint_self", { count })}
        </Text>
      </View>
    </View>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  screen: { flex: 1, backgroundColor: colors.bg },
  center: { paddingVertical: 32, alignItems: "center" },
  muted: { color: colors.muted, textAlign: "center", lineHeight: 20 },
  chipRow: { flexDirection: "row", gap: 8, paddingHorizontal: 16, paddingTop: 12 },
  chip: { paddingHorizontal: 14, minHeight: 36, justifyContent: "center", borderRadius: 999, borderWidth: 1, borderColor: colors.line },
  chipOn: { backgroundColor: colors.text, borderColor: colors.text },
  chipText: { color: colors.muted, fontSize: 13, fontWeight: "600" },
  chipTextOn: { color: colors.bg },
  hint: { color: colors.muted, fontSize: 13, lineHeight: 18, paddingHorizontal: 16, paddingTop: 12 },
  podium: { flexDirection: "row", alignItems: "flex-end", gap: 8, paddingHorizontal: 16, paddingTop: 16, paddingBottom: 8 },
  pod: { flex: 1, alignItems: "center", backgroundColor: colors.surface, borderColor: colors.line, borderWidth: 1, borderRadius: 18, paddingTop: 12, paddingBottom: 12, paddingHorizontal: 6 },
  podFirst: { flex: 1.15, backgroundColor: colors.ballSoft, borderColor: colors.ball, paddingTop: 16 },
  podRank: { fontFamily: fonts.displayHeavy, fontSize: 13, color: colors.muted },
  champion: { fontSize: 10, fontWeight: "700", textTransform: "uppercase", letterSpacing: 0.4 },
  podName: { fontSize: 13, fontWeight: "600", textAlign: "center", lineHeight: 16 },
  podScore: { fontFamily: fonts.display, fontSize: 18, marginTop: 6 },
  row: { flexDirection: "row", alignItems: "center", paddingHorizontal: 16, paddingVertical: 12, gap: 12, backgroundColor: colors.surface, marginHorizontal: 16 },
  rowFirst: { borderTopLeftRadius: 18, borderTopRightRadius: 18, marginTop: 8 },
  rowLast: { borderBottomLeftRadius: 18, borderBottomRightRadius: 18 },
  rowLine: { borderTopWidth: 1, borderTopColor: colors.line },
  under: { alignSelf: "flex-start", marginTop: 4 },
  lead: { flexDirection: "row", alignItems: "center", gap: 12 },
  stacked: { flexDirection: "column", alignItems: "flex-start", gap: 4 },
  rest: { flex: 1, minWidth: 0 },
  full: { alignSelf: "stretch" },
  rank: { minWidth: 26, textAlign: "center", color: colors.muted, fontFamily: fonts.display, fontSize: 15 },
  name: { fontSize: 15, fontWeight: "600" },
  even: { flexDirection: "row", alignItems: "center", gap: 4, alignSelf: "flex-start", backgroundColor: colors.ballSoft, borderRadius: 6, paddingHorizontal: 6, paddingVertical: 2, marginTop: 2 },
  evenText: { color: colors.win, fontSize: 11, fontWeight: "700", flexShrink: 1 },
  sub: { fontSize: 12, color: colors.muted, marginTop: 2 },
  score: { fontFamily: fonts.display, fontSize: 18 },
  calibrating: { fontSize: 12, fontWeight: "600", color: colors.muted, backgroundColor: colors.surface2, borderRadius: 999, paddingHorizontal: 8, paddingVertical: 3, overflow: "hidden" },
  emptyBox: { margin: 16, padding: 20, borderRadius: 18, borderWidth: 1, borderColor: colors.line, backgroundColor: colors.surface, gap: 12, alignItems: "center" },
  cta: { backgroundColor: colors.hot, borderRadius: 12, paddingHorizontal: 16, paddingVertical: 10 },
  ctaText: { color: colors.hotInk, fontWeight: "700" },
  youWrap: { position: "absolute", left: 12, right: 12 },
  youInline: { marginHorizontal: 12, marginTop: 12 },
  you: { flexDirection: "row", alignItems: "center", gap: 12, backgroundColor: colors.ball, borderRadius: 18, paddingHorizontal: 16, paddingVertical: 12 },
  youRank: { fontFamily: fonts.displayHeavy, fontSize: 20, color: colors.ballInk },
  youName: { fontSize: 15, fontWeight: "700", color: colors.ballInk },
  youLine: { fontSize: 12, color: colors.ballInk, opacity: 0.8 },
  youScore: { fontFamily: fonts.displayHeavy, fontSize: 22, color: colors.ballInk },
  calBar: { backgroundColor: colors.surface, borderColor: colors.line, borderWidth: 1, borderRadius: 18, paddingHorizontal: 16, paddingVertical: 12 },
})
