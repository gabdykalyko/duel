import { useEffect, useState } from "react"
import { Alert, Image, Pressable, ScrollView, StyleSheet, Text, TextInput, View } from "react-native"
import { router, Stack, useLocalSearchParams } from "expo-router"
import { useTranslation } from "react-i18next"
import {
  blockUser,
  createChallenge,
  listBlocks,
  listPlayers,
  listSports,
  openConversation,
  type PlayerListItem,
  type Sport,
  unblockUser,
  unwrapError,
} from "../../lib/api"
import { useAuth } from "../../lib/auth"

export default function PlayerScreen() {
  const { id } = useLocalSearchParams<{ id: string }>()
  const playerId = Number(id)
  const { t } = useTranslation()
  const { user } = useAuth()
  const [player, setPlayer] = useState<PlayerListItem | null>(null)
  const [sports, setSports] = useState<Sport[]>([])
  const [isBlocked, setIsBlocked] = useState(false)
  const [showChallenge, setShowChallenge] = useState(false)
  const [message, setMessage] = useState("")
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)

  useEffect(() => {
    listSports().then(setSports)
    listPlayers({ sport: "tennis", per_page: 100 }).then((res) => {
      setPlayer(res.players.find((p) => p.user.id === playerId) || null)
    })
    if (user) listBlocks().then((bs) => setIsBlocked(bs.some((b) => b.id === playerId)))
  }, [playerId, user])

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
      await createChallenge({ opponent_id: player.user.id, sport_id: tennis.id, message: message || null })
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
    <ScrollView style={{ backgroundColor: "#fafafa", flex: 1 }} contentContainerStyle={{ padding: 16, gap: 16 }}>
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
              <Text style={styles.score}>{player.score}</Text>
              <Text style={styles.matches}>{player.matches_played} {t("leaderboard.matches")}</Text>
              <Text style={styles.rank}>#{player.rank}</Text>
            </View>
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
            <Text style={{ fontSize: 14, fontWeight: "600" }}>
              {t("challenges.message_label", { defaultValue: "Message (optional)" })}
            </Text>
            <TextInput
              style={[styles.input, { minHeight: 80 }]}
              multiline
              placeholder="Saturday 10am at Almaty Arena?"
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
