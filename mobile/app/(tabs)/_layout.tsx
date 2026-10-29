import { Tabs } from "expo-router"
import { useTranslation } from "react-i18next"
import Ionicons from "@expo/vector-icons/Ionicons"
import NotificationBell from "../../components/NotificationBell"

export default function TabsLayout() {
  const { t } = useTranslation()
  return (
    <Tabs
      screenOptions={{
        headerStyle: { backgroundColor: "#fff" },
        headerTitleStyle: { fontWeight: "700" },
        tabBarActiveTintColor: "#a54a28",
        tabBarInactiveTintColor: "#71717a",
        headerRight: () => <NotificationBell />,
      }}
    >
      <Tabs.Screen
        name="index"
        options={{
          title: t("leaderboard.title"),
          tabBarLabel: t("tabs.leaderboard"),
          tabBarIcon: ({ color, focused }) => <Ionicons name={focused ? "trophy" : "trophy-outline"} size={24} color={color as string} />,
        }}
      />
      <Tabs.Screen
        name="games"
        options={{
          title: t("games.title"),
          tabBarLabel: t("tabs.games"),
          tabBarIcon: ({ color, focused }) => <Ionicons name={focused ? "tennisball" : "tennisball-outline"} size={24} color={color as string} />,
        }}
      />
      <Tabs.Screen
        name="challenges"
        options={{
          title: t("challenges.title", { defaultValue: "Challenges" }),
          tabBarLabel: t("challenges.title", { defaultValue: "Challenges" }),
          tabBarIcon: ({ color, focused }) => <Ionicons name={focused ? "calendar" : "calendar-outline"} size={24} color={color as string} />,
        }}
      />
      <Tabs.Screen
        name="chat"
        options={{
          title: t("tabs.chat"),
          tabBarLabel: t("tabs.chat"),
          tabBarIcon: ({ color, focused }) => <Ionicons name={focused ? "chatbubbles" : "chatbubbles-outline"} size={24} color={color as string} />,
        }}
      />
      <Tabs.Screen
        name="me"
        options={{
          title: t("tabs.me"),
          tabBarLabel: t("tabs.me"),
          tabBarIcon: ({ color, focused }) => <Ionicons name={focused ? "person-circle" : "person-circle-outline"} size={24} color={color as string} />,
        }}
      />
    </Tabs>
  )
}
