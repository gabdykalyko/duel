import { useCallback, useEffect, useMemo, useState } from "react"
import { RefreshControl, ScrollView, SectionList, StyleSheet, View } from "react-native"
import { Pressable } from "../../../components/Pressable"
import { Text, TextInput } from "../../../components/Text"
import { router, useFocusEffect } from "expo-router"
import { useTranslation } from "react-i18next"
import Avatar from "../../../components/Avatar"
import {
  type CityOption,
  type Court,
  type FeedFilters,
  listCities,
  listCourts,
  listOpenGames,
  type OpenGame,
  respondToOpenGame,
  unwrapError,
  withdrawOpenGame,
} from "../../../lib/api"
import { useAuth } from "../../../lib/auth"
import { confirmDestructive, notify } from "../../../lib/confirm"
import FeedFilterBar from "../../../components/FeedFilterBar"
import { filtersActive, loadFilters, locate, NO_FILTERS, saveFilters } from "../../../lib/feedFilters"
import Glyph from "../../../components/Glyph"
import { ntrpText, fmtRating } from "../../../lib/ntrp"
import OfflineBanner from "../../../components/OfflineBanner"
import { cacheEpoch, readCache, writeCache } from "../../../lib/offline"
import { usePalette, useStyles, type Palette } from "../../../lib/theme"

function dayKey(d: Date) {
  return `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`
}

export default function Games() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t, i18n } = useTranslation()
  const lang = i18n.resolvedLanguage || "ru"
  const { user } = useAuth()
  const [city, setCity] = useState(user?.city ?? "")
  const [cities, setCities] = useState<CityOption[]>([])
  // What was here last time, until the feed answers (or instead, offline).
  const [kept] = useState(() => readCache<{ feed: OpenGame[]; own: OpenGame[] }>("games"))
  const [games, setGames] = useState<OpenGame[]>(kept?.feed ?? [])
  const [mine, setMine] = useState<OpenGame[]>(kept?.own ?? [])
  const [loading, setLoading] = useState(!kept)
  const [refreshing, setRefreshing] = useState(false)
  const [filters, setFilters] = useState<FeedFilters>(NO_FILTERS)
  const [courts, setCourts] = useState<Court[]>([])
  const [locating, setLocating] = useState(false)
  const [notice, setNotice] = useState<string | null>(null)

  const load = useCallback(async () => {
    const asked = cacheEpoch()
    const [feed, own] = await Promise.all([listOpenGames({ city, filters }), listOpenGames({ mine: true })])
    setGames(feed)
    setMine(own)
    writeCache("games", { feed, own }, asked)
  }, [city, filters])

  useEffect(() => {
    listCities().then((r) => setCities(r.cities)).catch(() => setCities([]))
    // Last time's filters; "near me" looks the place up again rather than
    // remembering it.
    loadFilters().then(async (saved) => {
      setFilters({ ...saved, near: null })
      if (!saved.near) return
      setLocating(true)
      const here = await locate()
      setLocating(false)
      if (here) setFilters((f) => ({ ...f, near: here }))
    })
  }, [])

  useEffect(() => {
    listCourts(city || undefined).then(setCourts).catch(() => setCourts([]))
  }, [city])

  const changeFilters = (f: FeedFilters) => {
    setFilters(f)
    saveFilters(f)
  }

  const onNear = async (on: boolean) => {
    setNotice(null)
    if (!on) return changeFilters({ ...filters, near: null })
    setLocating(true)
    const here = await locate()
    setLocating(false)
    if (!here) {
      setNotice(t("feed.near_denied"))
      return changeFilters({ ...filters, near: null })
    }
    changeFilters({ ...filters, near: here })
  }

  // Back from the posting form, the new one should already be there.
  useFocusEffect(
    useCallback(() => {
      load().catch(() => {}).finally(() => setLoading(false))
    }, [load]),
  )

  const onRefresh = async () => {
    setRefreshing(true)
    try { await load() } catch { /* transient */ } finally { setRefreshing(false) }
  }

  // "Today", "Tomorrow", then the date — how people actually say when.
  const sections = useMemo(() => {
    const today = new Date()
    const tomorrow = new Date()
    tomorrow.setDate(today.getDate() + 1)
    const label = (d: Date) => {
      if (dayKey(d) === dayKey(today)) return t("challenges.today")
      if (dayKey(d) === dayKey(tomorrow)) return t("challenges.tomorrow")
      const s = d.toLocaleDateString(lang, { weekday: "long", day: "numeric", month: "long" })
      return s.charAt(0).toUpperCase() + s.slice(1)
    }
    // Nearest first is one list, not days: each card says its own day.
    if (filters.near) return games.length ? [{ key: "near", title: t("feed.near"), data: games }] : []
    const out: { key: string; title: string; data: OpenGame[] }[] = []
    for (const g of games) {
      const d = new Date(g.starts_at)
      const key = dayKey(d)
      const last = out[out.length - 1]
      if (last?.key === key) last.data.push(g)
      else out.push({ key, title: label(d), data: [g] })
    }
    return out
  }, [games, lang, t, filters.near])

  const header = (
    <View>
      <OfflineBanner onRetry={onRefresh} />
      <View style={styles.intro}>
        {/* How the page works, while there is nothing to read; once there are
            postings it only pushes the first one down the screen. */}
        {games.length === 0 && <Text style={styles.lead}>{t("games.lead")}</Text>}
        <Pressable style={styles.primaryBtn} onPress={() => router.push("/games/new")}>
          <Text style={styles.primaryBtnText}>{t("games.post")}</Text>
        </Pressable>
      </View>

      {mine.length > 0 && (
        <View style={{ paddingHorizontal: 12, paddingBottom: 8, gap: 8 }}>
          <Text style={styles.sectionTitle}>{t("games.mine")}</Text>
          {mine.map((g) => (
            <MyGameCard key={g.id} game={g} onChange={load} />
          ))}
        </View>
      )}

      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
        <Pressable style={[styles.chip, city === "" && styles.chipActive]} onPress={() => setCity("")} accessibilityState={{ selected: city === "" }}>
          <Text style={city === "" ? styles.chipActiveText : styles.chipText}>{t("games.all_cities")}</Text>
        </Pressable>
        {cities.map((c) => (
          <Pressable
            key={c.value}
            style={[styles.chip, city === c.value && styles.chipActive]}
            accessibilityState={{ selected: city === c.value }}
            onPress={() => setCity(city === c.value ? "" : c.value)}
          >
            <Text style={city === c.value ? styles.chipActiveText : styles.chipText}>{c.label}</Text>
          </Pressable>
        ))}
      </ScrollView>
      <View style={{ paddingHorizontal: 12 }}>
        <FeedFilterBar value={filters} onChange={changeFilters} onNear={onNear} courts={courts} locating={locating} />
        {notice && <Text style={{ color: colors.loss, fontSize: 13, marginBottom: 6 }}>{notice}</Text>}
      </View>
    </View>
  )

  if (loading) return <View style={styles.center}><Text>{t("common.loading")}</Text></View>

  return (
    <SectionList
      contentInsetAdjustmentBehavior="automatic"
      automaticallyAdjustKeyboardInsets
      style={{ flex: 1, backgroundColor: colors.bg }}
      sections={sections}
      keyExtractor={(g) => String(g.id)}
      keyboardShouldPersistTaps="handled"
      stickySectionHeadersEnabled={false}
      refreshControl={<RefreshControl refreshing={refreshing} onRefresh={onRefresh} />}
      ListHeaderComponent={header}
      ListEmptyComponent={
        filtersActive(filters) ? (
          <View style={styles.empty}><Text style={{ textAlign: "center" }}>{t("feed.empty")}</Text></View>
        ) : (
          <View style={styles.empty}>
            <Text style={{ fontWeight: "600" }}>{t("games.empty")}</Text>
            <Text style={{ color: colors.muted, textAlign: "center", marginTop: 6 }}>{t("games.empty_hint")}</Text>
          </View>
        )
      }
      renderSectionHeader={({ section }) => <Text style={[styles.sectionTitle, { paddingHorizontal: 12, paddingTop: 12 }]}>{section.title}</Text>}
      renderItem={({ item }) => <GameCard game={item} onChange={load} near={!!filters.near} />}
      contentContainerStyle={{ paddingBottom: 24 }}
    />
  )
}

// "Уровень: средний – продвинутый", or nothing when open both ways.
function levelRangeText(game: OpenGame, t: (key: string, opts?: Record<string, unknown>) => string): string {
  const { min_level: min, max_level: max } = game
  if (!min && !max) return ""
  const text =
    min && max ? t("levels.ntrp", { level: min === max ? min : `${min}–${max}` })
      : min ? t("games.level_from_only", { level: t("levels.ntrp", { level: min }) })
      : t("games.level_to_only", { level: t("levels.ntrp", { level: max }) })
  return `${t("games.level_label")}: ${text}`
}

function GameCard({ game, onChange, near }: { game: OpenGame; onChange: () => Promise<void>; near: boolean }) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t, i18n } = useTranslation()
  const lang = i18n.resolvedLanguage || "ru"
  const [answering, setAnswering] = useState(false)
  const [message, setMessage] = useState("")
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const r = game.author_rating

  const send = async () => {
    setSubmitting(true)
    setError(null)
    try {
      await respondToOpenGame(game.id, message)
      setAnswering(false)
      await onChange()
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <View style={styles.card}>
      <View style={{ flexDirection: "row", gap: 12, alignItems: "flex-start" }}>
        <Text style={styles.time} numberOfLines={1}>{new Date(game.starts_at).toLocaleTimeString(lang, { hour: "2-digit", minute: "2-digit" })}</Text>
        <View style={{ flex: 1 }}>
          <Pressable style={{ flexDirection: "row", gap: 10, alignItems: "center" }} onPress={() => router.push(`/players/${game.author.id}`)}>
            <Avatar user={game.author} size={36} />
            <View style={{ flex: 1 }}>
              <Text style={styles.name}>{game.author.full_name || "—"}</Text>
              <Text style={styles.meta}>
                {r.provisional ? t("rating.calibrating", { defaultValue: "Calibrating" }) : fmtRating(r.score)}
                {r.provisional && r.level ? ` · ${ntrpText(t, r.level, true)}` : ""}
              </Text>
            </View>
          </Pressable>
          <Text style={styles.body}>
            <Glyph name="location-outline" color={colors.muted} /> {game.location}
            {near ? ` · ${game.distance_km == null ? t("feed.km_unknown") : t("feed.km", { km: game.distance_km.toLocaleString(lang, { maximumFractionDigits: 1 }) })}` : ""}
            {near ? ` · ${new Date(game.starts_at).toLocaleDateString(lang, { weekday: "short", day: "numeric", month: "short" })}` : ""}
          </Text>
          {(game.min_level || game.max_level || game.even_match) && (
            <Text
              // Spelled out, without the icon VoiceOver would read as a symbol.
              accessibilityLabel={[levelRangeText(game, t), game.fits_my_level === false ? t("games.out_of_range") : "", game.even_match ? t("players.even_match") : ""].filter(Boolean).join(", ")}
              style={{ fontSize: 12, marginTop: 4, color: colors.muted }}
            >
              {levelRangeText(game, t)}
              {game.fits_my_level === false ? ` · ${t("games.out_of_range")}` : ""}
              {game.even_match ? <Text style={{ color: colors.win, fontWeight: "600" }}>{(game.min_level || game.max_level) ? "   " : ""}<Glyph name="balance" size={12} color={colors.win} /> {t("players.even_match")}</Text> : null}
            </Text>
          )}
          {!game.rated && <Text style={{ fontSize: 12, fontWeight: "600", color: colors.muted }}>{t("rated.friendly_tag")}</Text>}
          {game.note ? <Text style={[styles.body, { color: colors.muted }]}>{game.note}</Text> : null}
          {game.pending_responses > 0 && !game.my_response && (
            <Text style={styles.meta}>{t("games.responses", { count: game.pending_responses })}</Text>
          )}
        </View>
      </View>

      {game.my_response ? (
        <Pressable onPress={() => router.push("/challenges")} style={{ marginTop: 10 }}>
          <Text style={styles.link}>
            {t(game.my_response.status === "accepted" ? "games.you_are_playing" : "games.you_responded")}
          </Text>
        </Pressable>
      ) : answering ? (
        <View style={{ marginTop: 10, gap: 8 }}>
          <TextInput
            style={styles.input}
            placeholder={t("games.respond_placeholder")}
            value={message}
            onChangeText={setMessage}
            maxLength={500}
            autoFocus
          />
          {error && <Text style={styles.error}>{error}</Text>}
          <View style={{ flexDirection: "row", gap: 8, justifyContent: "flex-end" }}>
            <Pressable style={styles.secondaryBtn} onPress={() => setAnswering(false)}>
              <Text style={styles.secondaryBtnText}>{t("common.cancel", { defaultValue: "Cancel" })}</Text>
            </Pressable>
            <Pressable style={[styles.primaryBtn, submitting && { opacity: 0.5 }]} onPress={send} disabled={submitting}>
              <Text style={styles.primaryBtnText}>{submitting ? "…" : t("games.respond_send")}</Text>
            </Pressable>
          </View>
        </View>
      ) : (
        <Pressable style={[styles.primaryBtn, { marginTop: 10 }]} onPress={() => setAnswering(true)}>
          <Text style={styles.primaryBtnText}>{t("games.respond")}</Text>
        </Pressable>
      )}
    </View>
  )
}

function MyGameCard({ game, onChange }: { game: OpenGame; onChange: () => Promise<void> }) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t, i18n } = useTranslation()
  const lang = i18n.resolvedLanguage || "ru"
  const when = new Date(game.starts_at).toLocaleString(lang, { weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" })

  const withdraw = async () => {
    const ok = await confirmDestructive({
      title: "",
      message: t("games.withdraw_confirm"),
      confirmLabel: t("games.withdraw"),
      cancelLabel: t("common.cancel"),
    })
    if (!ok) return
    try {
      await withdrawOpenGame(game.id)
      await onChange()
    } catch (err) {
      notify(unwrapError(err).message)
    }
  }

  const status =
    game.state === "filled" ? t("games.filled")
      : game.pending_responses > 0 ? t("games.pick_from", { count: game.pending_responses })
        : t("games.no_responses_yet")

  return (
    <View style={[styles.card, { marginHorizontal: 0, backgroundColor: colors.hotSoft }]}>
      <Text style={{ fontWeight: "600" }}>{when} · {game.location}{game.rated ? "" : ` · ${t("rated.friendly_tag")}`}</Text>
      {game.note ? <Text style={styles.meta} numberOfLines={1}>{game.note}</Text> : null}
      <View style={{ flexDirection: "row", alignItems: "center", marginTop: 6, gap: 8 }}>
        <Pressable style={{ flex: 1 }} onPress={() => router.push("/challenges")} disabled={game.state === "open" && game.pending_responses === 0}>
          <Text style={game.state === "open" && game.pending_responses === 0 ? styles.meta : styles.link}>{status}</Text>
        </Pressable>
        {game.state === "open" && (
          <Pressable onPress={withdraw} hitSlop={8}>
            <Text style={{ color: colors.muted, fontSize: 13 }}>{t("games.withdraw")}</Text>
          </Pressable>
        )}
      </View>
    </View>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  center: { flex: 1, justifyContent: "center", alignItems: "center" },
  intro: { padding: 12, gap: 10 },
  lead: { fontSize: 13, color: colors.muted, lineHeight: 18 },
  sectionTitle: { fontSize: 13, fontWeight: "600", color: colors.muted },
  chipRow: { flexDirection: "row", gap: 6, paddingHorizontal: 12, paddingVertical: 4 },
  chip: { paddingHorizontal: 12, paddingVertical: 8, minHeight: 36, justifyContent: "center", borderRadius: 18, backgroundColor: colors.surface2 },
  chipActive: { backgroundColor: colors.hot },
  chipText: { color: colors.muted, fontSize: 12, fontWeight: "600" },
  chipActiveText: { color: colors.hotInk, fontSize: 12, fontWeight: "600" },
  empty: { padding: 32, alignItems: "center" },
  card: { backgroundColor: colors.surface, borderRadius: 12, padding: 14, marginHorizontal: 12, marginTop: 8, borderWidth: 1, borderColor: colors.line },
  time: { fontSize: 17, fontWeight: "700", minWidth: 58, fontVariant: ["tabular-nums"] },
  name: { fontSize: 15, fontWeight: "600" },
  meta: { fontSize: 12, color: colors.muted, marginTop: 2 },
  body: { fontSize: 14, marginTop: 6 },
  link: { fontSize: 13, color: colors.hotText, fontWeight: "600" },
  input: { backgroundColor: colors.surface, borderWidth: 1, borderColor: colors.line, borderRadius: 8, padding: 12, fontSize: 14 },
  error: { color: colors.loss },
  primaryBtn: { backgroundColor: colors.hot, padding: 12, borderRadius: 8, alignItems: "center" },
  primaryBtnText: { color: colors.hotInk, fontWeight: "600" },
  secondaryBtn: { backgroundColor: colors.surface2, padding: 12, borderRadius: 8, alignItems: "center" },
  secondaryBtnText: { color: colors.text, fontWeight: "600" },
})
