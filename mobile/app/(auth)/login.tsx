import { useEffect, useState } from "react"
import { ActivityIndicator, ScrollView, StyleSheet, View } from "react-native"
import { Pressable } from "../../components/Pressable"
import { Text } from "../../components/Text"
import { useTranslation } from "react-i18next"
import { router, type Href } from "expo-router"
import { useSafeAreaInsets } from "react-native-safe-area-context"
import Glyph from "../../components/Glyph"
import { useAuth } from "../../lib/auth"
import { getTelegramLogin } from "../../lib/api"
import { fmtRating } from "../../lib/ntrp"
import { fonts, usePalette, useStyles, type Palette } from "../../lib/theme"

// Invented players. A preview built out of famous names would imply they are
// members, which is neither true nor ours to imply.
const PREVIEW = [
  { rank: 1, name: "Данияр К.", score: 4.54 as number | null },
  { rank: 2, name: "Айгуль С.", score: 4.3 as number | null },
  { rank: null as number | null, name: "Аружан Б.", score: null as number | null },
]

// One screen for signing in and signing up: the Telegram bot confirms who you
// are, and a Telegram nobody has used yet becomes a new account — the same way
// in as on the site and in the owner's other projects.
export default function Login() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const insets = useSafeAreaInsets()
  const { t } = useTranslation()
  const { signInWithTelegram, cancelTelegram, signInCode, reopenTelegram } = useAuth()
  const [consent, setConsent] = useState(false)
  const [waiting, setWaiting] = useState(false)
  const [error, setError] = useState<string | null>(null)

  // Leaving the screen stops the waiting.
  useEffect(() => cancelTelegram, [cancelTelegram])

  // No bot configured on this server: say so instead of a button that fails.
  const [available, setAvailable] = useState(true)
  useEffect(() => {
    getTelegramLogin().then((r) => setAvailable(r.enabled)).catch(() => {})
  }, [])

  const start = async () => {
    setError(null)
    if (!consent) return setError(t("legal.consent_needed"))
    setWaiting(true)
    const { outcome, error: reason } = await signInWithTelegram()
    setWaiting(false)
    // Signed in: the root layout moves on, to onboarding for a new account.
    if (outcome === "signedIn" || outcome === "cancelled") return
    setError(
      outcome === "rejected" ? t("auth.telegram_rejected")
      : outcome === "expired" ? t("auth.telegram_expired")
      : outcome === "lost" ? t("auth.telegram_lost")
      : outcome === "offline" ? t("auth.telegram_offline")
      : reason || t("auth.telegram_failed"),
    )
  }

  return (
    <ScrollView style={styles.container} contentContainerStyle={[styles.form, { paddingTop: insets.top + 24, paddingBottom: insets.bottom + 24 }]}>
      <Text style={styles.brand}>{t("app_name")}</Text>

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

      <Text style={styles.title}>{t("auth.telegram_title")}</Text>
      <Text style={styles.hint}>{t("auth.telegram_hint")}</Text>

      {waiting ? (
        <View style={styles.waiting} accessibilityLiveRegion="polite">
          <View style={{ flexDirection: "row", alignItems: "center", gap: 8 }}>
            <ActivityIndicator color={colors.hotText} />
            <Text style={styles.waitingTitle}>{t("auth.telegram_waiting")}</Text>
          </View>
          {signInCode ? (
            <>
              <View style={styles.codeBox} accessible accessibilityLabel={`${t("auth.telegram_code_label")}: ${signInCode.split("").join(" ")}`}>
                <Text style={styles.hint}>{t("auth.telegram_code_label")}</Text>
                <Text style={styles.code}>{signInCode}</Text>
              </View>
              <Pressable style={styles.button} onPress={reopenTelegram} accessibilityRole="button" testID="login-open-telegram">
                <Glyph name="paper-plane" size={18} color={colors.hotInk} />
                <Text style={styles.buttonText}>{t("auth.telegram_open")}</Text>
              </Pressable>
              <Text style={styles.hint}>{t("auth.telegram_code_hint")}</Text>
            </>
          ) : (
            <Text style={styles.hint}>{t("auth.telegram_waiting_hint")}</Text>
          )}
          <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 20 }}>
            {!signInCode && (
              <Pressable onPress={reopenTelegram} accessibilityRole="button" hitSlop={8}>
                <Text style={styles.link}>{t("auth.telegram_open_again")}</Text>
              </Pressable>
            )}
            <Pressable onPress={cancelTelegram} accessibilityRole="button" hitSlop={8}>
              <Text style={styles.link}>{t("common.cancel")}</Text>
            </Pressable>
          </View>
        </View>
      ) : (
        <>
          <Pressable
            style={{ flexDirection: "row", gap: 10, alignItems: "flex-start", marginTop: 4 }}
            onPress={() => {
              setConsent(!consent)
              // "Tick the box" has been answered.
              setError(null)
            }}
            accessibilityRole="checkbox"
            accessibilityState={{ checked: consent }}
          >
            <Glyph name={consent ? "checkbox" : "square-outline"} size={20} color={consent ? colors.hotText : colors.muted} />
            <Text style={{ flex: 1, fontSize: 13, lineHeight: 19, color: colors.text }}>{t("legal.consent")}</Text>
          </Pressable>
          <View style={{ flexDirection: "row", flexWrap: "wrap", columnGap: 16, rowGap: 6, marginLeft: 30 }}>
            <Pressable hitSlop={8} onPress={() => router.push("/legal/terms" as Href)}><Text style={{ color: colors.hotText, fontSize: 13 }}>{t("legal.terms")}</Text></Pressable>
            <Pressable hitSlop={8} onPress={() => router.push("/legal/privacy" as Href)}><Text style={{ color: colors.hotText, fontSize: 13 }}>{t("legal.privacy")}</Text></Pressable>
          </View>

          {error && <Text style={styles.error} accessibilityRole="alert">{error}</Text>}
          {!available && <Text style={styles.error} accessibilityRole="alert">{t("auth.telegram_unavailable")}</Text>}
          <Pressable
            style={[styles.button, !available && { opacity: 0.5 }]}
            onPress={start}
            disabled={!available}
            accessibilityRole="button"
            accessibilityState={{ disabled: !available }}
            testID="login-telegram"
          >
            <Glyph name="paper-plane" size={18} color={colors.hotInk} />
            <Text style={styles.buttonText}>{t("auth.telegram_cta")}</Text>
          </Pressable>
          <Text style={styles.footnote}>{t("auth.telegram_footnote")}</Text>
        </>
      )}
    </ScrollView>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.bg },
  form: { padding: 24, gap: 10, justifyContent: "center", flexGrow: 1 },
  brand: { fontSize: 28, fontWeight: "800", textAlign: "center", color: colors.hotText },
  pitch: { fontSize: 20, fontWeight: "700", textAlign: "center", marginTop: 4 },
  pitchSub: { fontSize: 13, color: colors.muted, textAlign: "center" },
  preview: { backgroundColor: colors.bg, borderRadius: 12, padding: 12, marginVertical: 8 },
  previewLabel: { fontSize: 10, textTransform: "uppercase", color: colors.muted, marginBottom: 6 },
  previewRow: { flexDirection: "row", alignItems: "center", paddingVertical: 5 },
  previewRank: { width: 20, color: colors.muted, fontSize: 12 },
  previewName: { flex: 1, fontSize: 13, fontWeight: "600" },
  previewScore: { fontSize: 13, fontWeight: "700", color: colors.text },
  title: { fontSize: 20, fontWeight: "700", marginTop: 8 },
  hint: { fontSize: 13, color: colors.muted },
  waiting: { borderWidth: 1, borderColor: colors.line, borderRadius: 12, padding: 16, gap: 10, marginTop: 8 },
  waitingTitle: { fontSize: 15, fontWeight: "700", color: colors.text },
  codeBox: { alignItems: "center", gap: 4 },
  code: { fontSize: 48, fontFamily: fonts.displayHeavy, letterSpacing: 4, color: colors.text },
  button: { backgroundColor: colors.hot, padding: 15, borderRadius: 10, alignItems: "center", justifyContent: "center", flexDirection: "row", gap: 8, marginTop: 8 },
  footnote: { fontSize: 12, color: colors.muted, textAlign: "center" },
  buttonText: { color: colors.hotInk, fontWeight: "700", fontSize: 15 },
  link: { color: colors.muted, textAlign: "center", marginTop: 12, fontSize: 13 },
  error: { color: colors.loss, fontSize: 13 },
})
