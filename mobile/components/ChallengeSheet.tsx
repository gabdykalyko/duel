import { Modal, StyleSheet, View } from "react-native"
import { Pressable } from "./Pressable"
import { router } from "expo-router"
import { useTranslation } from "react-i18next"
import { useSafeAreaInsets } from "react-native-safe-area-context"
import Ionicons from "@expo/vector-icons/Ionicons"
import { Text } from "./Text"
import { type Palette, fonts, usePalette, useStyles } from "../lib/theme"

// The «+ Вызов» button in the tab bar. A challenge needs somebody to
// challenge, so it asks which way in: pick a player from the rating, or post
// «Я свободен» for anyone at your level to answer. The web's ChallengeSheet.
export default function ChallengeSheet({ visible, onClose }: { visible: boolean; onClose: () => void }) {
  const { t } = useTranslation()
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const insets = useSafeAreaInsets()

  const go = (to: "/(tabs)" | "/games/new") => {
    onClose()
    router.push(to)
  }

  return (
    <Modal visible={visible} transparent animationType="slide" onRequestClose={onClose}>
      <Pressable style={styles.backdrop} onPress={onClose} accessibilityLabel={t("challenge_sheet.close")} />
      <View style={[styles.sheet, { paddingBottom: 16 + insets.bottom }]}>
        <View style={styles.head}>
          <Text style={styles.title}>{t("challenge_sheet.title")}</Text>
          <Pressable onPress={onClose} hitSlop={10} accessibilityRole="button" accessibilityLabel={t("challenge_sheet.close")}>
            <Ionicons name="close" size={24} color={colors.muted} />
          </Pressable>
        </View>
        <Pressable style={styles.option} onPress={() => go("/(tabs)")} accessibilityRole="button">
          <View style={[styles.icon, { backgroundColor: colors.hot }]}><Ionicons name="flash" size={20} color={colors.hotInk} /></View>
          <View style={{ flex: 1 }}>
            <Text style={styles.optTitle}>{t("challenge_sheet.player")}</Text>
            <Text style={styles.optHint}>{t("challenge_sheet.player_hint")}</Text>
          </View>
        </Pressable>
        <Pressable style={styles.option} onPress={() => go("/games/new")} accessibilityRole="button">
          <View style={[styles.icon, { backgroundColor: colors.ball }]}><Ionicons name="hand-right" size={20} color={colors.ballInk} /></View>
          <View style={{ flex: 1 }}>
            <Text style={styles.optTitle}>{t("challenge_sheet.free")}</Text>
            <Text style={styles.optHint}>{t("challenge_sheet.free_hint")}</Text>
          </View>
        </Pressable>
      </View>
    </Modal>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  backdrop: { flex: 1, backgroundColor: "rgba(0,0,0,0.5)" },
  sheet: { backgroundColor: colors.bg, borderTopLeftRadius: 24, borderTopRightRadius: 24, padding: 16, gap: 12 },
  head: { flexDirection: "row", justifyContent: "space-between", alignItems: "center" },
  title: { fontFamily: fonts.displayHeavy, fontSize: 20 },
  option: { flexDirection: "row", gap: 12, alignItems: "flex-start", padding: 16, borderRadius: 18, borderWidth: 1, borderColor: colors.line, backgroundColor: colors.surface },
  icon: { width: 40, height: 40, borderRadius: 12, alignItems: "center", justifyContent: "center" },
  optTitle: { fontSize: 16, fontWeight: "600" },
  optHint: { fontSize: 13, color: colors.muted, marginTop: 2, lineHeight: 18 },
})
