import { useEffect, useState } from "react"
import { NativeTabs } from "expo-router/unstable-native-tabs"
import { useTranslation } from "react-i18next"
import { useAuth } from "../../lib/auth"
import { listConversations } from "../../lib/api"
import { usePalette } from "../../lib/theme"

// The same sections, under the same names, as the web (sections.* in i18n):
// Рейтинг · Кто свободен · Вызов · Игры · Чаты, and the profile behind the
// avatar in each header, beside the bell. The system's own tab bar (Liquid
// Glass, SF Symbols, its large-text and VoiceOver behaviour), so «Вызов» is a
// tab like the others rather than a button floating over the bar.
export default function TabsLayout() {
  const colors = usePalette()
  const { t } = useTranslation()
  const { user } = useAuth()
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

  return (
    <NativeTabs tintColor={colors.win} badgeBackgroundColor={colors.hot}>
      <NativeTabs.Trigger name="(home)">
        <NativeTabs.Trigger.Icon sf={{ default: "trophy", selected: "trophy.fill" }} md="emoji_events" />
        <NativeTabs.Trigger.Label>{t("sections.rating")}</NativeTabs.Trigger.Label>
      </NativeTabs.Trigger>
      <NativeTabs.Trigger name="games">
        <NativeTabs.Trigger.Icon sf={{ default: "tennisball", selected: "tennisball.fill" }} md="sports_tennis" />
        <NativeTabs.Trigger.Label>{t("sections.free")}</NativeTabs.Trigger.Label>
      </NativeTabs.Trigger>
      <NativeTabs.Trigger name="new">
        <NativeTabs.Trigger.Icon sf={{ default: "plus.circle", selected: "plus.circle.fill" }} md="add_circle" />
        <NativeTabs.Trigger.Label>{t("sections.challenge")}</NativeTabs.Trigger.Label>
      </NativeTabs.Trigger>
      <NativeTabs.Trigger name="challenges">
        <NativeTabs.Trigger.Icon sf="calendar" md="calendar_month" />
        <NativeTabs.Trigger.Label>{t("sections.games")}</NativeTabs.Trigger.Label>
      </NativeTabs.Trigger>
      <NativeTabs.Trigger name="chat">
        <NativeTabs.Trigger.Icon sf={{ default: "bubble.left.and.bubble.right", selected: "bubble.left.and.bubble.right.fill" }} md="chat" />
        <NativeTabs.Trigger.Label>{t("sections.chats")}</NativeTabs.Trigger.Label>
        {unread > 0 && <NativeTabs.Trigger.Badge>{unread > 99 ? "99+" : String(unread)}</NativeTabs.Trigger.Badge>}
      </NativeTabs.Trigger>
    </NativeTabs>
  )
}
