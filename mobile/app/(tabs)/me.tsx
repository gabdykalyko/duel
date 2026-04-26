import { Image, Pressable, ScrollView, StyleSheet, Text, View } from "react-native"
import { useTranslation } from "react-i18next"
import { useAuth } from "../../lib/auth"

export default function Me() {
  const { t } = useTranslation()
  const { user, logout } = useAuth()
  if (!user) return null

  return (
    <ScrollView style={{ backgroundColor: "#fafafa", flex: 1 }} contentContainerStyle={{ padding: 16, gap: 16 }}>
      <View style={styles.card}>
        <View style={{ flexDirection: "row", gap: 16, alignItems: "center" }}>
          {user.photo_url ? (
            <Image source={{ uri: user.photo_url }} style={styles.avatar} />
          ) : (
            <View style={[styles.avatar, styles.avatarFallback]}>
              <Text style={styles.avatarText}>{(user.first_name?.[0] || user.email[0]).toUpperCase()}</Text>
            </View>
          )}
          <View>
            <Text style={styles.name}>{user.full_name || user.email}</Text>
            <Text style={styles.email}>{user.email}</Text>
            {user.city && <Text style={styles.city}>{user.city}{user.district && `, ${user.district}`}</Text>}
          </View>
        </View>
      </View>

      <View style={styles.card}>
        <Text style={styles.sectionTitle}>{t("me.ratings")}</Text>
        {user.ratings.length === 0 ? (
          <Text style={{ color: "#71717a", marginTop: 8 }}>{t("me.no_ratings")}</Text>
        ) : (
          user.ratings.map((r) => (
            <View key={r.id} style={styles.ratingRow}>
              <View>
                <Text style={{ fontWeight: "600" }}>{r.sport_name}</Text>
                <Text style={{ color: "#71717a", fontSize: 12 }}>
                  {r.matches_played} {t("leaderboard.matches")}
                </Text>
              </View>
              <Text style={styles.score}>{r.score}</Text>
            </View>
          ))
        )}
      </View>

      <Pressable style={styles.logoutButton} onPress={logout}>
        <Text style={styles.logoutText}>{t("me.logout")}</Text>
      </Pressable>
    </ScrollView>
  )
}

const styles = StyleSheet.create({
  card: { backgroundColor: "#fff", borderRadius: 12, padding: 16, borderWidth: 1, borderColor: "#e5e5e5" },
  avatar: { width: 64, height: 64, borderRadius: 32, backgroundColor: "#e4e4e7" },
  avatarFallback: { justifyContent: "center", alignItems: "center" },
  avatarText: { fontSize: 24, fontWeight: "700", color: "#52525b" },
  name: { fontSize: 20, fontWeight: "700" },
  email: { fontSize: 14, color: "#71717a" },
  city: { fontSize: 13, color: "#71717a", marginTop: 2 },
  sectionTitle: { fontSize: 16, fontWeight: "700" },
  ratingRow: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", paddingVertical: 8, borderTopWidth: 1, borderTopColor: "#f4f4f5", marginTop: 8 },
  score: { fontSize: 22, fontWeight: "700" },
  logoutButton: { backgroundColor: "#fff", padding: 14, borderRadius: 8, alignItems: "center", borderWidth: 1, borderColor: "#e5e5e5" },
  logoutText: { color: "#dc2626", fontWeight: "600" },
})
