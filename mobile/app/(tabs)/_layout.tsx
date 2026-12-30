import { useEffect, useState } from "react"
import { View } from "react-native"
import { Pressable } from "../../components/Pressable"
import { router, Tabs } from "expo-router"
import { useTranslation } from "react-i18next"
import Ionicons from "@expo/vector-icons/Ionicons"
import NotificationBell from "../../components/NotificationBell"
import ChallengeSheet from "../../components/ChallengeSheet"
import Avatar from "../../components/Avatar"
import { Text } from "../../components/Text"
import { useAuth } from "../../lib/auth"
import { listConversations } from "../../lib/api"
import { fonts, usePalette } from "../../lib/theme"

// The same sections, under the same names, as the web (sections.* in i18n):
// Рейтинг · Кто свободен · [+ Вызов] · Игры · Чаты, and the profile behind the
// avatar in the header, beside the bell.
export default function TabsLayout() {
  const colors = usePalette()
  const { t } = useTranslation()
  const { user } = useAuth()
  const [sheet, setSheet] = useState(false)
  // Unread messages across every chat, on the Chats tab. A poll, like the
  // chat's own fallback: cheap, and right even when the socket is down.
  const [unread, setUnread] = useState(0)
  useEffect(() => {
    if (!user) return
    let alive = true
    const load = () =>
      listConversations()
        .then((list) => { if (alive) setUnread(list.reduce((sum, c) => sum + (c.unread_count || 0), 0)) })
        .catch(() => {})
    load()
    const timer = setInterval(load, 15000)
    return () => { alive = false; clearInterval(timer) }
  }, [user])

  const headerRight = () => (
    <View style={{ flexDirection: "row", alignItems: "center", marginRight: 12, gap: 4 }}>
      <NotificationBell />
      {user && (
        <Pressable onPress={() => router.push("/me")} hitSlop={6} accessibilityRole="button" accessibilityLabel={t("sections.profile")}>
          <Avatar user={user} size={32} />
        </Pressable>
      )}
    </View>
  )

  return (
    <>
      <Tabs
        screenOptions={{
          headerStyle: { backgroundColor: colors.bg },
          headerShadowVisible: false,
          // The header is one line of a fixed height, between the edge and two
          // buttons: the title shrinks to fit rather than being cut.
          headerTitle: ({ children }) => (
            <Text numberOfLines={1} adjustsFontSizeToFit maxFontSizeMultiplier={1.4} accessibilityRole="header" style={{ fontFamily: fonts.displayHeavy, fontSize: 20, color: colors.text }}>
              {children}
            </Text>
          ),
          tabBarStyle: { backgroundColor: colors.tabbar, borderTopColor: colors.line },
          tabBarActiveTintColor: colors.win,
          tabBarInactiveTintColor: colors.muted,
          // «Кто свободен» is the longest label; one line, shrunk to fit
          // rather than cut, at the same size as the «+ Вызов» under the button.
          tabBarLabel: ({ children, color }) => (
            <Text numberOfLines={1} adjustsFontSizeToFit minimumFontScale={0.85} maxFontSizeMultiplier={1.4} style={{ fontSize: 10.5, lineHeight: 14, fontWeight: "600", color, letterSpacing: -0.3 }}>
              {children}
            </Text>
          ),
          headerRight,
        }}
      >
        <Tabs.Screen
          name="index"
          options={{
            title: t("sections.rating"),
            tabBarIcon: ({ color, focused }) => <Ionicons accessible={false} importantForAccessibility="no" name={focused ? "trophy" : "trophy-outline"} size={24} color={color as string} />,
          }}
        />
        <Tabs.Screen
          name="games"
          options={{
            title: t("sections.free"),
            tabBarIcon: ({ color, focused }) => <Ionicons accessible={false} importantForAccessibility="no" name={focused ? "tennisball" : "tennisball-outline"} size={24} color={color as string} />,
          }}
        />
        <Tabs.Screen
          name="new"
          options={{
            title: t("sections.challenge"),
            // Not a screen: the button opens the sheet and goes nowhere.
            tabBarButton: () => (
              <Pressable
                onPress={() => setSheet(true)}
                style={{ flex: 1, alignItems: "center" }}
                accessibilityRole="button"
                accessibilityLabel={t("sections.challenge")}
              >
                <View style={{ marginTop: -18, width: 52, height: 52, borderRadius: 16, backgroundColor: colors.hot, alignItems: "center", justifyContent: "center", borderWidth: 4, borderColor: colors.tabbar }}>
                  <Ionicons name="add" size={28} color={colors.hotInk} />
                </View>
                <Text numberOfLines={1} maxFontSizeMultiplier={1.4} style={{ fontSize: 10.5, lineHeight: 14, fontWeight: "600", marginTop: 2 }}>{t("sections.challenge")}</Text>
              </Pressable>
            ),
          }}
        />
        <Tabs.Screen
          name="challenges"
          options={{
            title: t("sections.games"),
            tabBarIcon: ({ color, focused }) => <Ionicons accessible={false} importantForAccessibility="no" name={focused ? "calendar" : "calendar-outline"} size={24} color={color as string} />,
          }}
        />
        <Tabs.Screen
          name="chat"
          options={{
            title: t("sections.chats"),
            tabBarBadge: unread > 0 ? (unread > 99 ? "99+" : unread) : undefined,
            tabBarBadgeStyle: { backgroundColor: colors.hot, color: colors.hotInk, fontSize: 11 },
            tabBarIcon: ({ color, focused }) => <Ionicons accessible={false} importantForAccessibility="no" name={focused ? "chatbubbles" : "chatbubbles-outline"} size={24} color={color as string} />,
          }}
        />
      </Tabs>
      <ChallengeSheet visible={sheet} onClose={() => setSheet(false)} />
    </>
  )
}
