import { Modal, View } from "react-native"
import { Pressable } from "./Pressable"
import { Text } from "./Text"
import { useTranslation } from "react-i18next"
import { useAuth } from "../lib/auth"
import { usePalette } from "../lib/theme"

// Signed in, but the API cannot be reached on launch. The token is kept (only
// a 401 ends a session), so this is a retry, not the sign-in screen.
export default function Unreachable() {
  const colors = usePalette()
  const { t } = useTranslation()
  const { user, unreachable, refresh } = useAuth()
  return (
    <Modal visible={unreachable && !user} transparent animationType="fade">
      <View style={{ flex: 1, backgroundColor: colors.bg, justifyContent: "center", alignItems: "center", padding: 24, gap: 8 }}>
        <Text style={{ fontSize: 18, fontWeight: "700" }}>{t("common.unreachable")}</Text>
        <Text style={{ color: colors.muted, textAlign: "center" }}>{t("common.unreachable_hint")}</Text>
        <Pressable style={{ marginTop: 12, backgroundColor: colors.hot, paddingHorizontal: 20, paddingVertical: 12, borderRadius: 8 }} onPress={() => refresh()}>
          <Text style={{ color: colors.hotInk, fontWeight: "600" }}>{t("common.retry")}</Text>
        </Pressable>
      </View>
    </Modal>
  )
}
