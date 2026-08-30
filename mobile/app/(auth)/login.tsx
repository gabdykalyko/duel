import { useState } from "react"
import { KeyboardAvoidingView, Platform, Pressable, StyleSheet, Text, TextInput, View } from "react-native"
import { Link } from "expo-router"
import { useTranslation } from "react-i18next"
import { useAuth } from "../../lib/auth"
import { unwrapError } from "../../lib/api"

// Invented players. A preview built out of famous names would imply they are
// members, which is neither true nor ours to imply.
const PREVIEW = [
  { rank: 1, name: "Данияр К.", score: 1812 },
  { rank: 2, name: "Айгуль С.", score: 1740 },
  { rank: null as number | null, name: "Аружан Б.", score: null as number | null },
]

export default function Login() {
  const { t } = useTranslation()
  const { login } = useAuth()
  const [email, setEmail] = useState("")
  const [password, setPassword] = useState("")
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)

  const onSubmit = async () => {
    setError(null)
    setSubmitting(true)
    try {
      await login(email.trim(), password)
    } catch (err) {
      const e = unwrapError(err)
      setError(e.status === 401 ? t("auth.wrong_credentials") : e.message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <KeyboardAvoidingView behavior={Platform.OS === "ios" ? "padding" : undefined} style={styles.container}>
      <View style={styles.form}>
        <Text style={styles.brand}>{t("app_name")}</Text>
        <Text style={styles.pitch}>{t("welcome.headline", { defaultValue: "Find someone worth playing" })}</Text>
        <Text style={styles.pitchSub}>{t("welcome.sub", { defaultValue: "" })}</Text>

        <View style={styles.preview}>
          <Text style={styles.previewLabel}>{t("welcome.preview_label", { defaultValue: "" })}</Text>
          {PREVIEW.map((row) => (
            <View key={row.name} style={styles.previewRow}>
              <Text style={styles.previewRank}>{row.rank ?? "—"}</Text>
              <Text style={styles.previewName}>{row.name}</Text>
              <Text style={styles.previewScore}>{row.score ?? t("rating.nr", { defaultValue: "NR" })}</Text>
            </View>
          ))}
          <Text style={styles.previewNote}>{t("welcome.why_account", { defaultValue: "" })}</Text>
        </View>

        <Text style={styles.title}>{t("auth.login_title")}</Text>
        <TextInput style={styles.input} placeholder={t("auth.email")} autoCapitalize="none" keyboardType="email-address" autoComplete="email" value={email} onChangeText={setEmail} />
        <TextInput style={styles.input} placeholder={t("auth.password")} secureTextEntry value={password} onChangeText={setPassword} />
        {error && <Text style={styles.error}>{error}</Text>}
        <Pressable style={[styles.button, submitting && styles.buttonDisabled]} onPress={onSubmit} disabled={submitting}>
          <Text style={styles.buttonText}>{submitting ? "…" : t("auth.login_cta")}</Text>
        </Pressable>
        <Link href="/(auth)/signup" style={styles.link}>
          {t("auth.no_account")}
        </Link>
      </View>
    </KeyboardAvoidingView>
  )
}

const styles = StyleSheet.create({
  container: { flex: 1, padding: 24, justifyContent: "center", backgroundColor: "#fafafa" },
  form: { gap: 12 },
  pitch: { fontSize: 20, fontWeight: "700", textAlign: "center", marginTop: 4 },
  pitchSub: { fontSize: 13, color: "#71717a", textAlign: "center", marginTop: 4, marginBottom: 12 },
  preview: { backgroundColor: "#fafafa", borderRadius: 12, padding: 12, marginBottom: 16 },
  previewLabel: { fontSize: 10, textTransform: "uppercase", color: "#a1a1aa", marginBottom: 6 },
  previewRow: { flexDirection: "row", alignItems: "center", paddingVertical: 5 },
  previewRank: { width: 20, color: "#a1a1aa", fontSize: 12 },
  previewName: { flex: 1, fontSize: 13, fontWeight: "600" },
  previewScore: { fontSize: 13, fontWeight: "700", color: "#3f3f46" },
  previewNote: { fontSize: 10, color: "#a1a1aa", marginTop: 8 },
  brand: { fontSize: 32, fontWeight: "700", color: "#7c3aed", textAlign: "center", marginBottom: 4 },
  title: { fontSize: 22, fontWeight: "600", marginBottom: 8, textAlign: "center" },
  input: { backgroundColor: "#fff", borderWidth: 1, borderColor: "#e5e5e5", borderRadius: 8, padding: 12, fontSize: 16 },
  button: { backgroundColor: "#7c3aed", padding: 14, borderRadius: 8, alignItems: "center", marginTop: 4 },
  buttonDisabled: { opacity: 0.5 },
  buttonText: { color: "white", fontSize: 16, fontWeight: "600" },
  error: { color: "#dc2626", fontSize: 14 },
  link: { color: "#7c3aed", textAlign: "center", marginTop: 12 },
})
