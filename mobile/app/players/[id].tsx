import { useEffect, useMemo, useState } from "react"
import { Alert, Image, Pressable, ScrollView, StyleSheet, Text, TextInput, View } from "react-native"
import { router, Stack, useLocalSearchParams } from "expo-router"
import { useTranslation } from "react-i18next"
import {
  blockUser,
  createChallenge,
  getPlayer,
  listBlocks,
  listCourts,
  listSports,
  openConversation,
  type PlayerListItem,
  type Court,
  type Sport,
  unblockUser,
  unwrapError,
} from "../../lib/api"
import { useAuth } from "../../lib/auth"

const DAYS_AHEAD = 7
const HOURS = [ 8, 10, 12, 14, 16, 18, 20 ]

function dayLabel(offset: number, lang: string, today: string, tomorrow: string) {
  if (offset === 0) return today
  if (offset === 1) return tomorrow
  const d = new Date()
  d.setDate(d.getDate() + offset)
  return d.toLocaleDateString(lang, { weekday: "short", day: "numeric" })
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
  const [dayOffset, setDayOffset] = useState<number | null>(null)
  const [hour, setHour] = useState<number | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)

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
    if (user) listBlocks().then((bs) => setIsBlocked(bs.some((b) => b.id === playerId)))
  }, [playerId, user])

  const scheduledFor = useMemo(() => {
    if (dayOffset === null || hour === null) return null
    const when = new Date()
    when.setDate(when.getDate() + dayOffset)
    when.setHours(hour, 0, 0, 0)
    return when.toISOString()
  }, [dayOffset, hour])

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
                {isBlocked ? t("block.unblock", { defaultValue: "Unblock" }) : t("block.block", { defaultValue: "Block" })}
              </Text>
            </Pressable>
          </View>
        )}

        {showChallenge && user && !isMe && (
          <View style={{ marginTop: 16, gap: 8, borderTopWidth: 1, borderTopColor: "#f4f4f5", paddingTop: 16 }}>
            <Text style={styles.fieldLabel}>{t("challenges.scheduled_for_label", { defaultValue: "When" })}</Text>
            <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
              {Array.from({ length: DAYS_AHEAD }, (_, i) => i).map((offset) => (
                <Pressable
                  key={offset}
                  onPress={() => setDayOffset(dayOffset === offset ? null : offset)}
                  style={[styles.chip, dayOffset === offset && styles.chipActive]}
                >
                  <Text style={[styles.chipText, dayOffset === offset && styles.chipTextActive]}>
                    {dayLabel(
                      offset,
                      i18n.resolvedLanguage || "ru",
                      t("challenges.today", { defaultValue: "Today" }),
                      t("challenges.tomorrow", { defaultValue: "Tomorrow" }),
                    )}
                  </Text>
                </Pressable>
              ))}
            </ScrollView>
            <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
              {HOURS.map((h) => (
                <Pressable
                  key={h}
                  onPress={() => setHour(hour === h ? null : h)}
                  style={[styles.chip, hour === h && styles.chipActive]}
                >
                  <Text style={[styles.chipText, hour === h && styles.chipTextActive]}>{`${h}:00`}</Text>
                </Pressable>
              ))}
            </ScrollView>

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
