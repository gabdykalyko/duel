import { useCallback, useState } from "react"
import { StyleSheet, View } from "react-native"
import { Pressable } from "./Pressable"
import { Text } from "./Text"
import { router, useFocusEffect } from "expo-router"
import { useTranslation } from "react-i18next"
import { listNotifications } from "../lib/api"
import Ionicons from "@expo/vector-icons/Ionicons"
import { usePalette, useStyles, type Palette } from "../lib/theme"

const POLL_MS = 15000

// Six tabs left no room for a label, so notifications live behind a bell in
// the header — the same place the web client keeps them.
export default function NotificationBell() {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const [unread, setUnread] = useState(0)

  // Every tab has its own header, so only the bell on screen polls. Coming back
  // from the list refocuses the tab, which re-reads the count at once.
  useFocusEffect(useCallback(() => {
    let alive = true
    const tick = () =>
      listNotifications(true)
        .then((res) => alive && setUnread(res.unread_count))
        .catch(() => {
          /* transient */
        })
    tick()
    const h = setInterval(tick, POLL_MS)
    return () => {
      alive = false
      clearInterval(h)
    }
  }, []))

  return (
    <Pressable
      onPress={() => router.push("/notifications")}
      style={styles.btn}
      hitSlop={8}
      accessibilityRole="button"
      accessibilityLabel={t("notifications.title", { defaultValue: "Notifications" })}
    >
      <Ionicons name="notifications-outline" size={24} color={colors.text} />
      {unread > 0 && (
        <View style={styles.badge}>
          <Text style={styles.badgeText}>{unread > 99 ? "99+" : unread}</Text>
        </View>
      )}
    </Pressable>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  btn: { padding: 4 },
  icon: { fontSize: 20 },
  badge: {
    position: "absolute",
    top: -2,
    right: -6,
    minWidth: 18,
    height: 18,
    paddingHorizontal: 4,
    borderRadius: 9,
    backgroundColor: colors.hot,
    alignItems: "center",
    justifyContent: "center",
  },
  badgeText: { color: colors.hotInk, fontSize: 11, fontWeight: "700" },
})
