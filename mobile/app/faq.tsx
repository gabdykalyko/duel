import { useCallback, useState } from "react"
import { ScrollView, StyleSheet, View } from "react-native"
import { Pressable } from "../components/Pressable"
import { Text } from "../components/Text"
import { router, Stack, useFocusEffect, type Href } from "expo-router"
import { useTranslation } from "react-i18next"
import { getFaq, openSupportConversation, type FaqItem } from "../lib/api"
import { notify } from "../lib/confirm"
import { usePalette, useStyles, type Palette } from "../lib/theme"

export default function Faq() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t, i18n } = useTranslation()
  const [items, setItems] = useState<FaqItem[] | null>(null)
  const [open, setOpen] = useState<string | null>(null)

  useFocusEffect(useCallback(() => {
    getFaq(i18n.resolvedLanguage).then(setItems).catch(() => setItems([]))
  }, [i18n.resolvedLanguage]))

  return (
    <ScrollView contentInsetAdjustmentBehavior="automatic" style={{ flex: 1, backgroundColor: colors.bg }} contentContainerStyle={{ padding: 12, gap: 10 }}>
      <Stack.Screen options={{ title: t("faq.title") }} />
      <Text style={styles.lead}>{t("faq.lead")}</Text>
      {items === null ? (
        <Text style={styles.muted}>{t("common.loading")}</Text>
      ) : (
        <View style={styles.card}>
          {items.map((q, i) => (
            <Pressable key={q.id} onPress={() => setOpen(open === q.id ? null : q.id)} style={[styles.item, i > 0 && styles.divider]}>
              <View style={{ flexDirection: "row", gap: 8 }}>
                <Text style={styles.q}>{q.question}</Text>
                <Text style={styles.chevron}>{open === q.id ? "⌄" : "›"}</Text>
              </View>
              {open === q.id && <Text style={styles.a}>{q.answer}</Text>}
            </Pressable>
          ))}
        </View>
      )}
      <Pressable
        onPress={async () => {
          try {
            router.push(`/chat/${await openSupportConversation()}` as Href)
          } catch (err) {
            notify(err instanceof Error ? err.message : String(err))
          }
        }}
      >
        <Text style={styles.muted}>
          {t("faq.not_found")} <Text style={{ color: colors.hotText, fontWeight: "600" }}>{t("support.title")}</Text>
        </Text>
      </Pressable>
    </ScrollView>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  lead: { fontSize: 13, color: colors.muted, lineHeight: 19 },
  muted: { color: colors.muted, fontSize: 13 },
  card: { backgroundColor: colors.surface, borderRadius: 10, borderWidth: 1, borderColor: colors.line },
  item: { padding: 14 },
  divider: { borderTopWidth: 1, borderTopColor: colors.line },
  q: { flex: 1, fontSize: 14, fontWeight: "600" },
  chevron: { color: colors.muted, fontSize: 16 },
  a: { fontSize: 13, color: colors.muted, lineHeight: 19, marginTop: 8 },
})
