import { useEffect, useState } from "react"
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, StyleSheet, Text, TextInput, View } from "react-native"
import { useTranslation } from "react-i18next"
import { router, type Href } from "expo-router"
import { listOtpChannels, unwrapError, type OtpChannel } from "../../lib/api"
import { useAuth } from "../../lib/auth"
import { fmtRating } from "../../lib/ntrp"

// Invented players. A preview built out of famous names would imply they are
// members, which is neither true nor ours to imply.
const PREVIEW = [
  { rank: 1, name: "Данияр К.", score: 4.54 as number | null },
  { rank: 2, name: "Айгуль С.", score: 4.3 as number | null },
  { rank: null as number | null, name: "Аружан Б.", score: null as number | null },
]

// One screen for signing in and signing up: the number is the account.
export default function Login() {
  const { t } = useTranslation()
  const { requestCode, verifyCode } = useAuth()
  const [step, setStep] = useState<"phone" | "code">("phone")
  const [consent, setConsent] = useState(false)
  const [phone, setPhone] = useState("+7 ")
  const [channel, setChannel] = useState<OtpChannel | null>(null)
  const [channels, setChannels] = useState<OtpChannel[]>([])
  const [code, setCode] = useState("")
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  // Offering a channel this deployment cannot send over is a promise it cannot keep.
  useEffect(() => {
    listOtpChannels()
      .then((cs) => {
        setChannels(cs)
        setChannel((c) => c ?? cs[0] ?? null)
      })
      .catch(() => setChannels([]))
  }, [])

  const send = async () => {
    setError(null)
    if (!consent) return setError(t("legal.consent_needed"))
    setBusy(true)
    try {
      await requestCode(phone, channel ?? undefined)
      setStep("code")
    } catch (err) {
      setError(unwrapError(err).message)
    } finally { setBusy(false) }
  }

  const check = async () => {
    setError(null); setBusy(true)
    try {
      // The root layout routes a new account into onboarding on its own.
      await verifyCode(phone, code)
    } catch (err) {
      setError(unwrapError(err).message)
      setBusy(false)
    }
  }

  return (
    <KeyboardAvoidingView behavior={Platform.OS === "ios" ? "padding" : undefined} style={styles.container}>
      <ScrollView contentContainerStyle={styles.form} keyboardShouldPersistTaps="handled">
        <Text style={styles.brand}>{t("app_name")}</Text>

        {step === "phone" ? (
          <>
            <Text style={styles.pitch}>{t("welcome.headline", { defaultValue: "" })}</Text>
            <Text style={styles.pitchSub}>{t("welcome.sub", { defaultValue: "" })}</Text>

            <View style={styles.preview}>
              <Text style={styles.previewLabel}>{t("welcome.preview_label", { defaultValue: "" })}</Text>
              {PREVIEW.map((row) => (
                <View key={row.name} style={styles.previewRow}>
                  <Text style={styles.previewRank}>{row.rank ?? "—"}</Text>
                  <Text style={styles.previewName}>{row.name}</Text>
                  <Text style={styles.previewScore}>{row.score != null ? fmtRating(row.score) : t("rating.calibrating", { defaultValue: "Calibrating" })}</Text>
                </View>
              ))}
            </View>

            <Text style={styles.title}>{t("auth.phone_title", { defaultValue: "Enter your number" })}</Text>
            <Text style={styles.hint}>{t("auth.phone_hint", { defaultValue: "" })}</Text>
            <TextInput
              style={styles.input}
              placeholder="+7 777 123 45 67"
              keyboardType="phone-pad"
              autoComplete="tel"
              value={phone}
              onChangeText={setPhone}
            />

            {channels.length > 1 && (
              <>
            <Text style={styles.label}>{t("auth.channel", { defaultValue: "Send it via" })}</Text>
            <View style={{ flexDirection: "row", gap: 8 }}>
              {channels.map((c) => (
                <Pressable key={c} onPress={() => setChannel(c)} style={[ styles.chip, channel === c && styles.chipActive ]}>
                  <Text style={[ styles.chipText, channel === c && styles.chipTextActive ]}>
                    {t(`auth.channel_${c}`, { defaultValue: c })}
                  </Text>
                </Pressable>
              ))}
            </View>
              </>
            )}

            <Pressable
              style={{ flexDirection: "row", gap: 10, alignItems: "flex-start", marginTop: 4 }}
              onPress={() => setConsent(!consent)}
              accessibilityRole="checkbox"
              accessibilityState={{ checked: consent }}
            >
              <Text style={{ fontSize: 18, lineHeight: 20 }}>{consent ? "☑" : "☐"}</Text>
              <Text style={{ flex: 1, fontSize: 13, lineHeight: 19, color: "#3f3f46" }}>{t("legal.consent")}</Text>
            </Pressable>
            <View style={{ flexDirection: "row", flexWrap: "wrap", columnGap: 16, rowGap: 6, marginLeft: 28 }}>
              <Pressable hitSlop={8} onPress={() => router.push("/legal/terms" as Href)}><Text style={{ color: "#a54a28", fontSize: 13 }}>{t("legal.terms")}</Text></Pressable>
              <Pressable hitSlop={8} onPress={() => router.push("/legal/privacy" as Href)}><Text style={{ color: "#a54a28", fontSize: 13 }}>{t("legal.privacy")}</Text></Pressable>
            </View>

            {error && <Text style={styles.error}>{error}</Text>}
            <Pressable style={[ styles.button, busy && styles.buttonDisabled ]} onPress={send} disabled={busy}>
              <Text style={styles.buttonText}>{busy ? "…" : t("auth.phone_cta", { defaultValue: "Send the code" })}</Text>
            </Pressable>
          </>
        ) : (
          <>
            <Text style={styles.title}>{t("auth.code_title", { defaultValue: "Enter the code" })}</Text>
            <Text style={styles.hint}>{t("auth.code_sent", { phone, defaultValue: "" })}</Text>
            <TextInput
              style={[ styles.input, { letterSpacing: 8, fontSize: 22, textAlign: "center" } ]}
              keyboardType="number-pad"
              autoComplete="one-time-code"
              maxLength={6}
              value={code}
              onChangeText={(v) => setCode(v.replace(/\D/g, ""))}
            />
            {error && <Text style={styles.error}>{error}</Text>}
            <Pressable
              style={[ styles.button, (busy || code.length < 6) && styles.buttonDisabled ]}
              onPress={check}
              disabled={busy || code.length < 6}
            >
              <Text style={styles.buttonText}>{busy ? "…" : t("auth.code_cta", { defaultValue: "Continue" })}</Text>
            </Pressable>
            <Pressable onPress={() => { setStep("phone"); setCode(""); setError(null) }}>
              <Text style={styles.link}>{t("auth.change_phone", { defaultValue: "Use a different number" })}</Text>
            </Pressable>
          </>
        )}
      </ScrollView>
    </KeyboardAvoidingView>
  )
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: "#fff" },
  form: { padding: 24, gap: 10, justifyContent: "center", flexGrow: 1 },
  brand: { fontSize: 28, fontWeight: "800", textAlign: "center", color: "#a54a28" },
  pitch: { fontSize: 20, fontWeight: "700", textAlign: "center", marginTop: 4 },
  pitchSub: { fontSize: 13, color: "#71717a", textAlign: "center" },
  preview: { backgroundColor: "#fafafa", borderRadius: 12, padding: 12, marginVertical: 8 },
  previewLabel: { fontSize: 10, textTransform: "uppercase", color: "#71717a", marginBottom: 6 },
  previewRow: { flexDirection: "row", alignItems: "center", paddingVertical: 5 },
  previewRank: { width: 20, color: "#71717a", fontSize: 12 },
  previewName: { flex: 1, fontSize: 13, fontWeight: "600" },
  previewScore: { fontSize: 13, fontWeight: "700", color: "#3f3f46" },
  title: { fontSize: 20, fontWeight: "700", marginTop: 8 },
  hint: { fontSize: 13, color: "#71717a" },
  label: { fontSize: 13, fontWeight: "600", marginTop: 4 },
  input: { borderWidth: 1, borderColor: "#e4e4e7", borderRadius: 10, padding: 14, fontSize: 16 },
  chip: { paddingHorizontal: 14, paddingVertical: 9, borderRadius: 999, borderWidth: 1, borderColor: "#e4e4e7" },
  chipActive: { backgroundColor: "#a54a28", borderColor: "#a54a28" },
  chipText: { fontSize: 13, color: "#3f3f46" },
  chipTextActive: { color: "#fff", fontWeight: "600" },
  button: { backgroundColor: "#a54a28", padding: 15, borderRadius: 10, alignItems: "center", marginTop: 8 },
  buttonDisabled: { opacity: 0.5 },
  buttonText: { color: "#fff", fontWeight: "700", fontSize: 15 },
  link: { color: "#71717a", textAlign: "center", marginTop: 12, fontSize: 13 },
  error: { color: "#dc2626", fontSize: 13 },
})
