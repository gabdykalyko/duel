import { useState } from "react"
import { Pressable, ScrollView, StyleSheet, Text, View } from "react-native"
import { router, Stack } from "expo-router"
import { useTranslation } from "react-i18next"
import { skipOnboarding, submitSelfAssessment, unwrapError, type SelfAssessment } from "../lib/api"
import { useAuth } from "../lib/auth"

// Mirrors SelfAssessment on the API, which owns the mapping to a starting band.
const QUESTIONS = [
  { key: "versus_club_player", options: [ "usually_win", "even", "usually_lose" ] },
  { key: "tournaments", options: [ "regularly", "tried", "never" ] },
  { key: "serve", options: [ "reliable", "half", "not_yet" ] },
] as const

export default function OnboardingScreen() {
  const { t } = useTranslation()
  const { refresh } = useAuth()
  const [step, setStep] = useState(0)
  const [answers, setAnswers] = useState<Partial<SelfAssessment>>({})
  const [done, setDone] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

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
  option: { borderWidth: 1, borderColor: "#e4e4e7", borderRadius: 10, paddingVertical: 14, paddingHorizontal: 16 },
  optionText: { fontSize: 15 },
  error: { color: "#dc2626", marginTop: 12 },
  footer: { marginTop: 28, flexDirection: "row", justifyContent: "space-between", alignItems: "center" },
  link: { fontSize: 13, color: "#71717a" },
  primaryBtn: { backgroundColor: "#7c3aed", paddingVertical: 14, borderRadius: 10, alignItems: "center", marginTop: 12 },
  primaryBtnText: { color: "#fff", fontWeight: "700", fontSize: 15 },
})
