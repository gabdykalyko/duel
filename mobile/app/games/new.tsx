import { useEffect, useState } from "react"
import { ScrollView, StyleSheet, View } from "react-native"
import { Pressable } from "../../components/Pressable"
import { Text, TextInput } from "../../components/Text"
import { router, Stack } from "expo-router"
import { useTranslation } from "react-i18next"
import {
  type CityOption,
  type Court,
  createOpenGame,
  type Level,
  NTRP_LEVELS,
  listCities,
  listCourts,
  listSports,
  type Sport,
  unwrapError,
} from "../../lib/api"
import { useAuth } from "../../lib/auth"
import WhenField from "../../components/WhenField"
import RatedToggle from "../../components/RatedToggle"
import { usePalette, useStyles, type Palette } from "../../lib/theme"

// Matches OpenGame::HORIZON and NOTE_LIMIT on the API.
const HORIZON_DAYS = 14
const NOTE_LIMIT = 300
const LEVELS = NTRP_LEVELS

export default function NewOpenGame() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const { user } = useAuth()
  const [sports, setSports] = useState<Sport[]>([])
  const [cities, setCities] = useState<CityOption[]>([])
  const [picked, setPicked] = useState("")
  const [courts, setCourts] = useState<Court[]>([])
  const [when, setWhen] = useState<Date | null>(null)
  const [location, setLocation] = useState("")
  const [note, setNote] = useState("")
  const [rated, setRated] = useState(true)
  const [minLevel, setMinLevel] = useState<Level | null>(null)
  const [maxLevel, setMaxLevel] = useState<Level | null>(null)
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
        min_level: minLevel,
        max_level: maxLevel,
        rated,
      })
      router.back()
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <ScrollView automaticallyAdjustKeyboardInsets contentInsetAdjustmentBehavior="automatic" style={{ flex: 1, backgroundColor: colors.bg }} contentContainerStyle={{ padding: 16, gap: 10 }} keyboardShouldPersistTaps="handled">
      <Stack.Screen options={{ title: t("games.post") }} />

      <Text style={styles.label}>{t("challenges.scheduled_for_label", { defaultValue: "When" })}</Text>
      <WhenField value={when} onChange={(d) => { setWhen(d); setError(null) }} maxDate={maxDate} />

      <Text style={styles.label}>{t("games.city")}</Text>
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
        {cities.map((c) => (
          <Pressable key={c.value} style={[styles.chip, city === c.value && styles.chipActive]} accessibilityState={{ selected: city === c.value }} onPress={() => setPicked(c.value)}>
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
              accessibilityState={{ selected: location === c.label }}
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

      {/* Optional: who the author wants to play. Nobody outside it is stopped
          from answering; the feed just says so. */}
      <Text style={styles.label}>{t("games.level_label")}</Text>
      {([ [ "level_from", minLevel, setMinLevel ], [ "level_to", maxLevel, setMaxLevel ] ] as const).map(([key, value, set]) => (
        <View key={key} style={{ flexDirection: "row", alignItems: "center", gap: 8 }}>
          <Text style={styles.chipLead}>{t(`games.${key}`)}</Text>
          <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
            {[ null, ...LEVELS ].map((l) => (
              <Pressable key={l ?? "any"} style={[styles.chip, value === l && styles.chipActive]} accessibilityState={{ selected: value === l }} onPress={() => set(l)}>
                <Text style={[styles.chipText, value === l && styles.chipTextActive]}>{l ? t("levels.ntrp", { level: l }) : t("games.level_any")}</Text>
              </Pressable>
            ))}
          </ScrollView>
        </View>
      ))}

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
      <RatedToggle value={rated} onChange={setRated} />

      {error && <Text style={styles.error}>{error}</Text>}

      <Pressable style={[styles.primaryBtn, submitting && { opacity: 0.5 }]} onPress={submit} disabled={submitting}>
        <Text style={styles.primaryBtnText}>{submitting ? "…" : t("games.publish")}</Text>
      </Pressable>
    </ScrollView>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  label: { fontSize: 14, fontWeight: "600", marginTop: 6 },
  hint: { fontSize: 12, color: colors.muted },
  chipRow: { gap: 8, paddingVertical: 2, alignItems: "center" },
  // flexShrink 0: the chips scroll, the label never wraps ("Бастап" did in kk).
  chipLead: { fontSize: 13, color: colors.muted, minWidth: 36, flexShrink: 0 },
  chip: { paddingHorizontal: 12, paddingVertical: 8, borderRadius: 999, borderWidth: 1, borderColor: colors.line, backgroundColor: colors.surface },
  chipActive: { backgroundColor: colors.hot, borderColor: colors.hot },
  chipText: { fontSize: 13, color: colors.text },
  chipTextActive: { color: colors.hotInk, fontWeight: "600" },
  input: { backgroundColor: colors.surface, borderWidth: 1, borderColor: colors.line, borderRadius: 8, padding: 12, fontSize: 14 },
  error: { color: colors.loss },
  primaryBtn: { backgroundColor: colors.hot, padding: 14, borderRadius: 8, alignItems: "center", marginTop: 8 },
  primaryBtnText: { color: colors.hotInk, fontWeight: "600" },
})
