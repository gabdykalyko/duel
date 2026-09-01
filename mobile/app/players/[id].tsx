import { useEffect, useMemo, useState } from "react"
import { Alert, Image, Linking, Modal, Platform, Pressable, ScrollView, StyleSheet, Switch, Text, TextInput, View } from "react-native"
import { router, Stack, useLocalSearchParams } from "expo-router"
import DateTimePicker, { type DateTimePickerEvent } from "@react-native-community/datetimepicker"
import { useTranslation } from "react-i18next"
import {
  blockUser,
  createChallenge,
  getPlayer,
  listBlocks,
  listCourts,
  listReports,
  listSports,
  openConversation,
  type PlayerListItem,
  type Court,
  REPORT_REASONS,
  type ReportReason,
  reportUser,
  type Sport,
  unblockUser,
  unwrapError,
} from "../../lib/api"
import { useAuth } from "../../lib/auth"

// A sensible first offer when the picker opens on nothing: tomorrow evening,
// which is when courts in Almaty actually get booked.
function defaultWhen() {
  const d = new Date()
  d.setDate(d.getDate() + 1)
  d.setHours(19, 0, 0, 0)
  return d
}

export default function PlayerScreen() {
  const { id } = useLocalSearchParams<{ id: string }>()
  const playerId = Number(id)
  const { t, i18n } = useTranslation()
  const { user } = useAuth()
  const [player, setPlayer] = useState<PlayerListItem | null>(null)
  const [notFound, setNotFound] = useState(false)
  const [sports, setSports] = useState<Sport[]>([])
  const [courts, setCourts] = useState<Court[]>([])
  const [isBlocked, setIsBlocked] = useState(false)
  const [showChallenge, setShowChallenge] = useState(false)
  const [message, setMessage] = useState("")
  const [location, setLocation] = useState("")
  const [when, setWhen] = useState<Date | null>(null)
  const [picking, setPicking] = useState<"date" | "time" | null>(null)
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
    getPlayer(playerId)
      .then((p) => {
        setPlayer(p)
        setNotFound(false)
      })
      .catch(() => {
        setPlayer(null)
        setNotFound(true)
      })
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

  // Android hands back a dialog result and closes itself; iOS renders inline
  // and stays until it is dismissed.
  const onPicked = (event: DateTimePickerEvent, selected?: Date) => {
    if (Platform.OS === "android") setPicking(null)
    if (event.type === "dismissed" || !selected) return
    setWhen(selected)
  }

  if (notFound) {
    return (
      <View style={styles.center}>
        <Stack.Screen options={{ title: "" }} />
        <Text style={{ fontWeight: "600" }}>{t("players.not_found", { defaultValue: "Player not found" })}</Text>
        <Text style={{ color: "#71717a", textAlign: "center", marginTop: 6 }}>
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
    setSubmitting(true)
    setError(null)
    try {
      await createChallenge({
        opponent_id: player.user.id,
        sport_id: tennis.id,
        scheduled_for: scheduledFor,
        location: location || null,
        message: message || null,
      })
      setShowChallenge(false)
      Alert.alert("✓", t("player.challenge_sent", { defaultValue: "Challenge sent" }))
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
      Alert.alert(
        t("block.block"),
        t("block.confirm"),
        [
          { text: t("common.cancel", { defaultValue: "Cancel" }), style: "cancel" },
          {
            text: t("block.block"),
            style: "destructive",
            onPress: async () => {
              try {
                await blockUser(player.user.id)
                setIsBlocked(true)
              } catch (err) { setError(unwrapError(err).message) }
            },
          },
        ],
      )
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
      Alert.alert("✓", t("report.sent"))
    } catch (err) {
      setReportError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <ScrollView
      style={{ backgroundColor: "#fafafa", flex: 1 }}
      contentContainerStyle={{ padding: 16, gap: 16 }}
      // Same reason as the leaderboard: after typing a message, "Send" has to
      // work on the first tap, not on the one after the keyboard closes.
      keyboardShouldPersistTaps="handled"
    >
      <Stack.Screen options={{ title: player.user.full_name || "" }} />

      <View style={styles.card}>
        <View style={{ flexDirection: "row", alignItems: "center", gap: 16 }}>
          {player.user.photo_url ? (
            <Image source={{ uri: player.user.photo_url }} style={styles.avatar} />
          ) : (
            <View style={[styles.avatar, styles.avatarFallback]}>
              <Text style={styles.avatarText}>{(player.user.first_name?.[0] || "?").toUpperCase()}</Text>
            </View>
          )}
          <View style={{ flex: 1 }}>
            <Text style={styles.name}>{player.user.full_name || "—"}</Text>
            {player.user.city && <Text style={styles.city}>{player.user.city}{player.user.district && `, ${player.user.district}`}</Text>}
            <View style={{ flexDirection: "row", alignItems: "baseline", gap: 8, marginTop: 6 }}>
              {player.provisional ? (
                <Text style={[ styles.score, { color: "#a1a1aa", fontSize: 14, fontWeight: "500" } ]}>{t("rating.calibrating", { defaultValue: "Calibrating" })}</Text>
              ) : (
                <Text style={styles.score}>{player.score}</Text>
              )}
              <Text style={styles.matches}>{player.matches_played} {t("leaderboard.matches")}</Text>
              {player.rank !== null && <Text style={styles.rank}>#{player.rank}</Text>}
            </View>
            {player.user.phone ? (
              <Text style={{ fontSize: 13, color: "#71717a", marginTop: 6 }}>
                {t("players.phone")}:{" "}
                <Text
                  style={{ color: "#7c3aed", fontWeight: "600" }}
                  onPress={() => Linking.openURL(`tel:${player.user.phone}`)}
                >
                  {player.user.phone}
                </Text>
              </Text>
            ) : null}
            {player.user.bio ? (
              <Text style={{ fontSize: 13, color: "#52525b", marginTop: 8, lineHeight: 19 }}>{player.user.bio}</Text>
            ) : null}
            {player.provisional && (
              <Text style={{ fontSize: 11, color: "#a1a1aa", marginTop: 4 }}>
                {t("rating.calibrating_hint", { count: player.matches_to_calibrate, defaultValue: `${player.matches_to_calibrate} more matches` })}
              </Text>
            )}
          </View>
        </View>

        {error && <Text style={styles.error}>{error}</Text>}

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
            <Pressable style={isBlocked ? styles.secondaryBtn : styles.dangerBtn} onPress={toggleBlock}>
              <Text style={isBlocked ? styles.secondaryBtnText : styles.dangerBtnText}>
                {isBlocked ? t("block.unblock") : t("block.block")}
              </Text>
            </Pressable>
            {reported ? (
              <Text style={styles.reportedNote}>{t("report.already")}</Text>
            ) : (
              <Pressable onPress={() => setShowReport(true)} hitSlop={8} style={{ alignSelf: "center" }}>
                <Text style={styles.reportLink}>{t("report.report")}</Text>
              </Pressable>
            )}
          </View>
        )}

        <Modal
          transparent
          animationType="slide"
          visible={showReport}
          onRequestClose={() => setShowReport(false)}
        >
          <Pressable style={styles.sheetBackdrop} onPress={() => setShowReport(false)} />
          <View style={styles.sheet}>
            <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ gap: 12 }}>
              <Text style={styles.sheetTitle}>{t("report.title")}</Text>
              <Text style={styles.sheetLead}>{t("report.lead")}</Text>

              <Text style={styles.fieldLabel}>{t("report.reason_label")}</Text>
              {REPORT_REASONS.map((reason) => (
                <Pressable
                  key={reason}
                  style={styles.reasonRow}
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
                  <Switch value={reportAndBlock} onValueChange={setReportAndBlock} />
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
          <View style={{ marginTop: 16, gap: 8, borderTopWidth: 1, borderTopColor: "#f4f4f5", paddingTop: 16 }}>
            <Text style={styles.fieldLabel}>{t("challenges.scheduled_for_label", { defaultValue: "When" })}</Text>
            {/* A week of chips could not express "next Saturday" or 19:00, and
                those are most of the games. The platform's own calendar can. */}
            <View style={{ flexDirection: "row", gap: 8, alignItems: "center" }}>
              <Pressable style={styles.field} onPress={() => setPicking("date")}>
                <Text style={when ? styles.fieldValue : styles.fieldPlaceholder}>
                  {when
                    ? when.toLocaleDateString(i18n.resolvedLanguage || "ru", { weekday: "short", day: "numeric", month: "long" })
                    : t("challenges.pick_date", { defaultValue: "Pick a date" })}
                </Text>
              </Pressable>
              <Pressable style={[styles.field, { flex: 0, minWidth: 92 }]} onPress={() => setPicking("time")}>
                <Text style={when ? styles.fieldValue : styles.fieldPlaceholder}>
                  {when
                    ? when.toLocaleTimeString(i18n.resolvedLanguage || "ru", { hour: "2-digit", minute: "2-digit" })
                    : t("challenges.pick_time", { defaultValue: "Time" })}
                </Text>
              </Pressable>
              {when && (
                <Pressable onPress={() => setWhen(null)} hitSlop={8}>
                  <Text style={{ color: "#71717a", fontSize: 13 }}>{t("challenges.clear_when", { defaultValue: "Clear" })}</Text>
                </Pressable>
              )}
            </View>

            {picking !== null && (Platform.OS === "ios" ? (
              <Modal transparent animationType="slide" visible onRequestClose={() => setPicking(null)}>
                <Pressable style={styles.sheetBackdrop} onPress={() => setPicking(null)} />
                <View style={styles.sheet}>
                  <DateTimePicker
                    value={when ?? defaultWhen()}
                    mode={picking}
                    display={picking === "date" ? "inline" : "spinner"}
                    minimumDate={picking === "date" ? new Date() : undefined}
                    locale={i18n.resolvedLanguage || "ru"}
                    onChange={onPicked}
                  />
                  <Pressable style={styles.primaryBtn} onPress={() => setPicking(null)}>
                    <Text style={styles.primaryBtnText}>{t("common.done", { defaultValue: "Done" })}</Text>
                  </Pressable>
                </View>
              </Modal>
            ) : (
              <DateTimePicker
                value={when ?? defaultWhen()}
                mode={picking}
                minimumDate={picking === "date" ? new Date() : undefined}
                onChange={onPicked}
              />
            ))}

            <Text style={styles.fieldLabel}>{t("challenges.location_label", { defaultValue: "Where" })}</Text>
            {courts.length > 0 && (
              <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
                {courts.map((c) => (
                  <Pressable
                    key={c.id}
                    onPress={() => setLocation(location === c.label ? "" : c.label)}
                    style={[styles.chip, location === c.label && styles.chipActive]}
                  >
                    <Text style={[styles.chipText, location === c.label && styles.chipTextActive]}>{c.name}</Text>
                  </Pressable>
                ))}
              </ScrollView>
            )}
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

const styles = StyleSheet.create({
  fieldLabel: { fontSize: 14, fontWeight: "600" },
  field: { flex: 1, borderWidth: 1, borderColor: "#e4e4e7", borderRadius: 10, paddingHorizontal: 12, paddingVertical: 10, backgroundColor: "#fff" },
  fieldValue: { fontSize: 14, color: "#18181b" },
  fieldPlaceholder: { fontSize: 14, color: "#a1a1aa" },
  sheetBackdrop: { flex: 1, backgroundColor: "rgba(0,0,0,0.35)" },
  sheet: { backgroundColor: "#fff", padding: 16, paddingBottom: 32, gap: 12, borderTopLeftRadius: 16, borderTopRightRadius: 16, maxHeight: "85%" },
  sheetTitle: { fontSize: 18, fontWeight: "700" },
  sheetLead: { fontSize: 13, color: "#71717a", lineHeight: 18 },
  reportLink: { fontSize: 13, color: "#71717a", textDecorationLine: "underline" },
  reportedNote: { fontSize: 12, color: "#a1a1aa", textAlign: "center" },
  reasonRow: { flexDirection: "row", alignItems: "center", gap: 10, paddingVertical: 6 },
  reasonText: { fontSize: 14, color: "#18181b", flexShrink: 1 },
  radio: { width: 20, height: 20, borderRadius: 10, borderWidth: 1, borderColor: "#d4d4d8", alignItems: "center", justifyContent: "center" },
  radioOn: { borderColor: "#7c3aed" },
  radioDot: { width: 10, height: 10, borderRadius: 5, backgroundColor: "#7c3aed" },
  switchRow: { flexDirection: "row", alignItems: "center", gap: 12, paddingVertical: 4 },
  switchHint: { fontSize: 12, color: "#71717a", marginTop: 2 },
  chipRow: { gap: 8, paddingVertical: 2 },
  chip: {
    paddingHorizontal: 12,
    paddingVertical: 8,
    borderRadius: 999,
    borderWidth: 1,
    borderColor: "#e4e4e7",
    backgroundColor: "#fff",
  },
  chipActive: { backgroundColor: "#7c3aed", borderColor: "#7c3aed" },
  chipText: { fontSize: 13, color: "#3f3f46" },
  chipTextActive: { color: "#fff", fontWeight: "600" },
  center: { flex: 1, justifyContent: "center", alignItems: "center" },
  card: { backgroundColor: "#fff", borderRadius: 12, padding: 16, borderWidth: 1, borderColor: "#e5e5e5" },
  avatar: { width: 80, height: 80, borderRadius: 40, backgroundColor: "#e4e4e7" },
  avatarFallback: { justifyContent: "center", alignItems: "center" },
  avatarText: { fontSize: 28, fontWeight: "700", color: "#52525b" },
  name: { fontSize: 22, fontWeight: "700" },
  city: { fontSize: 13, color: "#71717a", marginTop: 2 },
  score: { fontSize: 28, fontWeight: "700" },
  matches: { fontSize: 12, color: "#71717a" },
  rank: { fontSize: 12, color: "#71717a" },
  primaryBtn: { backgroundColor: "#7c3aed", padding: 12, borderRadius: 8, alignItems: "center" },
  primaryBtnText: { color: "#fff", fontWeight: "600" },
  secondaryBtn: { backgroundColor: "#f4f4f5", padding: 12, borderRadius: 8, alignItems: "center" },
  secondaryBtnText: { color: "#18181b", fontWeight: "600" },
  dangerBtn: { backgroundColor: "#dc2626", padding: 12, borderRadius: 8, alignItems: "center" },
  dangerBtnText: { color: "#fff", fontWeight: "600" },
  input: { backgroundColor: "#fff", borderWidth: 1, borderColor: "#e5e5e5", borderRadius: 8, padding: 12, fontSize: 14 },
  error: { color: "#dc2626", marginTop: 8 },
})
