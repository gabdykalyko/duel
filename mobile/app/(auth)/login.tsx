import { useState } from "react"
import { KeyboardAvoidingView, Platform, Pressable, StyleSheet, Text, TextInput, View } from "react-native"
import { Link } from "expo-router"
import { useTranslation } from "react-i18next"
import { useAuth } from "../../lib/auth"
import { unwrapError } from "../../lib/api"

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
  brand: { fontSize: 32, fontWeight: "700", color: "#7c3aed", textAlign: "center", marginBottom: 4 },
  title: { fontSize: 22, fontWeight: "600", marginBottom: 8, textAlign: "center" },
  input: { backgroundColor: "#fff", borderWidth: 1, borderColor: "#e5e5e5", borderRadius: 8, padding: 12, fontSize: 16 },
  button: { backgroundColor: "#7c3aed", padding: 14, borderRadius: 8, alignItems: "center", marginTop: 4 },
  buttonDisabled: { opacity: 0.5 },
  buttonText: { color: "white", fontSize: 16, fontWeight: "600" },
  error: { color: "#dc2626", fontSize: 14 },
  link: { color: "#7c3aed", textAlign: "center", marginTop: 12 },
})
