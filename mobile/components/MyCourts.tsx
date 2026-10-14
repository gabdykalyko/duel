import { useEffect, useState } from "react"
import { Switch, Text, View } from "react-native"
import { useTranslation } from "react-i18next"
import { type Court, followCourt, listCourts, unfollowCourt, unwrapError } from "../lib/api"

// "My courts" on the profile: tick the courts you play at, hear when somebody
// posts a game there (CourtFollowersJob on the API decides who is told).
export default function MyCourts({ city }: { city: string | null }) {
  const { t } = useTranslation()
  const [courts, setCourts] = useState<Court[] | null>(null)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    listCourts(city || undefined).then(setCourts).catch(() => setCourts([]))
  }, [city])

  const toggle = async (court: Court) => {
    setError(null)
    const on = !court.followed
    setCourts((list) => list?.map((c) => (c.id === court.id ? { ...c, followed: on } : c)) ?? null)
    try {
      await (on ? followCourt(court.id) : unfollowCourt(court.id))
    } catch (e) {
      setError(unwrapError(e).message)
      setCourts((list) => list?.map((c) => (c.id === court.id ? { ...c, followed: !on } : c)) ?? null)
    }
  }

  if (courts === null) return null
  return (
    <View style={{ backgroundColor: "#fff", borderRadius: 12, padding: 16, borderWidth: 1, borderColor: "#e5e5e5" }}>
      <Text style={{ fontSize: 16, fontWeight: "700" }}>{t("my_courts.title")}</Text>
      <Text style={{ fontSize: 13, color: "#71717a", marginTop: 4 }}>{t("my_courts.hint")}</Text>
      {error && <Text style={{ color: "#dc2626", marginTop: 6 }}>{error}</Text>}
      {courts.length === 0 ? (
        <Text style={{ color: "#71717a", marginTop: 8 }}>{t("my_courts.empty")}</Text>
      ) : (
        courts.map((c) => (
          <View key={c.id} style={{ flexDirection: "row", alignItems: "center", justifyContent: "space-between", paddingVertical: 8, gap: 12 }}>
            <Text style={{ flex: 1 }}>{c.label}</Text>
            <Switch value={!!c.followed} onValueChange={() => toggle(c)} accessibilityLabel={c.label} />
          </View>
        ))
      )}
    </View>
  )
}
