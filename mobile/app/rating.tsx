import { ScrollView, StyleSheet, View } from "react-native"
import { Text } from "../components/Text"
import { Stack } from "expo-router"
import { useTranslation } from "react-i18next"
import { usePalette, useStyles, type Palette } from "../lib/theme"

interface Section {
  title: string
  body: string
}

export default function RatingScreen() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const sections = t("rating.sections", { returnObjects: true }) as Section[]

  return (
    <ScrollView contentInsetAdjustmentBehavior="automatic" style={{ backgroundColor: colors.bg }} contentContainerStyle={{ padding: 16, gap: 12 }}>
      <Stack.Screen options={{ title: t("rating.title") }} />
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

const makeStyles = (colors: Palette) => StyleSheet.create({
  intro: { fontSize: 15, color: colors.text, lineHeight: 22 },
  card: { backgroundColor: colors.surface, borderRadius: 12, padding: 16 },
  title: { fontSize: 15, fontWeight: "700" },
  body: { fontSize: 14, color: colors.muted, marginTop: 6, lineHeight: 20 },
})
