import { StyleSheet, View } from "react-native"
import { useTranslation } from "react-i18next"
import { Pressable } from "./Pressable"
import { Text } from "./Text"
import { useOnline } from "../lib/connection"
import { useStyles, type Palette } from "../lib/theme"

// Over data loaded earlier, so nobody takes it for the current state.
export default function OfflineBanner({ onRetry }: { onRetry: () => unknown }) {
  const { t } = useTranslation()
  const online = useOnline()
  const styles = useStyles(makeStyles)
  if (online) return null
  return (
    <View style={styles.banner} accessibilityLiveRegion="polite">
      <Text style={styles.text}>{t("common.offline")}</Text>
      <Pressable onPress={() => { onRetry() }} hitSlop={10}>
        <Text style={styles.retry}>{t("common.retry")}</Text>
      </Pressable>
    </View>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  banner: { flexDirection: "row", flexWrap: "wrap", alignItems: "center", gap: 12, paddingHorizontal: 16, paddingVertical: 10, backgroundColor: colors.surface2 },
  text: { flex: 1, minWidth: 180, fontSize: 13 },
  retry: { fontSize: 13, fontWeight: "700", color: colors.hotText },
})
