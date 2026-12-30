import { useCallback, useState } from "react"
import { ScrollView, StyleSheet, View } from "react-native"
import { Pressable } from "../../components/Pressable"
import { Text, TextInput } from "../../components/Text"
import { router, Stack, useFocusEffect, useLocalSearchParams, type Href } from "expo-router"
import { useTranslation } from "react-i18next"
import {
  type Arena,
  type ArenaGame,
  arenaCancelGame,
  arenaCheckIn,
  arenaFinish,
  arenaPause,
  arenaPausePlayer,
  arenaResult,
  arenaStart,
  getArena,
  parseSets,
  type PublicUser,
  unwrapError,
} from "../../lib/api"
import { arenaWhen } from "../../lib/arena"
import { confirmDestructive } from "../../lib/confirm"
import { useAuth } from "../../lib/auth"
import { usePalette, useStyles, type Palette } from "../../lib/theme"

// While an arena is on, courts change hands every few minutes; nobody should
// have to pull to refresh to learn they are on court 3.
const POLL_MS = 10_000

export default function ArenaScreen() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { id } = useLocalSearchParams<{ id: string }>()
  const { t, i18n } = useTranslation()
  const { user } = useAuth()
  const [arena, setArena] = useState<Arena | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  const load = useCallback(() => getArena(Number(id)).then(setArena).catch((e) => setError(unwrapError(e).message)), [id])
  useFocusEffect(useCallback(() => {
    load()
    const timer = setInterval(load, POLL_MS)
    return () => clearInterval(timer)
  }, [load]))

  const act = async (fn: () => Promise<Arena>) => {
    setBusy(true)
    setError(null)
    try { setArena(await fn()) } catch (e) { setError(unwrapError(e).message) } finally { setBusy(false) }
  }

  const ask = (message: string, label: string) =>
    confirmDestructive({ title: label, message, confirmLabel: label, cancelLabel: t("common.cancel") })

  if (!arena) {
    return (
      <View style={{ padding: 16 }}>
        <Stack.Screen options={{ title: t("arena.title") }} />
        {error ? <Text style={styles.error}>{error}</Text> : <Text style={styles.muted}>{t("common.loading")}</Text>}
      </View>
    )
  }
  const me = arena.me
  const open = arena.status !== "finished"

  return (
    <ScrollView automaticallyAdjustKeyboardInsets keyboardShouldPersistTaps="handled" contentInsetAdjustmentBehavior="automatic" style={{ flex: 1, backgroundColor: colors.bg }} contentContainerStyle={{ padding: 12, gap: 12 }}>
      <Stack.Screen options={{ title: arena.name }} />
      <View>
        <Text style={styles.muted}>{arenaWhen(arena, i18n.resolvedLanguage)} · {arena.location}</Text>
        <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 8, marginTop: 6, alignItems: "center" }}>
          <Text style={styles.badge}>{t(`arena.status_${arena.status}`)}</Text>
          <Text style={styles.small}>{t("arena.host", { name: arena.host.full_name || "—" })}</Text>
          <Text style={styles.small}>{t("arena.players", { count: arena.players_count })}</Text>
        </View>
        <Text style={[ styles.small, { marginTop: 6, lineHeight: 17 } ]}>{t("arena.rules")}</Text>
      </View>
      {error && <Text style={styles.error}>{error}</Text>}

      <View style={styles.card}>
        {arena.is_host ? (
          <Text style={styles.muted}>{t("arena.host_self")}</Text>
        ) : !me ? (
          open ? (
            <>
              <Text>{t("arena.check_in_hint")}</Text>
              <Pressable style={[ styles.primaryBtn, { marginTop: 10 } ]} disabled={busy} onPress={() => act(() => arenaCheckIn(arena.id))}>
                <Text style={styles.primaryBtnText}>{t("arena.check_in")}</Text>
              </Pressable>
            </>
          ) : <Text style={styles.muted}>{t("arena.status_finished")}</Text>
        ) : (
          <View style={{ gap: 8 }}>
            {me.final_place ? (
              <Text style={{ fontSize: 18, fontWeight: "700" }}>🏆 {t("arena.final_place", { place: me.final_place, players: arena.players_count })}</Text>
            ) : me.state === "playing" && me.court ? (
              <Text style={{ fontSize: 18, fontWeight: "700", color: colors.hotText }}>{t("arena.playing", { court: me.court, name: me.opponent?.full_name || "—" })}</Text>
            ) : me.state === "paused" ? (
              <Text>{t("arena.paused")}</Text>
            ) : open ? (
              <Text>{t("arena.waiting")}</Text>
            ) : null}
            <Text style={{ fontWeight: "600" }}>{t("arena.you", { points: me.points, wins: me.wins, losses: me.losses })}</Text>
            {me.on_fire && open && <Text style={{ color: colors.hotText }}>{t("arena.on_fire")}</Text>}
            {open && (
              me.state === "paused" ? (
                <Pressable style={styles.primaryBtn} disabled={busy} onPress={() => act(() => arenaPause(arena.id, false))}>
                  <Text style={styles.primaryBtnText}>{t("arena.resume")}</Text>
                </Pressable>
              ) : (
                <Pressable style={styles.secondaryBtn} disabled={busy} onPress={() => act(() => arenaPause(arena.id, true))}>
                  <Text style={styles.secondaryBtnText}>{t("arena.pause")}</Text>
                </Pressable>
              )
            )}
          </View>
        )}
      </View>

      {arena.is_host && open && (
        <View style={[ styles.card, { borderColor: colors.hot } ]}>
          <Text>{t("arena.host_panel")}</Text>
          {arena.status === "scheduled" && (
            <>
              <Pressable style={[ styles.primaryBtn, { marginTop: 10 } ]} disabled={busy} onPress={() => act(() => arenaStart(arena.id))}>
                <Text style={styles.primaryBtnText}>{t("arena.start")}</Text>
              </Pressable>
              <Pressable
                style={[ styles.secondaryBtn, { marginTop: 8 } ]}
                disabled={busy}
                onPress={async () => { if (await ask(t("arena.cancel_arena_confirm"), t("arena.cancel_arena"))) act(() => arenaFinish(arena.id)) }}
              >
                <Text style={styles.secondaryBtnText}>{t("arena.cancel_arena")}</Text>
              </Pressable>
            </>
          )}
          {arena.status === "running" && (
            <Pressable
              style={[ styles.primaryBtn, { marginTop: 10, backgroundColor: colors.loss } ]}
              disabled={busy}
              onPress={async () => { if (await ask(t("arena.finish_confirm"), t("arena.finish"))) act(() => arenaFinish(arena.id)) }}
            >
              <Text style={styles.primaryBtnText}>{t("arena.finish")}</Text>
            </Pressable>
          )}
        </View>
      )}

      {arena.status === "running" && arena.courts && (
        <View style={{ gap: 8 }}>
          <Text style={styles.heading}>{t("arena.courts")}</Text>
          {arena.courts.map((c) => (
            <View key={c.number} style={styles.card}>
              <Text style={{ fontWeight: "700" }}>{t("arena.court", { number: c.number })}</Text>
              {c.game ? (
                <>
                  <Text style={{ marginTop: 4 }}>{c.game.player1.full_name} — {c.game.player2.full_name}</Text>
                  {arena.is_host && (
                    <ScoreForm
                      key={c.game.id}
                      game={c.game}
                      busy={busy}
                      onRecord={(sets) => act(() => arenaResult(arena.id, c.game!.id, sets))}
                      onAbsent={async (p) => {
                        if (await ask(t("arena.absent_confirm", { name: p.full_name || "—" }), t("arena.absent", { name: p.full_name || "—" }))) {
                          act(() => arenaCancelGame(arena.id, c.game!.id, p.id))
                        }
                      }}
                      setError={setError}
                    />
                  )}
                </>
              ) : (
                <Text style={[ styles.muted, { marginTop: 4 } ]}>{t(c.taken ? "arena.court_taken" : "arena.court_free")}</Text>
              )}
            </View>
          ))}
        </View>
      )}

      {arena.standings && arena.standings.length > 0 && (
        <View style={{ gap: 8 }}>
          <Text style={styles.heading}>{t("arena.table")}</Text>
          <View style={styles.card}>
            {arena.standings.map((r) => (
              <View key={r.user.id} style={styles.row}>
                <Text style={styles.place}>{r.place}</Text>
                <Pressable style={{ flex: 1 }} onPress={() => router.push(`/players/${r.user.id}` as Href)}>
                  <Text style={{ fontWeight: r.user.id === user?.id ? "700" : "500" }} numberOfLines={1}>
                    {r.user.full_name || "—"}{r.on_fire && open ? " 🔥" : ""}
                  </Text>
                  <Text style={styles.small}>{r.wins}–{r.losses}{open ? ` · ${t(`arena.state_${r.state}`)}` : ""}</Text>
                </Pressable>
                {arena.is_host && open && (
                  <Pressable disabled={busy} onPress={() => act(() => arenaPausePlayer(arena.id, r.user.id, r.state !== "paused"))}>
                    <Text style={{ fontSize: 12, color: colors.hotText }}>{r.state === "paused" ? t("arena.resume") : t("arena.pause_player")}</Text>
                  </Pressable>
                )}
                <Text style={{ width: 32, textAlign: "right", fontWeight: "700" }}>{r.points}</Text>
              </View>
            ))}
          </View>
        </View>
      )}

      {arena.recent && arena.recent.length > 0 && (
        <View style={{ gap: 8 }}>
          <Text style={styles.heading}>{t("arena.recent")}</Text>
          <View style={styles.card}>
            {arena.recent.map((g) => {
              const p1won = g.winner_id === g.player1.id
              const [w, l] = p1won ? [ g.player1, g.player2 ] : [ g.player2, g.player1 ]
              const score = (g.sets ?? []).map(([ a, b ]) => (p1won ? `${a}:${b}` : `${b}:${a}`)).join(" ")
              return (
                <View key={g.id} style={[ styles.row, { justifyContent: "space-between" } ]}>
                  <Text style={{ flex: 1 }}><Text style={{ fontWeight: "600" }}>{w.full_name}</Text> — {l.full_name}</Text>
                  <Text style={styles.muted}>{score}</Text>
                </View>
              )
            })}
          </View>
        </View>
      )}
    </ScrollView>
  )
}

function ScoreForm({ game, busy, onRecord, onAbsent, setError }: {
  game: ArenaGame
  busy: boolean
  onRecord: (sets: [number, number][]) => void
  onAbsent: (player: PublicUser) => void
  setError: (e: string | null) => void
}) {
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const [text, setText] = useState("")
  return (
    <View style={{ marginTop: 8, gap: 6 }}>
      <Text style={styles.small}>{t("arena.score_order", { name: game.player1.full_name || "—" })}</Text>
      <View style={{ flexDirection: "row", gap: 8 }}>
        <TextInput
          value={text}
          onChangeText={setText}
          placeholder="6:4"
          accessibilityLabel={t("arena.record")}
          style={styles.input}
        />
        <Pressable
          style={[ styles.primaryBtn, (!text.trim() || busy) && { opacity: 0.5 } ]}
          disabled={busy || !text.trim()}
          onPress={() => {
            const sets = parseSets(text)
            if (!sets) setError(t("arena.bad_score"))
            else onRecord(sets)
          }}
        >
          <Text style={styles.primaryBtnText}>{t("arena.record")}</Text>
        </Pressable>
      </View>
      <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 12 }}>
        {[ game.player1, game.player2 ].map((p) => (
          <Pressable key={p.id} disabled={busy} onPress={() => onAbsent(p)}>
            <Text style={styles.small}>{t("arena.absent", { name: p.full_name || "—" })}</Text>
          </Pressable>
        ))}
      </View>
    </View>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  heading: { fontSize: 18, fontWeight: "700" },
  card: { backgroundColor: colors.surface, borderRadius: 10, padding: 14, borderWidth: 1, borderColor: colors.line },
  muted: { color: colors.muted, fontSize: 13 },
  small: { color: colors.muted, fontSize: 12 },
  error: { color: colors.loss },
  badge: { backgroundColor: colors.surface2, color: colors.text, fontSize: 11, fontWeight: "600", paddingHorizontal: 8, paddingVertical: 2, borderRadius: 999, overflow: "hidden" },
  row: { flexDirection: "row", alignItems: "center", gap: 10, paddingVertical: 8, borderTopWidth: 1, borderTopColor: colors.line },
  place: { width: 22, textAlign: "right", color: colors.muted },
  input: { borderWidth: 1, borderColor: colors.line, borderRadius: 6, paddingHorizontal: 10, paddingVertical: 6, width: 110, backgroundColor: colors.surface },
  primaryBtn: { backgroundColor: colors.hot, paddingHorizontal: 14, paddingVertical: 9, borderRadius: 6, alignItems: "center" },
  primaryBtnText: { color: colors.hotInk, fontWeight: "600" },
  secondaryBtn: { alignSelf: "flex-start", backgroundColor: colors.surface2, paddingHorizontal: 14, paddingVertical: 8, borderRadius: 6 },
  secondaryBtnText: { color: colors.text, fontWeight: "600" },
})
