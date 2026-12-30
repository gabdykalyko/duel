import { useState } from "react"
import { Modal, View } from "react-native"
import { Pressable } from "./Pressable"
import { Text } from "./Text"
import { router, useSegments, type Href } from "expo-router"
import { useTranslation } from "react-i18next"
import { acceptTerms, getLegal, unwrapError } from "../lib/api"
import { useAuth } from "../lib/auth"
import { usePalette } from "../lib/theme"

// When the terms changed since this player accepted them, nothing else until
// they accept the new version (the API records which).
export default function TermsGate() {
  const colors = usePalette()
  const { t } = useTranslation()
  const { user, refresh } = useAuth()
  const segments = useSegments()
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  // The documents themselves stay readable.
  const visible = !!user && !user.terms_current && segments[0] !== "legal"

  const accept = async () => {
    setBusy(true)
    setError(null)
    try {
      const doc = await getLegal("terms")
      await acceptTerms(doc.version)
      await refresh()
    } catch (e) {
      setError(unwrapError(e).message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <Modal visible={visible} transparent animationType="fade">
      <View style={{ flex: 1, backgroundColor: "rgba(0,0,0,0.5)", justifyContent: "center", padding: 20 }}>
        <View style={{ backgroundColor: colors.surface, borderRadius: 12, padding: 18 }}>
          <Text style={{ fontSize: 18, fontWeight: "700" }}>{t("legal.updated_title")}</Text>
          <Text style={{ marginTop: 8, lineHeight: 20 }}>{t("legal.updated_body")}</Text>
          <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 16, marginTop: 12 }}>
            <Pressable onPress={() => router.push("/legal/terms" as Href)}><Text style={{ color: colors.hotText, fontWeight: "600" }}>{t("legal.terms")}</Text></Pressable>
            <Pressable onPress={() => router.push("/legal/privacy" as Href)}><Text style={{ color: colors.hotText, fontWeight: "600" }}>{t("legal.privacy")}</Text></Pressable>
          </View>
          {error && <Text style={{ color: colors.loss, marginTop: 8 }}>{error}</Text>}
          <Pressable
            style={{ backgroundColor: colors.hot, padding: 12, borderRadius: 8, alignItems: "center", marginTop: 16, opacity: busy ? 0.6 : 1 }}
            disabled={busy}
            onPress={accept}
          >
            <Text style={{ color: colors.hotInk, fontWeight: "600" }}>{t("legal.accept")}</Text>
          </Pressable>
        </View>
      </View>
    </Modal>
  )
}
