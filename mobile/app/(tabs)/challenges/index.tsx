import { useCallback, useEffect, useState } from "react"
import { FlatList, Modal, RefreshControl, StyleSheet, View } from "react-native"
import { Pressable } from "../../../components/Pressable"
import { Text, TextInput } from "../../../components/Text"
import { router } from "expo-router"
import { useTranslation } from "react-i18next"
import {
  sendMatchFeedback,
  shareMatch,
  acceptChallenge,
  attendChallenge,
  type LeagueSeason,
  listLeagueSeasons,
  scheduleChallenge,
  cancelChallenge,
  type Challenge,
  confirmMatch,
  correctMatch,
  declineChallenge,
  disputeMatch,
  listChallenges,
  listMatches,
  type Match,
  reportMatch,
  reportNoShow,
  unwrapError,
} from "../../../lib/api"
import { useAuth } from "../../../lib/auth"
import { confirmDestructive } from "../../../lib/confirm"
import WhenField from "../../../components/WhenField"
import ShareButtons from "../../../components/ShareButtons"
import Glyph from "../../../components/Glyph"
import { successHaptic } from "../../../lib/haptics"
import { fmtDelta } from "../../../lib/ntrp"
import OfflineBanner from "../../../components/OfflineBanner"
import { cacheEpoch, readCache, writeCache } from "../../../lib/offline"
import { usePalette, useStyles, type Palette } from "../../../lib/theme"

function formatWhen(iso: string, lang?: string) {
  return new Date(iso).toLocaleString(lang || "ru", {
    day: "numeric",
    month: "short",
    hour: "2-digit",
    minute: "2-digit",
  })
}

export default function ChallengesScreen() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t, i18n } = useTranslation()
  const { user } = useAuth()
  const [kept] = useState(() => readCache<{ challenges: Challenge[]; matches: Match[] }>("challenges"))
  const [challenges, setChallenges] = useState<Challenge[]>(kept?.challenges ?? [])
  const [matches, setMatches] = useState<Match[]>(kept?.matches ?? [])
  const [loading, setLoading] = useState(!kept)
  const [refreshing, setRefreshing] = useState(false)
  const [reportingFor, setReportingFor] = useState<Challenge | null>(null)
  const [correcting, setCorrecting] = useState<{ challenge: Challenge; match: Match } | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [scheduling, setScheduling] = useState<Challenge | null>(null)
  const [seasons, setSeasons] = useState<LeagueSeason[]>([])
  // "Now" as of the last load, so a render stays pure and the buttons that
  // depend on a game's time agree with the data they were drawn from.
  const [now, setNow] = useState(() => Date.now())

  const load = useCallback(async () => {
    const asked = cacheEpoch()
    const [c, m] = await Promise.all([listChallenges(), listMatches()])
    setChallenges(c)
    setMatches(m)
    setNow(Date.now())
    writeCache("challenges", { challenges: c, matches: m }, asked)
    // The league is one more way into games, so its door is here rather than
    // a sixth tab.
    listLeagueSeasons().then(setSeasons).catch(() => setSeasons([]))
  }, [])

  // `loading` starts true; a reload keeps the list on screen until the new one
  // arrives rather than flashing a spinner.
  useEffect(() => {
    // Offline, what was kept stays on screen and the banner says why.
    Promise.resolve().then(load).catch(() => {}).finally(() => setLoading(false))
  }, [load])

  const onRefresh = async () => {
    setRefreshing(true)
    try { await load() } catch { /* the banner says it */ } finally { setRefreshing(false) }
  }

  const wrap = async (fn: () => Promise<unknown>) => {
    try { await fn(); await load() } catch (e) { setError(unwrapError(e).message) }
  }

  if (loading) return <View style={styles.center}><Text>{t("common.loading")}</Text></View>
  if (!user) return null

  const matchFor = (c: Challenge) => matches.find((m) => m.challenge_id === c.id)
  const isAhead = (c: Challenge) => !!c.scheduled_for && new Date(c.scheduled_for).getTime() > now
  const myRole = (c: Challenge) => (c.challenger.id === user.id ? "challenger" : "opponent")
  const theirRole = (c: Challenge) => (c.challenger.id === user.id ? "opponent" : "challenger")
  const canReportNoShow = (c: Challenge) =>
    c.status === "accepted" && !!c.scheduled_for && !isAhead(c) &&
    !!c.no_show_until && new Date(c.no_show_until).getTime() > now && !matchFor(c)

  // Inside the last day a cancellation counts against turn-up; say so first.
  const onCancel = async (c: Challenge) => {
    const late = c.status === "accepted" && c.scheduled_for &&
      new Date(c.scheduled_for).getTime() - Date.now() < 24 * 3600 * 1000
    if (late) {
      const ok = await confirmDestructive({
        title: t("challenges.cancel"),
        message: t("challenges.cancel_late_confirm"),
        confirmLabel: t("challenges.cancel"),
        cancelLabel: t("common.cancel"),
      })
      if (!ok) return
    }
    if (c.ladder && c.status === "accepted" && c.opponent.id === user?.id) {
      const ok = await confirmDestructive({
        title: t("challenges.cancel"),
        message: t("challenges.ladder_decline_confirm"),
        confirmLabel: t("challenges.cancel"),
        cancelLabel: t("common.cancel"),
      })
      if (!ok) return
    }
    wrap(() => cancelChallenge(c.id))
  }

  // On a ladder, saying no gives the place up — say so before.
  const onDecline = async (c: Challenge) => {
    if (c.ladder) {
      const ok = await confirmDestructive({
        title: t("challenges.decline"),
        message: t("challenges.ladder_decline_confirm"),
        confirmLabel: t("challenges.decline"),
        cancelLabel: t("common.cancel"),
      })
      if (!ok) return
    }
    wrap(() => declineChallenge(c.id))
  }

  const onNoShow = async (c: Challenge) => {
    const ok = await confirmDestructive({
      title: t("challenges.no_show"),
      message: t("challenges.no_show_confirm"),
      confirmLabel: t("challenges.no_show"),
      cancelLabel: t("common.cancel"),
    })
    if (ok) wrap(() => reportNoShow(c.id))
  }

  // Whose move it is — the question the direction tabs were answering only by
  // accident. Sorting by it puts the to-do list on top.
  const turnOf = (c: Challenge) => {
    const m = matchFor(c)
    if (c.status === "pending") return c.opponent.id === user?.id ? "you" : "them"
    if (c.status === "accepted" && !m && isAhead(c)) return c.confirmed[myRole(c)] ? "them" : "you"
    if (c.status === "accepted" && !m) return "you"
    if (m?.status === "reported") return m.reporter_id === user?.id ? "them" : "you"
    if (m?.status === "disputed") return m.correctable && m.reporter_id === user?.id ? "you" : "them"
    return "done"
  }

  const hintFor = (c: Challenge) => {
    const m = matchFor(c)
    if (c.status === "pending") return c.opponent.id === user?.id ? "challenges.your_move" : "challenges.their_move"
    if (c.status === "accepted" && !m && isAhead(c)) return c.confirmed[myRole(c)] ? "challenges.game_ahead" : "challenges.confirm_attendance"
    if (c.status === "accepted" && !m && c.league && !c.scheduled_for) return "challenges.agree_time"
    if (c.status === "accepted" && !m) return "challenges.report_it"
    if (m?.status === "reported") return m.reporter_id === user?.id ? "challenges.awaiting_confirm" : "challenges.confirm_it"
    return null
  }

  const order: Record<string, number> = { you: 0, them: 1, done: 2 }
  const sorted = [...challenges].sort((a, b) => order[turnOf(a)] - order[turnOf(b)])

  return (
    <View style={{ flex: 1, backgroundColor: colors.bg }}>
      <FlatList
        contentInsetAdjustmentBehavior="automatic"
        data={sorted}
        ListHeaderComponent={
          // In the list, so they scroll under the header with everything else.
          <View style={{ gap: 8 }}>
            <OfflineBanner onRetry={onRefresh} />
            {error && <Text style={styles.errorBanner} accessibilityRole="alert">{error}</Text>}
            <LeagueBanner seasons={seasons} city={user.city} />
          </View>
        }
        keyExtractor={(c) => String(c.id)}
        keyboardShouldPersistTaps="handled"
        refreshControl={<RefreshControl refreshing={refreshing} onRefresh={onRefresh} />}
        ListEmptyComponent={<View style={styles.center}><Text style={{ color: colors.muted, textAlign: "center", lineHeight: 20, paddingHorizontal: 32 }}>{t("challenges.empty")}</Text></View>}
        contentContainerStyle={challenges.length === 0 ? { flex: 1 } : { padding: 12, gap: 8 }}
        renderItem={({ item }) => {
          const opp = item.challenger.id === user.id ? item.opponent : item.challenger
          const isChallenger = item.challenger.id === user.id
          const m = matchFor(item)
          return (
            <View style={styles.card}>
              {/* The card is about a person, so their name is the way to them. */}
              {opp.deleted ? (
                <Text style={{ fontSize: 16, fontWeight: "600", color: colors.muted }}>{opp.full_name}</Text>
              ) : (
                <Pressable
                  onPress={() => router.push(`/players/${opp.id}`)}
                  style={{ flexDirection: "row", alignItems: "center", gap: 4 }}
                  hitSlop={8}
                >
                  <Text style={{ fontSize: 16, fontWeight: "600" }}>{opp.full_name || "—"}</Text>
                  <Text style={{ fontSize: 16, color: colors.muted }}>›</Text>
                </Pressable>
              )}
              <Text style={{ color: colors.muted, fontSize: 12 }}>
                {item.sport.name} · {t(`challenges.status.${item.status}`, { defaultValue: item.status })}
                {item.open_game_id ? ` · ${t(item.challenger.id === user?.id ? "challenges.by_their_posting" : "challenges.by_posting")}` : ""}
                {item.league ? ` · ${t("challenges.league_tag", { division: item.league.division_name })}` : ""}
                {item.ladder ? ` · ${t("challenges.ladder_tag", { name: item.ladder.name })}` : ""}
                {item.rated ? "" : ` · ${t("rated.friendly_tag")}`}
              </Text>
              {hintFor(item) && (
                <Text style={{ fontSize: 12, marginTop: 2, color: turnOf(item) === "you" ? colors.hotText : colors.muted, fontWeight: turnOf(item) === "you" ? "600" : "400" }}>
                  {t(hintFor(item) as string, { defaultValue: "" })}
                </Text>
              )}
              {(item.scheduled_for || item.location) && (
                <Text style={{ marginTop: 6, fontSize: 13 }}>
                  {item.scheduled_for ? <><Glyph name="calendar-outline" color={colors.muted} /> {formatWhen(item.scheduled_for, i18n.resolvedLanguage)}</> : null}
                  {item.scheduled_for && item.location ? "   " : ""}
                  {item.location ? <><Glyph name="location-outline" color={colors.muted} /> {item.location}</> : null}
                </Text>
              )}
              {item.status === "accepted" && isAhead(item) && (item.confirmed.challenger || item.confirmed.opponent) && (
                <View style={{ marginTop: 6, gap: 2 }}>
                  {item.confirmed[myRole(item)] && <Text style={styles.okText}>✓ {t("challenges.you_confirmed")}</Text>}
                  {item.confirmed[theirRole(item)] && <Text style={styles.okText}>✓ {t("challenges.they_confirmed")}</Text>}
                </View>
              )}
              {item.status === "no_show" && (
                <Text style={styles.mutedNote}>
                  {t(item.no_show_user_id === user.id ? "challenges.no_show_you" : "challenges.no_show_them")}
                </Text>
              )}
              {item.status === "cancelled" && item.cancelled_late && item.cancelled_by_id === user.id && (
                <Text style={styles.mutedNote}>{t("challenges.cancelled_late_you")}</Text>
              )}
              {item.status === "pending" && item.expires_at && (
                <Text style={{ marginTop: 4, fontSize: 11, color: colors.muted }}>
                  {t("challenges.expires_at", { when: formatWhen(item.expires_at, i18n.resolvedLanguage) })}
                </Text>
              )}
              {item.status === "pending" && item.ladder && item.challenger.id !== user.id && (
                <Text style={{ marginTop: 2, fontSize: 12, color: colors.hotText }}>{t("challenges.ladder_pending_hint")}</Text>
              )}
              {item.message && <Text style={{ marginTop: 6, color: colors.muted }}>{item.message}</Text>}

              {m && (
                <View style={styles.matchBlock}>
                  <Text style={{ fontWeight: "600", fontSize: 13 }}>
                    {t("matches.won_by", { name: (m.winner_id === m.player1.id ? m.player1 : m.player2).full_name || "?" })}
                  </Text>
                  {(() => {
                    const delta = m.rating_deltas?.[m.player1.id === user.id ? "player1" : "player2"] ?? null
                    if (delta === null) return null
                    return (
                      <Text style={{ marginTop: 2, fontSize: 12, fontWeight: "600", color: delta >= 0 ? colors.win : colors.loss }}>
                        {t("matches.your_delta", { delta: fmtDelta(delta) })}
                      </Text>
                    )
                  })()}
                  {m.score_data?.sets && (
                    <Text style={{ marginTop: 2, fontFamily: "monospace" }}>
                      {/* From the winner's side, so it reads with the line above. */}
                      {m.score_data.sets.map(([a, b]) => (m.winner_id === m.player1.id ? `${a}-${b}` : `${b}-${a}`)).join(" · ")}
                    </Text>
                  )}
                  <Text style={{ color: colors.muted, fontSize: 11, marginTop: 2 }}>{t(`matches.${m.status}`, { defaultValue: m.status })}</Text>
                  {m.rating_outcome === "friendly" && (
                    <Text style={{ color: colors.muted, fontSize: 11, marginTop: 4 }}>{t("rated.match_friendly")}</Text>
                  )}
                  {m.rating_outcome === "skipped_repeat" && (
                    <Text style={{ color: colors.hotText, fontSize: 11, marginTop: 4 }}>{t("matches.rating_repeat", { count: 3 })}</Text>
                  )}
                  {m.rating_outcome === "skipped_gap" && (
                    <Text style={{ color: colors.hotText, fontSize: 11, marginTop: 4 }}>
                      {t("matches.rating_capped", {
                        cap: m.rating_gap_cap,
                        defaultValue: `Ratings unchanged — the two of you are more than ${m.rating_gap_cap} points apart`,
                      })}
                    </Text>
                  )}
                  {/* The API refuses both actions to whoever filed the result. */}
                  {m.status === "disputed" && m.correctable && m.reporter_id === user.id && (
                    <View style={{ marginTop: 8 }}>
                      <Text style={{ fontSize: 11, color: colors.muted, marginBottom: 6 }}>
                        {t("matches.disputed_hint_reporter", { defaultValue: "Your opponent disagrees. One chance to fix the score." })}
                      </Text>
                      <Pressable style={styles.primaryBtn} onPress={() => setCorrecting({ challenge: item, match: m })}>
                        <Text style={styles.primaryBtnText}>{t("matches.correct", { defaultValue: "Correct the score" })}</Text>
                      </Pressable>
                    </View>
                  )}
                  {m.status === "disputed" && m.reporter_id !== user.id && (
                    <Text style={{ fontSize: 11, color: colors.muted, marginTop: 6 }}>
                      {t("matches.disputed_hint_opponent", { defaultValue: "Waiting for them to correct the score." })}
                    </Text>
                  )}
                  {m.status === "voided" && (
                    <Text style={{ fontSize: 11, color: colors.muted, marginTop: 6 }}>
                      {t("matches.voided_hint", { defaultValue: "Nobody's rating changed." })}
                    </Text>
                  )}
                  {m.status === "confirmed" && <ShareButtons load={() => shareMatch(m.id)} onError={setError} />}
                  {m.status === "confirmed" && <PlayAgain match={m} onError={setError} />}
                  {m.status === "reported" && m.reporter_id !== user.id && (
                    <View style={{ flexDirection: "row", gap: 8, marginTop: 8 }}>
                      <Pressable style={styles.primaryBtn} onPress={() => wrap(() => confirmMatch(m.id).then(successHaptic))}>
                        <Text style={styles.primaryBtnText}>{t("matches.confirm", { defaultValue: "Confirm" })}</Text>
                      </Pressable>
                      <Pressable style={styles.dangerBtn} onPress={() => wrap(() => disputeMatch(m.id))}>
                        <Text style={styles.dangerBtnText}>{t("matches.dispute", { defaultValue: "Dispute" })}</Text>
                      </Pressable>
                    </View>
                  )}
                </View>
              )}

              <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 8, marginTop: 10 }}>
                {item.status === "pending" && !isChallenger && (
                  <>
                    <Pressable style={styles.primaryBtn} onPress={() => wrap(() => acceptChallenge(item.id).then(successHaptic))}>
                      <Text style={styles.primaryBtnText}>{t("challenges.accept", { defaultValue: "Accept" })}</Text>
                    </Pressable>
                    <Pressable style={styles.secondaryBtn} onPress={() => onDecline(item)}>
                      <Text style={styles.secondaryBtnText}>{t("challenges.decline", { defaultValue: "Decline" })}</Text>
                    </Pressable>
                  </>
                )}
                {item.status === "accepted" && isAhead(item) && !item.confirmed[myRole(item)] && (
                  <Pressable style={styles.primaryBtn} onPress={() => wrap(() => attendChallenge(item.id))}>
                    <Text style={styles.primaryBtnText}>{t("challenges.attend")}</Text>
                  </Pressable>
                )}
                {item.status === "accepted" && !m && (
                  <Pressable style={isAhead(item) ? styles.secondaryBtn : styles.primaryBtn} onPress={() => setReportingFor(item)}>
                    <Text style={isAhead(item) ? styles.secondaryBtnText : styles.primaryBtnText}>{t("challenges.report_match")}</Text>
                  </Pressable>
                )}
                {item.status === "accepted" && !m && (!item.scheduled_for || isAhead(item)) && (
                  <Pressable style={styles.secondaryBtn} onPress={() => setScheduling(item)}>
                    <Text style={styles.secondaryBtnText}>{t(item.scheduled_for ? "challenges.reschedule" : "challenges.schedule")}</Text>
                  </Pressable>
                )}
                {canReportNoShow(item) && (
                  <Pressable style={styles.secondaryBtn} onPress={() => onNoShow(item)}>
                    <Text style={styles.secondaryBtnText}>{t("challenges.no_show")}</Text>
                  </Pressable>
                )}
                {((item.status === "pending" && isChallenger) || (item.status === "accepted" && !m)) && (
                  <Pressable style={styles.secondaryBtn} onPress={() => onCancel(item)}>
                    <Text style={styles.secondaryBtnText}>{t("challenges.cancel")}</Text>
                  </Pressable>
                )}
              </View>
            </View>
          )
        }}
      />

      {correcting && (
        <ReportMatchModal
          challenge={correcting.challenge}
          currentUserId={user.id}
          correcting={correcting.match}
          onClose={() => setCorrecting(null)}
          onReported={() => { setCorrecting(null); load() }}
        />
      )}
      {scheduling && (
        <ScheduleModal
          challenge={scheduling}
          onClose={() => setScheduling(null)}
          onSaved={() => { setScheduling(null); load() }}
        />
      )}
      {reportingFor && (
        <ReportMatchModal
          challenge={reportingFor}
          currentUserId={user.id}
          onClose={() => setReportingFor(null)}
          onReported={() => { setReportingFor(null); load() }}
        />
      )}
    </View>
  )
}

// Hinge's "We met": private, and a no keeps that player's postings out of your
// feed. Not a rating of the person — nobody else ever sees the answer.
function PlayAgain({ match, onError }: { match: Match; onError: (e: string) => void }) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const [answer, setAnswer] = useState<boolean | null>(match.my_feedback ?? null)
  const [editing, setEditing] = useState(false)

  const send = async (again: boolean) => {
    try {
      setAnswer((await sendMatchFeedback(match.id, again)).my_feedback ?? again)
      setEditing(false)
    } catch (e) {
      onError(unwrapError(e).message)
    }
  }

  if (answer !== null && !editing) {
    return (
      <Text style={{ marginTop: 10, fontSize: 12, color: colors.muted, lineHeight: 17 }}>
        {t(answer ? "matches.again_thanks_yes" : "matches.again_thanks_no")}{" "}
        <Text style={{ textDecorationLine: "underline" }} onPress={() => setEditing(true)}>{t("matches.again_change")}</Text>
      </Text>
    )
  }
  return (
    <View style={{ marginTop: 10, gap: 6 }}>
      <Text style={{ fontSize: 13 }}>{t("matches.again_question")}</Text>
      <View style={{ flexDirection: "row", gap: 8 }}>
        <Pressable style={styles.secondaryBtn} onPress={() => send(true)}><Text style={styles.secondaryBtnText}>{t("matches.again_yes")}</Text></Pressable>
        <Pressable style={styles.secondaryBtn} onPress={() => send(false)}><Text style={styles.secondaryBtnText}>{t("matches.again_no")}</Text></Pressable>
      </View>
    </View>
  )
}

// One line on top of Games: the season you are in, one open for sign-up in
// your city, or the last one you finished. Nothing at all when there is none.
function LeagueBanner({ seasons, city }: { seasons: LeagueSeason[]; city: string | null }) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const mine = seasons.find((s) => s.my_entry && s.status === "active")
  const open = seasons.find((s) => s.status === "registration" && (s.city === city || s.my_entry))
  const done = seasons.find((s) => s.status === "finished" && s.my_entry?.final_place)
  const season = mine ?? open ?? done
  if (!season) return null
  const label = mine ? "league.banner_active" : open ? "league.banner_open" : "league.banner_finished"
  return (
    <Pressable style={[styles.card, { flexDirection: "row", alignItems: "center", backgroundColor: colors.hotSoft, borderColor: colors.hot }]} onPress={() => router.push("/league")}>
      <Text style={{ fontSize: 18, marginRight: 8 }}>🏆</Text>
      <Text style={{ flex: 1, fontWeight: "600", color: colors.hotText }}>
        {t(label, { name: season.name, place: season.my_entry?.final_place })}
      </Text>
      <Text style={{ color: colors.hotText, fontSize: 18 }}>›</Text>
    </Pressable>
  )
}

// Setting or moving the time of an agreed game — how a league pairing, which
// starts with none, gets one. Both are asked to confirm again afterwards.
function ScheduleModal({ challenge, onClose, onSaved }: { challenge: Challenge; onClose: () => void; onSaved: () => void }) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const modalStyles = useStyles(makeModalStyles)
  const { t } = useTranslation()
  const [when, setWhen] = useState<Date | null>(challenge.scheduled_for ? new Date(challenge.scheduled_for) : null)
  const [location, setLocation] = useState(challenge.location ?? "")
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  const save = async () => {
    if (!when) { setError(t("challenges.schedule_pick")); return }
    setBusy(true)
    setError(null)
    try {
      await scheduleChallenge(challenge.id, { scheduled_for: when.toISOString(), location: location.trim() || null })
      onSaved()
    } catch (err) {
      setError(unwrapError(err).message)
      setBusy(false)
    }
  }

  return (
    <Modal visible animationType="slide" transparent onRequestClose={onClose}>
      <View style={modalStyles.backdrop}>
        <View style={modalStyles.sheet}>
          <Text style={modalStyles.title}>{t(challenge.scheduled_for ? "challenges.reschedule" : "challenges.schedule")}</Text>
          <WhenField value={when} onChange={setWhen} />
          <TextInput
            style={[modalStyles.scoreBox, { width: "100%", textAlign: "left", marginTop: 10 }]}
            placeholder={t("challenges.location_placeholder", { defaultValue: "Almaty Arena, court 3" })}
            value={location}
            onChangeText={setLocation}
            maxLength={200}
          />
          {error && <Text style={{ color: colors.loss, marginTop: 8 }}>{error}</Text>}
          <View style={{ flexDirection: "row", gap: 8, marginTop: 16, justifyContent: "flex-end" }}>
            <Pressable style={styles.secondaryBtn} onPress={onClose}><Text style={styles.secondaryBtnText}>{t("common.cancel")}</Text></Pressable>
            <Pressable style={[styles.primaryBtn, busy && { opacity: 0.5 }]} onPress={save} disabled={busy}>
              <Text style={styles.primaryBtnText}>{busy ? "…" : t("challenges.schedule_save")}</Text>
            </Pressable>
          </View>
        </View>
      </View>
    </Modal>
  )
}

function ReportMatchModal({ challenge, currentUserId, correcting, onClose, onReported }: { challenge: Challenge; currentUserId: number; correcting?: Match; onClose: () => void; onReported: () => void }) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const modalStyles = useStyles(makeModalStyles)
  const { t } = useTranslation()
  const [winnerId, setWinnerId] = useState<number>(correcting?.winner_id ?? currentUserId)
  const [sets, setSets] = useState<[string, string][]>(
    correcting?.score_data?.sets?.map(([a, b]) => [String(a), String(b)] as [string, string]) ?? [["", ""]],
  )
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)

  const players = [challenge.challenger, challenge.opponent]

  const submit = async () => {
    setError(null)

    // Blank rows used to reach the API as nulls, which it now rejects; catch
    // them here so the player sees a sentence instead of a validation error.
    const filled = sets.filter(([a, b]) => a.trim() !== "" || b.trim() !== "")
    const parsed = filled.map(([a, b]) => [parseInt(a, 10), parseInt(b, 10)] as [number, number])
    if (parsed.length === 0 || !parsed.every(([a, b]) => Number.isInteger(a) && Number.isInteger(b) && a >= 0 && b >= 0)) {
      setError(t("matches.invalid_score", { defaultValue: "Enter at least one set as two whole numbers" }))
      return
    }

    setSubmitting(true)
    try {
      const score_data = { sets: parsed }
      if (correcting) await correctMatch(correcting.id, { winner_id: winnerId, score_data })
      else await reportMatch(challenge.id, { winner_id: winnerId, score_data })
      successHaptic()
      onReported()
    } catch (err) {
      setError(unwrapError(err).message)
    } finally { setSubmitting(false) }
  }

  return (
    <Modal visible animationType="slide" transparent onRequestClose={onClose}>
      <View style={modalStyles.backdrop}>
        <View style={modalStyles.sheet}>
          <Text style={modalStyles.title}>{t("matches.report_title", { defaultValue: "Report match" })}</Text>

          <Text style={modalStyles.label}>{t("matches.winner", { defaultValue: "Winner" })}</Text>
          <View style={{ flexDirection: "row", gap: 8 }}>
            {players.map((p) => (
              <Pressable
                key={p.id}
                onPress={() => setWinnerId(p.id)}
                accessibilityRole="radio"
                accessibilityState={{ checked: winnerId === p.id }}
                style={[modalStyles.choice, winnerId === p.id && modalStyles.choiceActive]}
              >
                <Text style={winnerId === p.id ? modalStyles.choiceActiveText : modalStyles.choiceText}>{p.full_name || `Player ${p.id}`}</Text>
              </Pressable>
            ))}
          </View>

          <Text style={modalStyles.label}>{t("matches.score", { defaultValue: "Score (sets)" })}</Text>
          {sets.map((s, i) => (
            <View key={i} style={{ flexDirection: "row", alignItems: "center", gap: 8, marginBottom: 6 }}>
              <TextInput style={modalStyles.scoreBox} keyboardType="number-pad" value={s[0]} onChangeText={(v) => setSets(sets.map((x, j) => j === i ? [v, x[1]] : x))} />
              <Text>—</Text>
              <TextInput style={modalStyles.scoreBox} keyboardType="number-pad" value={s[1]} onChangeText={(v) => setSets(sets.map((x, j) => j === i ? [x[0], v] : x))} />
              {sets.length > 1 && <Pressable onPress={() => setSets(sets.filter((_, j) => j !== i))} hitSlop={10} accessibilityLabel={t("matches.remove_set", { number: i + 1 })}><Text style={{ color: colors.loss }}>×</Text></Pressable>}
            </View>
          ))}
          <Pressable onPress={() => setSets([...sets, ["", ""]])}><Text style={{ color: colors.hotText, marginTop: 4 }}>{t("matches.add_set")}</Text></Pressable>

          {error && <Text style={{ color: colors.loss, marginTop: 8 }}>{error}</Text>}

          <View style={{ flexDirection: "row", gap: 8, marginTop: 16, justifyContent: "flex-end" }}>
            <Pressable style={styles.secondaryBtn} onPress={onClose}><Text style={styles.secondaryBtnText}>{t("common.cancel")}</Text></Pressable>
            <Pressable style={[styles.primaryBtn, submitting && { opacity: 0.5 }]} onPress={submit} disabled={submitting}>
              <Text style={styles.primaryBtnText}>{submitting ? "…" : t("common.save")}</Text>
            </Pressable>
          </View>
        </View>
      </View>
    </Modal>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  okText: { fontSize: 12, color: colors.win },
  mutedNote: { marginTop: 6, fontSize: 12, color: colors.muted },
  center: { flex: 1, justifyContent: "center", alignItems: "center" },
  tabs: { flexDirection: "row", padding: 12, gap: 8, backgroundColor: colors.surface, borderBottomWidth: 1, borderBottomColor: colors.line },
  tab: { paddingHorizontal: 12, paddingVertical: 6, borderRadius: 6, backgroundColor: colors.surface2 },
  tabActive: { backgroundColor: colors.hot },
  tabText: { color: colors.muted, fontWeight: "600" },
  tabActiveText: { color: colors.hotInk, fontWeight: "600" },
  card: { backgroundColor: colors.surface, borderRadius: 10, padding: 14, borderWidth: 1, borderColor: colors.line },
  matchBlock: { marginTop: 10, padding: 10, backgroundColor: colors.bg, borderRadius: 8 },
  primaryBtn: { backgroundColor: colors.hot, paddingHorizontal: 14, paddingVertical: 8, borderRadius: 6 },
  primaryBtnText: { color: colors.hotInk, fontWeight: "600" },
  secondaryBtn: { backgroundColor: colors.surface2, paddingHorizontal: 14, paddingVertical: 8, borderRadius: 6 },
  secondaryBtnText: { color: colors.text, fontWeight: "600" },
  dangerBtn: { backgroundColor: colors.lossSoft, paddingHorizontal: 14, paddingVertical: 8, borderRadius: 10 },
  dangerBtnText: { color: colors.loss, fontWeight: "600" },
  errorBanner: { backgroundColor: colors.lossSoft, color: colors.loss, padding: 10, fontSize: 13 },
})

const makeModalStyles = (colors: Palette) => StyleSheet.create({
  backdrop: { flex: 1, backgroundColor: "rgba(0,0,0,0.5)", justifyContent: "flex-end" },
  sheet: { backgroundColor: colors.surface, padding: 20, borderTopLeftRadius: 16, borderTopRightRadius: 16 },
  title: { fontSize: 18, fontWeight: "700", marginBottom: 16 },
  label: { fontSize: 13, fontWeight: "600", color: colors.muted, marginBottom: 6, marginTop: 12 },
  choice: { paddingHorizontal: 12, paddingVertical: 8, borderRadius: 6, backgroundColor: colors.surface2, flex: 1, alignItems: "center" },
  choiceActive: { backgroundColor: colors.hot },
  choiceText: { color: colors.muted, fontWeight: "600" },
  choiceActiveText: { color: colors.hotInk, fontWeight: "600" },
  scoreBox: { width: 60, borderWidth: 1, borderColor: colors.line, borderRadius: 6, padding: 8, textAlign: "center" },
})
