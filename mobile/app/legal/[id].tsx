import { useEffect, useState } from "react"
import { ScrollView } from "react-native"
import { Text } from "../../components/Text"
import { Stack, useLocalSearchParams } from "expo-router"
import { useTranslation } from "react-i18next"
import { getLegal, type LegalDocument, type LegalId, unwrapError } from "../../lib/api"
import { usePalette } from "../../lib/theme"

// The terms of use or the privacy policy — open before signing in, too.
export default function LegalScreen() {
  const colors = usePalette()
  const { id } = useLocalSearchParams<{ id: LegalId }>()
  const { t, i18n } = useTranslation()
  const [doc, setDoc] = useState<LegalDocument | null>(null)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    getLegal(id === "privacy" ? "privacy" : "terms", i18n.resolvedLanguage).then(setDoc).catch((e) => setError(unwrapError(e).message))
  }, [id, i18n.resolvedLanguage])

  const title = doc?.title ?? t(id === "privacy" ? "legal.privacy" : "legal.terms")
  return (
    <ScrollView contentInsetAdjustmentBehavior="automatic" style={{ flex: 1, backgroundColor: colors.bg }} contentContainerStyle={{ padding: 16, paddingBottom: 40 }}>
      <Stack.Screen options={{ title }} />
      {error && <Text style={{ color: colors.loss }}>{error}</Text>}
      {!doc ? (
        !error && <Text style={{ color: colors.muted }}>{t("common.loading")}</Text>
      ) : (
        <>
          <Text style={{ color: colors.muted, fontSize: 13 }}>
            {t("legal.version", { date: new Date(doc.version).toLocaleDateString(i18n.resolvedLanguage, { day: "numeric", month: "long", year: "numeric" }) })}
          </Text>
          {doc.sections.map((s) => (
            <Text key={s.heading} style={{ marginTop: 18 }}>
              <Text style={{ fontSize: 16, fontWeight: "700" }}>{s.heading}{"\n"}</Text>
              {s.paragraphs.map((p, i) => <Text key={i} style={{ fontSize: 14, lineHeight: 21 }}>{"\n"}{p}{"\n"}</Text>)}
            </Text>
          ))}
        </>
      )}
    </ScrollView>
  )
}
