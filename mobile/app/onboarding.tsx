import { useEffect, useState } from "react"
import { Pressable, ScrollView, StyleSheet, Text, TextInput, View } from "react-native"
import { router, Stack } from "expo-router"
import { useTranslation } from "react-i18next"
import { listCities, skipOnboarding, submitSelfAssessment, unwrapError, updateMe, type CityOption, type SelfAssessment } from "../lib/api"
import { useAuth } from "../lib/auth"

// Mirrors SelfAssessment on the API, which owns the mapping to a starting band.
const QUESTIONS = [
  { key: "versus_club_player", options: [ "usually_win", "even", "usually_lose" ] },
  { key: "tournaments", options: [ "regularly", "tried", "never" ] },
  { key: "serve", options: [ "reliable", "half", "not_yet" ] },
] as const

export default function OnboardingScreen() {
  const { t } = useTranslation()
  const { user, refresh } = useAuth()
  const [step, setStep] = useState(0)
  const [answers, setAnswers] = useState<Partial<SelfAssessment>>({})
  const [done, setDone] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  // A phone-only signup collects no name, so the wizard asks for it first.
  const [profile, setProfile] = useState({ first_name: "", last_name: "", city: "" })
  const [cities, setCities] = useState<CityOption[]>([])
  const [named, setNamed] = useState(false)

  const finish = async (complete: SelfAssessment) => {
    setBusy(true)
    setError(null)
    try {
      await submitSelfAssessment(complete)
      await refresh()
      setDone(true)
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setBusy(false)
    }
  }

  const choose = (value: string) => {
    const next = { ...answers, [QUESTIONS[step].key]: value }
    setAnswers(next)
    if (step < QUESTIONS.length - 1) setStep(step + 1)
    else finish(next as SelfAssessment)
  }

  const skip = async () => {
    setBusy(true)
    try {
      await skipOnboarding()
      await refresh()
      setDone(true)
    } catch (err) {
      setError(unwrapError(err).message)
      setBusy(false)
    }
  }

  // One list, from the API, so a typed "алматы" can never miss the filter.
  useEffect(() => {
    listCities()
      .then((res) => {
        setCities(res.cities)
        setProfile((p) => ({ ...p, city: p.city || res.default }))
      })
      .catch(() => setCities([]))
  }, [])

  const saveName = async () => {
    setError(null); setBusy(true)
    try {
      await updateMe(profile)
      await refresh()
      setNamed(true)
    } catch (err) {
      setError(unwrapError(err).message)
    } finally { setBusy(false) }
  }

  if (!named && !user?.first_name) {
    return (
      <ScrollView style={{ backgroundColor: "#fff" }} contentContainerStyle={{ padding: 24, gap: 10 }}>
        <Stack.Screen options={{ headerShown: false }} />
        <Text style={styles.heading}>{t("onboarding.name_title", { defaultValue: "What should we call you?" })}</Text>
        <Text style={styles.sub}>{t("onboarding.name_hint", { defaultValue: "" })}</Text>
        <TextInput
          style={styles.field}
          placeholder={t("auth.first_name", { defaultValue: "First name" })}
          value={profile.first_name}
          onChangeText={(v) => setProfile({ ...profile, first_name: v })}
        />
        <TextInput
          style={styles.field}
          placeholder={t("auth.last_name", { defaultValue: "Last name" })}
          value={profile.last_name}
          onChangeText={(v) => setProfile({ ...profile, last_name: v })}
        />
        <Text style={styles.fieldLabel}>{t("auth.city", { defaultValue: "City" })}</Text>
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.chipRow}>
          {cities.map((c) => (
            <Pressable
              key={c.value}
              onPress={() => setProfile({ ...profile, city: c.value })}
              style={[styles.chip, profile.city === c.value && styles.chipActive]}
            >
              <Text style={[styles.chipText, profile.city === c.value && styles.chipTextActive]}>{c.label}</Text>
            </Pressable>
          ))}
        </ScrollView>
        {error && <Text style={styles.error}>{error}</Text>}
        <Pressable
          style={[ styles.primaryBtn, (busy || !profile.first_name.trim()) && { opacity: 0.5 } ]}
          onPress={saveName}
          disabled={busy || !profile.first_name.trim()}
        >
          <Text style={styles.primaryBtnText}>{busy ? "…" : t("onboarding.name_cta", { defaultValue: "Continue" })}</Text>
        </Pressable>
      </ScrollView>
    )
  }

  if (done) {
    return (
      <View style={styles.screen}>
        <Stack.Screen options={{ headerShown: false }} />
        <Text style={styles.heading}>{t("onboarding.done_title")}</Text>
        <Text style={styles.sub}>{t("onboarding.done_body")}</Text>
        <Pressable style={styles.primaryBtn} onPress={() => router.replace("/(tabs)")}>
          <Text style={styles.primaryBtnText}>{t("onboarding.done_cta")}</Text>
        </Pressable>
      </View>
    )
  }

  const question = QUESTIONS[step]

  return (
    <ScrollView style={{ backgroundColor: "#fff" }} contentContainerStyle={{ padding: 24, gap: 8 }}>
      <Stack.Screen options={{ headerShown: false }} />
      <Text style={styles.step}>{t("onboarding.step", { current: step + 1, total: QUESTIONS.length })}</Text>
      <Text style={styles.heading}>{t("onboarding.title")}</Text>
      <Text style={styles.sub}>{t("onboarding.subtitle")}</Text>

      <Text style={styles.question}>{t(`onboarding.q.${question.key}`)}</Text>
      <View style={{ gap: 10, marginTop: 8 }}>
        {question.options.map((option) => (
          <Pressable key={option} style={styles.option} onPress={() => choose(option)} disabled={busy}>
            <Text style={styles.optionText}>{t(`onboarding.a.${option}`)}</Text>
          </Pressable>
        ))}
      </View>

      {error && <Text style={styles.error}>{error}</Text>}

      <View style={styles.footer}>
        <View style={{ flexDirection: "row", gap: 16 }}>
          {step > 0 && (
            <Pressable onPress={() => setStep(step - 1)}>
              <Text style={styles.link}>{t("onboarding.back")}</Text>
            </Pressable>
          )}
          <Pressable onPress={skip} disabled={busy}>
            <Text style={styles.link}>{t("onboarding.skip")}</Text>
          </Pressable>
        </View>
        <Pressable onPress={() => router.push("/rating")}>
          <Text style={[ styles.link, { color: "#7c3aed" } ]}>{t("onboarding.why_link")}</Text>
        </Pressable>
      </View>
    </ScrollView>
  )
}

const styles = StyleSheet.create({
  screen: { flex: 1, backgroundColor: "#fff", justifyContent: "center", padding: 24, gap: 12 },
  step: { fontSize: 12, color: "#a1a1aa" },
  heading: { fontSize: 24, fontWeight: "700" },
  sub: { fontSize: 14, color: "#71717a", lineHeight: 20 },
  question: { fontSize: 16, fontWeight: "600", marginTop: 20 },
  fieldLabel: { fontSize: 13, fontWeight: "600", marginTop: 4 },
  chipRow: { gap: 8, paddingVertical: 2 },
  chip: {
    paddingHorizontal: 12, paddingVertical: 8, borderRadius: 999,
    borderWidth: 1, borderColor: "#e4e4e7", backgroundColor: "#fff",
  },
  chipActive: { backgroundColor: "#7c3aed", borderColor: "#7c3aed" },
  chipText: { fontSize: 13, color: "#3f3f46" },
  chipTextActive: { color: "#fff", fontWeight: "600" },
  field: { borderWidth: 1, borderColor: "#e4e4e7", borderRadius: 10, padding: 14, fontSize: 15 },
  option: { borderWidth: 1, borderColor: "#e4e4e7", borderRadius: 10, paddingVertical: 14, paddingHorizontal: 16 },
  optionText: { fontSize: 15 },
  error: { color: "#dc2626", marginTop: 12 },
  footer: { marginTop: 28, flexDirection: "row", justifyContent: "space-between", alignItems: "center" },
  link: { fontSize: 13, color: "#71717a" },
  primaryBtn: { backgroundColor: "#7c3aed", paddingVertical: 14, borderRadius: 10, alignItems: "center", marginTop: 12 },
  primaryBtnText: { color: "#fff", fontWeight: "700", fontSize: 15 },
})
