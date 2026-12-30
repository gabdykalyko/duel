import { ScrollView, StyleSheet, View } from "react-native"
import { Pressable } from "./Pressable"
import { router, type Href } from "expo-router"
import { useTranslation } from "react-i18next"
import Ionicons from "@expo/vector-icons/Ionicons"
import { Text } from "./Text"
import { type Palette, usePalette, useStyles } from "../lib/theme"

// The two ways into a game, on the «Вызов» tab: challenge somebody, or say you
// are free for anyone at your level to answer. The web's ChallengeSheet.
export default function ChallengeOptions() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const go = (to: Href) => router.push(to)

  return (
    <ScrollView style={{ backgroundColor: colors.bg, flex: 1 }} contentInsetAdjustmentBehavior="automatic" contentContainerStyle={{ padding: 16, gap: 12 }}>
      <Pressable style={styles.option} onPress={() => go("/(tabs)")}>
        <View style={[styles.icon, { backgroundColor: colors.hot }]}><Ionicons name="flash" size={20} color={colors.hotInk} accessible={false} /></View>
        <View style={{ flex: 1 }}>
          <Text style={styles.optTitle}>{t("challenge_sheet.player")}</Text>
          <Text style={styles.optHint}>{t("challenge_sheet.player_hint")}</Text>
        </View>
      </Pressable>
      <Pressable style={styles.option} onPress={() => go("/games/new")}>
        <View style={[styles.icon, { backgroundColor: colors.ball }]}><Ionicons name="hand-right" size={20} color={colors.ballInk} accessible={false} /></View>
        <View style={{ flex: 1 }}>
          <Text style={styles.optTitle}>{t("challenge_sheet.free")}</Text>
          <Text style={styles.optHint}>{t("challenge_sheet.free_hint")}</Text>
        </View>
      </Pressable>
    </ScrollView>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  option: { flexDirection: "row", gap: 12, alignItems: "flex-start", padding: 16, borderRadius: 18, borderWidth: 1, borderColor: colors.line, backgroundColor: colors.surface },
  icon: { width: 40, height: 40, borderRadius: 12, alignItems: "center", justifyContent: "center" },
  optTitle: { fontSize: 16, fontWeight: "600" },
  optHint: { fontSize: 13, color: colors.muted, marginTop: 2, lineHeight: 18 },
})
