import { useEffect } from "react"
import { ActivityIndicator, View } from "react-native"
import { router, Stack, useLocalSearchParams, type Href } from "expo-router"
import { useTranslation } from "react-i18next"

import { Text } from "../../components/Text"
import { $api } from "../../lib/client"
import { usePalette } from "../../lib/theme"

// A player's card link (/i/<token>) opened in the app — a universal link from
// WhatsApp or Telegram. The card names the player by their invite token; the
// app shows them by id, so this asks the API who it is and moves on.
export default function InviteLink() {
  const { token } = useLocalSearchParams<{ token: string }>()
  const { t } = useTranslation()
  const colors = usePalette()
  const card = $api.useQuery("get", "/i/{token}", { params: { path: { token: String(token) } } }, { retry: false })
  const id = card.data?.player.user.id

  useEffect(() => {
    if (id) router.replace(`/players/${id}` as Href)
  }, [id])

  return (
    <View style={{ flex: 1, alignItems: "center", justifyContent: "center", padding: 24, backgroundColor: colors.bg }}>
      <Stack.Screen options={{ title: "" }} />
      {card.isError ? <Text style={{ textAlign: "center" }}>{t("invite.not_found")}</Text> : <ActivityIndicator color={colors.hotText} />}
    </View>
  )
}
