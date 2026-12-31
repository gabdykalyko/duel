import { useCallback, useState } from "react"
import { StyleSheet, View } from "react-native"
import { Pressable } from "./Pressable"
import { Text } from "./Text"
import { router, useFocusEffect, type Href } from "expo-router"
import { useTranslation } from "react-i18next"
import {
  challengeOnLadder,
  joinLadder,
  type Ladder,
  type LadderRung,
  leaveLadder,
  listLadders,
  setLadderAway,
  unwrapError,
} from "../lib/api"
import { confirmDestructive } from "../lib/confirm"
import { fmtRating } from "../lib/ntrp"
import { useLargeText } from "../lib/largeText"
import { usePalette, useStyles, type Palette } from "../lib/theme"

const AWAY_DAYS = [7, 14, 30]

// Club ladders, on the league screen: the other standing competition, without
// seasons. The rules are the API's (Ladder#refusal); this only shows them.
export default function Ladders() {
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const [ladders, setLadders] = useState<Ladder[] | null>(null)
  const [error, setError] = useState<string | null>(null)

  const load = useCallback(() => listLadders().then(setLadders).catch((e) => setError(unwrapError(e).message)), [])
  useFocusEffect(useCallback(() => { load() }, [load]))

  return (
    <View style={{ gap: 12, marginTop: 8 }}>
      <Text style={styles.heading}>{t("ladder.title")}</Text>
      {error && <Text style={styles.error}>{error}</Text>}
      {ladders === null ? (
        <Text style={styles.muted}>{t("common.loading")}</Text>
      ) : ladders.length === 0 ? (
        <View style={styles.card}><Text style={styles.muted}>{t("ladder.empty")}</Text></View>
      ) : (
        ladders.map((l) => <LadderCard key={l.id} ladder={l} onChange={load} setError={setError} />)
      )}
    </View>
  )
}

function LadderCard({ ladder, onChange, setError }: {
  ladder: Ladder
  onChange: () => void
  setError: (e: string | null) => void
}) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t, i18n } = useTranslation()
  const [busy, setBusy] = useState(false)
  // Very large system text: a rung stacks, or the name is squeezed out
  // between the number and the button.
  const large = useLargeText()
  const me = ladder.me

  const act = async (fn: () => Promise<unknown>, after?: () => void) => {
    setBusy(true)
    setError(null)
    try { await fn(); if (after) after(); else onChange() } catch (e) { setError(unwrapError(e).message) } finally { setBusy(false) }
  }

  const challenge = async (rung: LadderRung) => {
    const ok = await confirmDestructive({
      title: t("ladder.challenge"),
      message: t("ladder.challenge_confirm", { name: rung.user.full_name || "—" }),
      confirmLabel: t("ladder.challenge"),
      cancelLabel: t("common.cancel"),
    })
    if (ok) act(() => challengeOnLadder(ladder.id, rung.user.id), () => router.push("/challenges" as Href))
  }

  const leave = async () => {
    const ok = await confirmDestructive({
      title: t("ladder.leave"),
      message: t("ladder.leave_confirm"),
      confirmLabel: t("ladder.leave"),
      cancelLabel: t("common.cancel"),
    })
    if (ok) act(() => leaveLadder(ladder.id))
  }

  return (
    <View style={styles.card}>
      <Text style={styles.title}>{ladder.name}</Text>
      <Text style={styles.muted}>{ladder.city} · {t("ladder.players", { count: ladder.players_count })}</Text>
      <Text style={[ styles.muted, { fontSize: 12, marginTop: 6, lineHeight: 17 } ]}>{t("ladder.lead", { reach: ladder.reach })}</Text>

      {me ? (
        <View style={{ marginTop: 10, gap: 6 }}>
          <Text style={{ fontWeight: "600" }}>{t("ladder.you_are_at", { position: me.position })}</Text>
          {me.open_challenge_id && (
            <Pressable onPress={() => router.push("/challenges" as Href)}>
              <Text>{t("ladder.open_challenge")} <Text style={styles.link}>{t("ladder.open_challenge_link")}</Text></Text>
            </Pressable>
          )}
          {me.away_until ? (
            <>
              <Text style={styles.muted}>
                {t("ladder.away_until", { date: new Date(me.away_until).toLocaleDateString(i18n.resolvedLanguage, { day: "numeric", month: "long" }) })}
              </Text>
              <Pressable style={styles.secondaryBtn} disabled={busy} onPress={() => act(() => setLadderAway(ladder.id, 0))}>
                <Text style={styles.secondaryBtnText}>{t("ladder.come_back")}</Text>
              </Pressable>
            </>
          ) : !me.open_challenge_id && (
            <View style={{ flexDirection: "row", flexWrap: "wrap", alignItems: "center", gap: 6 }}>
              <Text style={styles.muted}>{t("ladder.go_away")}</Text>
              {AWAY_DAYS.map((d) => (
                <Pressable key={d} style={styles.chip} disabled={busy} onPress={() => act(() => setLadderAway(ladder.id, d))}>
                  <Text style={styles.chipText}>{t("ladder.days", { count: d })}</Text>
                </Pressable>
              ))}
            </View>
          )}
          <Pressable style={styles.secondaryBtn} disabled={busy} onPress={leave}>
            <Text style={styles.secondaryBtnText}>{t("ladder.leave")}</Text>
          </Pressable>
        </View>
      ) : (
        <Pressable style={[ styles.primaryBtn, { marginTop: 10 } ]} disabled={busy} onPress={() => act(() => joinLadder(ladder.id))}>
          <Text style={styles.primaryBtnText}>{t("ladder.join")}</Text>
        </Pressable>
      )}

      <View style={{ marginTop: 12 }}>
        {ladder.rungs.map((r) => {
          const mine = me?.position === r.position
          return (
            <View key={r.user.id} style={[ styles.row, large && styles.rowStacked, mine && styles.rowMine ]}>
              <Text style={styles.position}>{large ? `#${r.position}` : r.position}</Text>
              <Pressable style={large ? styles.rungFull : styles.rungRest} disabled={r.user.deleted} onPress={() => router.push(`/players/${r.user.id}` as Href)}>
                <Text style={{ fontWeight: mine ? "700" : "500" }} numberOfLines={large ? undefined : 1}>{r.user.full_name || "—"}</Text>
                <Text style={{ fontSize: 12, color: colors.muted }}>
                  {r.score != null ? fmtRating(r.score) : t("ladder.calibrating")}
                  {r.away_until ? ` · ${t("ladder.away_badge")}` : ""}
                  {r.busy ? ` · ${t("ladder.busy_badge")}` : ""}
                </Text>
              </Pressable>
              {r.can_challenge && (
                <Pressable style={styles.primaryBtn} disabled={busy} onPress={() => challenge(r)}>
                  <Text style={styles.primaryBtnText}>{t("ladder.challenge")}</Text>
                </Pressable>
              )}
            </View>
          )
        })}
      </View>
    </View>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  heading: { fontSize: 20, fontWeight: "700" },
  card: { backgroundColor: colors.surface, borderRadius: 10, padding: 14, borderWidth: 1, borderColor: colors.line },
  title: { fontSize: 17, fontWeight: "700" },
  muted: { color: colors.muted, fontSize: 13 },
  error: { color: colors.loss },
  link: { color: colors.hotText, fontWeight: "600" },
  row: { flexDirection: "row", alignItems: "center", gap: 10, paddingVertical: 8, borderTopWidth: 1, borderTopColor: colors.line },
  rowMine: { backgroundColor: colors.hotSoft, marginHorizontal: -6, paddingHorizontal: 6, borderRadius: 6 },
  rowStacked: { flexDirection: "column", alignItems: "flex-start", gap: 4 },
  rungRest: { flex: 1 },
  rungFull: { alignSelf: "stretch" },
  position: { minWidth: 22, textAlign: "right", color: colors.muted, fontVariant: [ "tabular-nums" ] },
  primaryBtn: { backgroundColor: colors.hot, paddingHorizontal: 14, paddingVertical: 8, borderRadius: 6, alignItems: "center" },
  primaryBtnText: { color: colors.hotInk, fontWeight: "600" },
  secondaryBtn: { alignSelf: "flex-start", backgroundColor: colors.surface2, paddingHorizontal: 14, paddingVertical: 8, borderRadius: 6 },
  secondaryBtnText: { color: colors.text, fontWeight: "600" },
  chip: { borderWidth: 1, borderColor: colors.line, borderRadius: 999, paddingHorizontal: 12, paddingVertical: 8, minHeight: 36, justifyContent: "center" },
  chipText: { fontSize: 12, color: colors.text },
})
