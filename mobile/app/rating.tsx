import { ScrollView, StyleSheet, Text, View } from "react-native"
import { Stack } from "expo-router"
import { useTranslation } from "react-i18next"

interface Section {
  title: string
  body: string
}

export default function RatingScreen() {
  const { t } = useTranslation()
  const sections = t("rating.sections", { returnObjects: true }) as Section[]

  return (
    <ScrollView style={{ backgroundColor: "#fafafa" }} contentContainerStyle={{ padding: 16, gap: 12 }}>
      <Stack.Screen options={{ headerShown: true, title: t("rating.title") }} />
      <Text style={styles.intro}>{t("rating.intro")}</Text>
      {Array.isArray(sections) &&
        sections.map((section) => (
          <View key={section.title} style={styles.card}>
            <Text style={styles.title}>{section.title}</Text>
            <Text style={styles.body}>{section.body}</Text>
          </View>
        ))}
    </ScrollView>
  )
}

const styles = StyleSheet.create({
  intro: { fontSize: 15, color: "#3f3f46", lineHeight: 22 },
  card: { backgroundColor: "#fff", borderRadius: 12, padding: 16 },
  title: { fontSize: 15, fontWeight: "700" },
  body: { fontSize: 14, color: "#52525b", marginTop: 6, lineHeight: 20 },
})
