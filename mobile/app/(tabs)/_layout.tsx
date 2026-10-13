import { Tabs } from "expo-router"
import { useTranslation } from "react-i18next"
import { Text } from "react-native"

export default function TabsLayout() {
  const { t } = useTranslation()
  return (
    <Tabs
      screenOptions={{
        headerStyle: { backgroundColor: "#fff" },
        headerTitleStyle: { fontWeight: "700" },
        tabBarActiveTintColor: "#7c3aed",
        tabBarInactiveTintColor: "#71717a",
      }}
    >
      <Tabs.Screen
        name="index"
        options={{
          title: t("leaderboard.title"),
          tabBarLabel: t("tabs.leaderboard"),
          tabBarIcon: ({ color }) => <Text style={{ color, fontSize: 22 }}>🏆</Text>,
        }}
      />
      <Tabs.Screen
        name="games"
        options={{
          title: t("games.title"),
          tabBarLabel: t("tabs.games"),
          tabBarIcon: ({ color }) => <Text style={{ color, fontSize: 22 }}>🎾</Text>,
        }}
      />
      <Tabs.Screen
        name="challenges"
        options={{
          title: t("challenges.title", { defaultValue: "Challenges" }),
          tabBarLabel: t("challenges.title", { defaultValue: "Challenges" }),
          tabBarIcon: ({ color }) => <Text style={{ color, fontSize: 22 }}>⚔️</Text>,
        }}
      />
      <Tabs.Screen
        name="chat"
        options={{
          title: t("tabs.chat"),
          tabBarLabel: t("tabs.chat"),
          tabBarIcon: ({ color }) => <Text style={{ color, fontSize: 22 }}>💬</Text>,
        }}
      />
      <Tabs.Screen
        name="notifications"
        options={{
          title: t("notifications.title", { defaultValue: "Notifications" }),
          tabBarLabel: t("notifications.title", { defaultValue: "Notifications" }),
          tabBarIcon: ({ color }) => <Text style={{ color, fontSize: 22 }}>🔔</Text>,
        }}
      />
      <Tabs.Screen
        name="me"
        options={{
          title: t("tabs.me"),
          tabBarLabel: t("tabs.me"),
          tabBarIcon: ({ color }) => <Text style={{ color, fontSize: 22 }}>👤</Text>,
        }}
      />
    </Tabs>
  )
}
