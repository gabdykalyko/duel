import { Platform, View } from "react-native"
import { router, Stack } from "expo-router"
import { useTranslation } from "react-i18next"
import NotificationBell from "./NotificationBell"
import Avatar from "./Avatar"
import { Pressable } from "./Pressable"
import { useAuth } from "../lib/auth"
import { fonts, usePalette } from "../lib/theme"

// One tab's header: the native one (a large title that folds away on iOS),
// with the bell and the profile. The system tab bar has no header of its own,
// so every tab is a stack with a single screen.
export default function TabStack({ title, largeTitle = true }: { title: string; largeTitle?: boolean }) {
  const colors = usePalette()
  const { t } = useTranslation()
  const { user } = useAuth()
  return (
    <Stack
      screenOptions={{
        headerLargeTitle: largeTitle && Platform.OS === "ios",
        headerShadowVisible: false,
        headerLargeTitleShadowVisible: false,
        // No colour on iOS: with a large title, iOS 26 then draws no title at all.
        headerStyle: Platform.OS === "ios" ? undefined : { backgroundColor: colors.bg },
        contentStyle: { backgroundColor: colors.bg },
        headerTitleStyle: { fontFamily: fonts.displayHeavy, color: colors.text },
        headerLargeTitleStyle: { fontFamily: fonts.displayHeavy, color: colors.text },
        headerRight: () => (
          <View style={{ flexDirection: "row", alignItems: "center", gap: 4, paddingHorizontal: 4 }}>
            <NotificationBell />
            {user && (
              <Pressable onPress={() => router.push("/me")} hitSlop={6} accessibilityLabel={t("sections.profile")}>
                <Avatar user={user} size={32} />
              </Pressable>
            )}
          </View>
        ),
      }}
    >
      <Stack.Screen name="index" options={{ title }} />
    </Stack>
  )
}
