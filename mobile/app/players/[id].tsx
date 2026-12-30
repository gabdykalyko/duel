import { useEffect, useMemo, useState } from "react"
import { Linking, Modal, ScrollView, StyleSheet, Switch, View } from "react-native"
import { Pressable } from "../../components/Pressable"
import { Text, TextInput } from "../../components/Text"
import { router, Stack, useLocalSearchParams } from "expo-router"
import { useTranslation } from "react-i18next"
import Avatar from "../../components/Avatar"
import {
  blockUser,
  createChallenge,
  listBlocks,
  listCourts,
  listReports,
  listSports,
  openConversation,
  type Court,
  REPORT_REASONS,
  type ReportReason,
  reportUser,
  type Sport,
  unblockUser,
  unwrapError,
} from "../../lib/api"
import { useAuth } from "../../lib/auth"
import { $api } from "../../lib/client"
import { confirmDestructive, notify } from "../../lib/confirm"
import WhenField from "../../components/WhenField"
import CourtRegularBadge from "../../components/CourtRegularBadge"
import RatedToggle from "../../components/RatedToggle"
import Glyph from "../../components/Glyph"
import { successHaptic } from "../../lib/haptics"
import { ntrpText, fmtRating } from "../../lib/ntrp"
import { fonts, usePalette, useStyles, type Palette } from "../../lib/theme"

export default function PlayerScreen() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { id } = useLocalSearchParams<{ id: string }>()
  const playerId = Number(id)
  const { t } = useTranslation()
  const { user } = useAuth()
  // The profile through the generated client: typed from the API's contract.
  const player$ = $api.useQuery("get", "/players/{id}", { params: { path: { id: playerId } } }, { retry: false })
  const player = player$.data?.player ?? null
  const notFound = player$.isError
  const [sports, setSports] = useState<Sport[]>([])
  const [courts, setCourts] = useState<Court[]>([])
  const [isBlocked, setIsBlocked] = useState(false)
  const [showChallenge, setShowChallenge] = useState(false)
  const [message, setMessage] = useState("")
  const [rated, setRated] = useState(true)
  const [location, setLocation] = useState("")
  const [when, setWhen] = useState<Date | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)
  const [showReport, setShowReport] = useState(false)
  const [reported, setReported] = useState(false)
  const [reportReason, setReportReason] = useState<ReportReason | null>(null)
  const [reportDetails, setReportDetails] = useState("")
  const [reportAndBlock, setReportAndBlock] = useState(true)
  const [reportError, setReportError] = useState<string | null>(null)

  useEffect(() => {
    listSports().then(setSports)
    listCourts().then(setCourts).catch(() => setCourts([]))
    if (user) {
      listBlocks().then((bs) => setIsBlocked(bs.some((b) => b.id === playerId)))
      // An open report is one per pair, so a second attempt would only earn a
      // rejection — say so before the form is filled in rather than after.
      listReports()
        .then((rs) => setReported(rs.some((r) => r.reported.id === playerId && r.status === "open")))
        .catch(() => setReported(false))
    }
  }, [playerId, user])

  const scheduledFor = useMemo(() => (when ? when.toISOString() : null), [when])

  if (notFound) {
    return (
      <View style={styles.center}>
        <Stack.Screen options={{ title: "" }} />
        <Text style={{ fontWeight: "600" }}>{t("players.not_found", { defaultValue: "Player not found" })}</Text>
        <Text style={{ color: colors.muted, textAlign: "center", marginTop: 6 }}>
          {t("players.not_found_hint", { defaultValue: "They may have deleted their account, or one of you has blocked the other." })}
        </Text>
      </View>
    )
  }

  if (!player) {
    return (
      <View style={styles.center}>
        <Stack.Screen options={{ title: "" }} />
        <Text>{t("common.loading")}</Text>
      </View>
    )
  }

  const isMe = user?.id === player.user.id
  const tennis = sports.find((s) => s.slug === "tennis")

  const sendChallenge = async () => {
    if (!tennis) return
    setError(null)
    // The API refuses a challenge without a time; said here before asking it.
    if (!scheduledFor) { setError(t("challenges.schedule_pick")); return }
    setSubmitting(true)
    try {
      await createChallenge({
        opponent_id: player.user.id,
        sport_id: tennis.id,
        scheduled_for: scheduledFor,
        location: location || null,
        message: message || null,
        rated,
      })
      setShowChallenge(false)
      successHaptic()
      notify(`✓ ${t("challenges.sent")}`)
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  const sendMessage = async () => {
    try {
      const c = await openConversation(player.user.id)
      router.push(`/chat/${c.id}`)
    } catch (err) {
      setError(unwrapError(err).message)
    }
  }

  const toggleBlock = async () => {
    if (!isBlocked) {
      const ok = await confirmDestructive({
        title: t("block.block"),
        message: t("block.confirm"),
        confirmLabel: t("block.block"),
        cancelLabel: t("common.cancel"),
      })
      if (!ok) return
      try {
        await blockUser(player.user.id)
        setIsBlocked(true)
      } catch (err) { setError(unwrapError(err).message) }
      return
    }
    try {
      await unblockUser(player.user.id)
      setIsBlocked(false)
    } catch (err) { setError(unwrapError(err).message) }
  }

  const sendReport = async () => {
    if (!reportReason) return
    setSubmitting(true)
    setReportError(null)
    try {
      const { blocked } = await reportUser({
        user_id: player.user.id,
        reason: reportReason,
        details: reportDetails || null,
        block: reportAndBlock,
      })
      if (blocked) setIsBlocked(true)
      setReported(true)
      setShowReport(false)
      notify(`✓ ${t("report.sent")}`)
    } catch (err) {
      setReportError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <ScrollView
      contentInsetAdjustmentBehavior="automatic"
      style={{ backgroundColor: colors.bg, flex: 1 }}
      contentContainerStyle={{ padding: 16, gap: 16 }}
      // Same reason as the leaderboard: after typing a message, "Send" has to
      // work on the first tap, not on the one after the keyboard closes.
      keyboardShouldPersistTaps="handled"
    >
      <Stack.Screen options={{ title: player.user.full_name || "" }} />

      <View style={styles.card}>
        <View style={{ flexDirection: "row", alignItems: "center", gap: 16 }}>
          <Avatar user={player.user} size={80} />
          <View style={{ flex: 1 }}>
            <Text style={styles.name}>{player.user.full_name || "—"}</Text>
            {player.user.city && <Text style={styles.city}>{player.user.city}{player.user.district && `, ${player.user.district}`}</Text>}
            <View style={{ flexDirection: "row", alignItems: "baseline", gap: 8, marginTop: 6 }}>
              {player.provisional ? (
                <Text style={[ styles.score, { color: colors.muted, fontSize: 14, fontWeight: "500" } ]}>{t("rating.calibrating", { defaultValue: "Calibrating" })}</Text>
              ) : (
                <Text style={styles.score}>{fmtRating(player.score)}</Text>
              )}
              <Text style={styles.matches}>{t("leaderboard.matches_count", { count: player.matches_played })}</Text>
              {player.rank !== null && <Text style={styles.rank}>#{player.rank}</Text>}
            </View>
            {player.provisional && player.level && (
              <Text style={{ fontSize: 13, fontWeight: "700", color: colors.hotText, marginTop: 2 }}>{ntrpText(t, player.level, player.provisional)}</Text>
            )}
            {player.user.phone ? (
              <Text style={{ fontSize: 13, color: colors.muted, marginTop: 6 }}>
                {t("players.phone")}:{" "}
                <Text
                  style={{ color: colors.hotText, fontWeight: "600" }}
                  onPress={() => Linking.openURL(`tel:${player.user.phone}`)}
                  accessibilityRole="link"
                >
                  {player.user.phone}
                </Text>
              </Text>
            ) : null}
            {player.user.bio ? (
              <Text style={{ fontSize: 13, color: colors.muted, marginTop: 8, lineHeight: 19 }}>{player.user.bio}</Text>
            ) : null}
            {player.provisional && (
              <Text style={{ fontSize: 11, color: colors.muted, marginTop: 4 }}>
                {t("rating.calibrating_hint", { count: player.matches_to_calibrate })}
              </Text>
            )}
            {/* What a stranger wants to know before agreeing to meet: how sure
                the number is, whether this player turns up, and whether it
                would be a game. */}
            <View style={{ marginTop: 6, gap: 2 }}>
              {player.matches_played > 0 && (
                <Text style={styles.fact}>{t("players.reliability", { pct: player.reliability })}</Text>
              )}
              {player.turnout && player.turnout.attended + player.turnout.missed > 0 && (
                <Text style={styles.fact}>
                  {t("players.turnout", { attended: player.turnout.attended, total: player.turnout.attended + player.turnout.missed })}
                </Text>
              )}
              {player.regular_at?.map((r) => <CourtRegularBadge key={r.court_id} regular={r} />)}
              {!isMe && player.even_match && <Text style={[ styles.fact, styles.even ]}><Glyph name="balance" size={12} color={colors.win} /> {t("players.even_match")}</Text>}
              {!isMe && player.win_chance != null && (
                <Text style={styles.fact}>{t("players.win_chance", { pct: player.win_chance })}</Text>
              )}
            </View>
          </View>
        </View>

        {error && !showChallenge && <Text style={styles.error}>{error}</Text>}

        {user && !isMe && (
          <View style={{ gap: 8, marginTop: 16 }}>
            {!isBlocked && (
              <>
                <Pressable style={styles.primaryBtn} onPress={() => setShowChallenge(!showChallenge)}>
                  <Text style={styles.primaryBtnText}>{t("challenges.propose_challenge", { defaultValue: "Challenge" })}</Text>
                </Pressable>
                <Pressable style={styles.secondaryBtn} onPress={sendMessage}>
                  <Text style={styles.secondaryBtnText}>{t("chat.message_button", { defaultValue: "Message" })}</Text>
                </Pressable>
              </>
            )}
            {/* Blocking is rare and drastic: a quiet link beside reporting, not
                a red button as wide as "Challenge". Once blocked, unblocking is
                the one thing left to do, so it is a button. */}
            {isBlocked && (
              <Pressable style={styles.secondaryBtn} onPress={toggleBlock}>
                <Text style={styles.secondaryBtnText}>{t("block.unblock")}</Text>
              </Pressable>
            )}
            <View style={{ flexDirection: "row", justifyContent: "center", gap: 20, marginTop: 4 }}>
              {!isBlocked && (
                <Pressable onPress={toggleBlock} hitSlop={10}>
                  <Text style={styles.reportLink}>{t("block.block")}</Text>
                </Pressable>
              )}
              {reported ? (
                <Text style={styles.reportedNote}>{t("report.already")}</Text>
              ) : (
                <Pressable onPress={() => setShowReport(true)} hitSlop={10}>
                  <Text style={styles.reportLink}>{t("report.report")}</Text>
                </Pressable>
              )}
            </View>
          </View>
        )}

        <Modal
          transparent
          animationType="slide"
          visible={showReport}
          onRequestClose={() => setShowReport(false)}
        >
          <Pressable style={styles.sheetBackdrop} onPress={() => setShowReport(false)} accessibilityLabel={t("common.cancel")} />
          <View style={styles.sheet}>
            <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ gap: 12 }}>
              <Text style={styles.sheetTitle}>{t("report.title")}</Text>
              <Text style={styles.sheetLead}>{t("report.lead")}</Text>

              <Text style={styles.fieldLabel}>{t("report.reason_label")}</Text>
              {REPORT_REASONS.map((reason) => (
                <Pressable
                  key={reason}
                  style={styles.reasonRow}
                  accessibilityRole="radio"
                  accessibilityState={{ checked: reportReason === reason }}
                  onPress={() => setReportReason(reason)}
                >
                  <View style={[styles.radio, reportReason === reason && styles.radioOn]}>
                    {reportReason === reason && <View style={styles.radioDot} />}
                  </View>
                  <Text style={styles.reasonText}>{t(`report.reasons.${reason}`)}</Text>
                </Pressable>
              ))}

              <Text style={styles.fieldLabel}>{t("report.details_label")}</Text>
              <TextInput
                style={[styles.input, { minHeight: 80 }]}
                multiline
                maxLength={1000}
                placeholder={t("report.details_placeholder")}
                value={reportDetails}
                onChangeText={setReportDetails}
              />

              {!isBlocked && (
                <View style={styles.switchRow}>
                  <View style={{ flex: 1 }}>
                    <Text style={styles.reasonText}>{t("report.also_block")}</Text>
                    <Text style={styles.switchHint}>{t("report.also_block_hint")}</Text>
                  </View>
                  <Switch accessibilityLabel={t("report.also_block")} value={reportAndBlock} onValueChange={setReportAndBlock} trackColor={{ true: colors.hot, false: colors.line }} thumbColor={colors.surface} />
                </View>
              )}

              {reportError && <Text style={styles.error}>{reportError}</Text>}

              <View style={{ flexDirection: "row", gap: 8, justifyContent: "flex-end" }}>
                <Pressable style={styles.secondaryBtn} onPress={() => setShowReport(false)}>
                  <Text style={styles.secondaryBtnText}>{t("common.cancel", { defaultValue: "Cancel" })}</Text>
                </Pressable>
                <Pressable
                  style={[styles.primaryBtn, (submitting || !reportReason) && { opacity: 0.5 }]}
                  onPress={sendReport}
                  disabled={submitting || !reportReason}
                >
                  <Text style={styles.primaryBtnText}>{submitting ? "…" : t("report.send")}</Text>
                </Pressable>
              </View>
            </ScrollView>
          </View>
        </Modal>

        {showChallenge && user && !isMe && (
          <View style={{ marginTop: 16, gap: 8, borderTopWidth: 1, borderTopColor: colors.line, paddingTop: 16 }}>
            <Text style={styles.fieldLabel}>{t("challenges.scheduled_for_label", { defaultValue: "When" })}</Text>
            <WhenField value={when} onChange={setWhen} />

            <Text style={styles.fieldLabel}>{t("challenges.location_label", { defaultValue: "Where" })}</Text>
            {courts.length > 0 && (
              <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
                {courts.map((c) => (
                  <Pressable
                    key={c.id}
                    onPress={() => setLocation(location === c.label ? "" : c.label)}
                    style={[styles.chip, location === c.label && styles.chipActive]}
                    accessibilityState={{ selected: location === c.label }}
                  >
                    <Text style={[styles.chipText, location === c.label && styles.chipTextActive]}>{c.name}</Text>
                  </Pressable>
                ))}
              </ScrollView>
            )}
            <Text style={styles.switchHint}>{t("challenges.place_hint")}</Text>
            <TextInput
              style={styles.input}
              placeholder={t("challenges.location_placeholder", { defaultValue: "Almaty Arena, court 3" })}
              value={location}
              onChangeText={setLocation}
              maxLength={200}
            />

            <Text style={styles.fieldLabel}>
              {t("challenges.message_label", { defaultValue: "Message (optional)" })}
            </Text>
            <TextInput
              style={[styles.input, { minHeight: 80 }]}
              multiline
              value={message}
              onChangeText={setMessage}
            />
            <RatedToggle value={rated} onChange={setRated} />
            {/* Beside the button that was pressed, not at the top of the card. */}
            {error && <Text style={styles.error} accessibilityRole="alert">{error}</Text>}
            <View style={{ flexDirection: "row", gap: 8, justifyContent: "flex-end" }}>
              <Pressable style={styles.secondaryBtn} onPress={() => setShowChallenge(false)}>
                <Text style={styles.secondaryBtnText}>{t("common.cancel", { defaultValue: "Cancel" })}</Text>
              </Pressable>
              <Pressable style={[styles.primaryBtn, submitting && { opacity: 0.5 }]} onPress={sendChallenge} disabled={submitting}>
                <Text style={styles.primaryBtnText}>{submitting ? "…" : t("challenges.send", { defaultValue: "Send" })}</Text>
              </Pressable>
            </View>
          </View>
        )}
      </View>
    </ScrollView>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  fieldLabel: { fontSize: 14, fontWeight: "600" },
  sheetBackdrop: { flex: 1, backgroundColor: "rgba(0,0,0,0.35)" },
  sheet: { backgroundColor: colors.surface, padding: 16, paddingBottom: 32, gap: 12, borderTopLeftRadius: 16, borderTopRightRadius: 16, maxHeight: "85%" },
  sheetTitle: { fontSize: 18, fontWeight: "700" },
  sheetLead: { fontSize: 13, color: colors.muted, lineHeight: 18 },
  reportLink: { fontSize: 13, color: colors.muted, textDecorationLine: "underline" },
  reportedNote: { fontSize: 12, color: colors.muted, textAlign: "center" },
  reasonRow: { flexDirection: "row", alignItems: "center", gap: 10, paddingVertical: 6 },
  reasonText: { fontSize: 14, color: colors.text, flexShrink: 1 },
  radio: { width: 20, height: 20, borderRadius: 10, borderWidth: 1, borderColor: colors.line, alignItems: "center", justifyContent: "center" },
  radioOn: { borderColor: colors.hot },
  radioDot: { width: 10, height: 10, borderRadius: 5, backgroundColor: colors.hot },
  switchRow: { flexDirection: "row", alignItems: "center", gap: 12, paddingVertical: 4 },
  switchHint: { fontSize: 12, color: colors.muted, marginTop: 2 },
  chipRow: { gap: 8, paddingVertical: 2 },
  chip: {
    paddingHorizontal: 12,
    paddingVertical: 8,
    borderRadius: 999,
    borderWidth: 1,
    borderColor: colors.line,
    backgroundColor: colors.surface,
  },
  chipActive: { backgroundColor: colors.hot, borderColor: colors.hot },
  chipText: { fontSize: 13, color: colors.text },
  chipTextActive: { color: colors.hotInk, fontWeight: "600" },
  center: { flex: 1, justifyContent: "center", alignItems: "center" },
  card: { backgroundColor: colors.surface, borderRadius: 12, padding: 16, borderWidth: 1, borderColor: colors.line },
  name: { fontSize: 22, fontWeight: "700" },
  city: { fontSize: 13, color: colors.muted, marginTop: 2 },
  score: { fontSize: 28, fontFamily: fonts.displayHeavy },
  fact: { fontSize: 12, color: colors.muted },
  even: { color: colors.win, fontWeight: "600" },
  matches: { fontSize: 12, color: colors.muted },
  rank: { fontSize: 12, color: colors.muted },
  primaryBtn: { backgroundColor: colors.hot, padding: 12, borderRadius: 8, alignItems: "center" },
  primaryBtnText: { color: colors.hotInk, fontWeight: "600" },
  secondaryBtn: { backgroundColor: colors.surface2, padding: 12, borderRadius: 8, alignItems: "center" },
  secondaryBtnText: { color: colors.text, fontWeight: "600" },
  input: { backgroundColor: colors.surface, borderWidth: 1, borderColor: colors.line, borderRadius: 8, padding: 12, fontSize: 14 },
  error: { color: colors.loss, marginTop: 8 },
})
