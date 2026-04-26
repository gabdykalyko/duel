import { useState } from "react"
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, StyleSheet, Text, TextInput } from "react-native"
import { Link } from "expo-router"
import { useTranslation } from "react-i18next"
import { useAuth } from "../../lib/auth"
import { unwrapError } from "../../lib/api"

export default function Signup() {
  const { t, i18n } = useTranslation()
  const { signup } = useAuth()
  const [form, setForm] = useState({ email: "", password: "", first_name: "", last_name: "", city: "" })
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)

  const onSubmit = async () => {
    setError(null)
    setSubmitting(true)
    try {
      await signup({ ...form, locale: (i18n.language as "ru" | "kk" | "en") || "ru" })
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <KeyboardAvoidingView behavior={Platform.OS === "ios" ? "padding" : undefined} style={{ flex: 1, backgroundColor: "#fafafa" }}>
      <ScrollView contentContainerStyle={styles.container} keyboardShouldPersistTaps="handled">
        <Text style={styles.brand}>{t("app_name")}</Text>
        <Text style={styles.title}>{t("auth.signup_title")}</Text>
        <TextInput style={styles.input} placeholder={t("auth.email")} autoCapitalize="none" keyboardType="email-address" value={form.email} onChangeText={(v) => setForm({ ...form, email: v })} />
        <TextInput style={styles.input} placeholder={t("auth.password")} secureTextEntry value={form.password} onChangeText={(v) => setForm({ ...form, password: v })} />
        <TextInput style={styles.input} placeholder={t("auth.first_name")} value={form.first_name} onChangeText={(v) => setForm({ ...form, first_name: v })} />
        <TextInput style={styles.input} placeholder={t("auth.last_name")} value={form.last_name} onChangeText={(v) => setForm({ ...form, last_name: v })} />
        <TextInput style={styles.input} placeholder={t("auth.city") + " (Almaty)"} value={form.city} onChangeText={(v) => setForm({ ...form, city: v })} />
        {error && <Text style={styles.error}>{error}</Text>}
        <Pressable style={[styles.button, submitting && styles.buttonDisabled]} onPress={onSubmit} disabled={submitting}>
          <Text style={styles.buttonText}>{submitting ? "…" : t("auth.signup_cta")}</Text>
        </Pressable>
        <Link href="/(auth)/login" style={styles.link}>{t("auth.have_account")}</Link>
      </ScrollView>
    </KeyboardAvoidingView>
  )
}

const styles = StyleSheet.create({
  container: { padding: 24, gap: 12, paddingTop: 64 },
  brand: { fontSize: 32, fontWeight: "700", color: "#7c3aed", textAlign: "center" },
  title: { fontSize: 22, fontWeight: "600", marginBottom: 8, textAlign: "center" },
  input: { backgroundColor: "#fff", borderWidth: 1, borderColor: "#e5e5e5", borderRadius: 8, padding: 12, fontSize: 16 },
  button: { backgroundColor: "#7c3aed", padding: 14, borderRadius: 8, alignItems: "center", marginTop: 4 },
  buttonDisabled: { opacity: 0.5 },
  buttonText: { color: "white", fontSize: 16, fontWeight: "600" },
  error: { color: "#dc2626", fontSize: 14 },
  link: { color: "#7c3aed", textAlign: "center", marginTop: 12 },
})
