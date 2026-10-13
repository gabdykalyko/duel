import { useCallback, useState } from "react"
import { ScrollView, StyleSheet, Text, View } from "react-native"
import { Stack, useFocusEffect } from "expo-router"
import { useTranslation } from "react-i18next"
import { getChangelog, type ChangelogEntry } from "../lib/api"
import { markChangelogSeen } from "../lib/changelog"

export default function WhatsNew() {
  const { t, i18n } = useTranslation()
  const [entries, setEntries] = useState<ChangelogEntry[] | null>(null)

  useFocusEffect(useCallback(() => {
    getChangelog(i18n.resolvedLanguage)
      .then((list) => {
        setEntries(list)
        if (list[0]) markChangelogSeen(list[0].id)
      })
      .catch(() => setEntries([]))
  }, [i18n.resolvedLanguage]))

  return (
    <ScrollView style={{ flex: 1, backgroundColor: "#fafafa" }} contentContainerStyle={{ padding: 12, gap: 10 }}>
      <Stack.Screen options={{ title: t("whats_new.title") }} />
      <Text style={styles.lead}>{t("whats_new.lead")}</Text>
      {entries === null ? (
        <Text style={styles.muted}>{t("common.loading")}</Text>
      ) : (
        entries.map((e) => (
          <View key={e.id} style={styles.card}>
            <Text style={styles.date}>
              {new Date(e.date).toLocaleDateString(i18n.resolvedLanguage || "ru", { day: "numeric", month: "long", year: "numeric" })}
            </Text>
            <Text style={styles.title}>{e.title}</Text>
            <Text style={styles.body}>{e.body}</Text>
          </View>
        ))
      )}
    </ScrollView>
  )
}

const styles = StyleSheet.create({
  lead: { fontSize: 13, color: "#52525b", lineHeight: 19 },
  muted: { color: "#71717a" },
  card: { backgroundColor: "#fff", borderRadius: 10, padding: 14, borderWidth: 1, borderColor: "#e5e5e5" },
  date: { fontSize: 11, color: "#a1a1aa" },
  title: { fontSize: 15, fontWeight: "700", marginTop: 2 },
  body: { fontSize: 13, color: "#52525b", marginTop: 4, lineHeight: 19 },
})
