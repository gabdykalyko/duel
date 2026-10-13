import { useEffect, useState } from "react"
import { Pressable, ScrollView, StyleSheet, Text, TextInput } from "react-native"
import { router, Stack } from "expo-router"
import { useTranslation } from "react-i18next"
import {
  type CityOption,
  type Court,
  createOpenGame,
  listCities,
  listCourts,
  listSports,
  type Sport,
  unwrapError,
} from "../../lib/api"
import { useAuth } from "../../lib/auth"
import WhenField from "../../components/WhenField"

// Matches OpenGame::HORIZON and NOTE_LIMIT on the API.
const HORIZON_DAYS = 14
const NOTE_LIMIT = 300

export default function NewOpenGame() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [sports, setSports] = useState<Sport[]>([])
  const [cities, setCities] = useState<CityOption[]>([])
  const [picked, setPicked] = useState("")
  const [courts, setCourts] = useState<Court[]>([])
  const [when, setWhen] = useState<Date | null>(null)
  const [location, setLocation] = useState("")
  const [note, setNote] = useState("")
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)

  // Until one is picked, the player's own city stands in.
  const city = picked || user?.city || cities[0]?.value || ""

  useEffect(() => {
    listSports().then(setSports)
    listCities().then((r) => setCities(r.cities)).catch(() => setCities([]))
  }, [])

  // A court we have not listed must never make a posting impossible, so the
  // field stays free text and the chips only offer what we know.
  useEffect(() => {
    if (!city) return
    listCourts(city).then(setCourts).catch(() => setCourts([]))
  }, [city])

  const maxDate = new Date()
  maxDate.setDate(maxDate.getDate() + HORIZON_DAYS)

  const submit = async () => {
    if (!when || !location.trim()) {
      setError(t("games.fill_when_where"))
      return
    }
    const tennis = sports.find((s) => s.slug === "tennis")
    if (!tennis) return
    setSubmitting(true)
    setError(null)
    try {
      const court = courts.find((c) => c.label === location.trim())
      await createOpenGame({
        sport_id: tennis.id,
        starts_at: when.toISOString(),
        city,
        location: location.trim(),
        court_id: court?.id ?? null,
        note: note.trim() || null,
      })
      router.back()
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <ScrollView style={{ flex: 1, backgroundColor: "#fff" }} contentContainerStyle={{ padding: 16, gap: 10 }} keyboardShouldPersistTaps="handled">
      <Stack.Screen options={{ title: t("games.post") }} />

      <Text style={styles.label}>{t("challenges.scheduled_for_label", { defaultValue: "When" })}</Text>
      <WhenField value={when} onChange={setWhen} maxDate={maxDate} />

      <Text style={styles.label}>{t("games.city")}</Text>
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
        {cities.map((c) => (
          <Pressable key={c.value} style={[styles.chip, city === c.value && styles.chipActive]} onPress={() => setPicked(c.value)}>
            <Text style={[styles.chipText, city === c.value && styles.chipTextActive]}>{c.label}</Text>
          </Pressable>
        ))}
      </ScrollView>

      <Text style={styles.label}>{t("challenges.location_label", { defaultValue: "Where" })}</Text>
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

      <Text style={styles.label}>{t("games.note_label")}</Text>
      <TextInput
        style={[styles.input, { minHeight: 80, textAlignVertical: "top" }]}
        multiline
        placeholder={t("games.note_placeholder")}
        value={note}
        onChangeText={setNote}
        maxLength={NOTE_LIMIT}
      />
      <Text style={styles.hint}>{t("games.note_hint")}</Text>

      {error && <Text style={styles.error}>{error}</Text>}

      <Pressable style={[styles.primaryBtn, submitting && { opacity: 0.5 }]} onPress={submit} disabled={submitting}>
        <Text style={styles.primaryBtnText}>{submitting ? "…" : t("games.publish")}</Text>
      </Pressable>
    </ScrollView>
  )
}

const styles = StyleSheet.create({
  label: { fontSize: 14, fontWeight: "600", marginTop: 6 },
  hint: { fontSize: 12, color: "#71717a" },
  chipRow: { gap: 8, paddingVertical: 2 },
  chip: { paddingHorizontal: 12, paddingVertical: 8, borderRadius: 999, borderWidth: 1, borderColor: "#e4e4e7", backgroundColor: "#fff" },
  chipActive: { backgroundColor: "#7c3aed", borderColor: "#7c3aed" },
  chipText: { fontSize: 13, color: "#3f3f46" },
  chipTextActive: { color: "#fff", fontWeight: "600" },
  input: { backgroundColor: "#fff", borderWidth: 1, borderColor: "#e5e5e5", borderRadius: 8, padding: 12, fontSize: 14 },
  error: { color: "#dc2626" },
  primaryBtn: { backgroundColor: "#7c3aed", padding: 14, borderRadius: 8, alignItems: "center", marginTop: 8 },
  primaryBtnText: { color: "#fff", fontWeight: "600" },
})
