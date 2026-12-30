import { useCallback, useState } from "react"
import { View } from "react-native"
import { Pressable } from "./Pressable"
import { Text } from "./Text"
import { router, useFocusEffect, type Href } from "expo-router"
import { useTranslation } from "react-i18next"
import { type Arena, listArenas, unwrapError } from "../lib/api"
import { arenaWhen } from "../lib/arena"
import { type Palette, usePalette } from "../lib/theme"

// Weekend arenas on the league screen: what is on, soon, or just finished.
export default function Arenas() {
  const colors = usePalette()
  const card = cardOf(colors)
  const badge = badgeOf(colors)
  const { t, i18n } = useTranslation()
  const [arenas, setArenas] = useState<Arena[] | null>(null)
  const [error, setError] = useState<string | null>(null)

  const load = useCallback(() => listArenas().then(setArenas).catch((e) => setError(unwrapError(e).message)), [])
  useFocusEffect(useCallback(() => { load() }, [load]))

  return (
    <View style={{ gap: 12, marginTop: 8 }}>
      <Text style={{ fontSize: 20, fontWeight: "700" }}>{t("arena.title")}</Text>
      <Text style={{ fontSize: 13, color: colors.muted, lineHeight: 19 }}>{t("arena.lead")}</Text>
      {error && <Text style={{ color: colors.loss }}>{error}</Text>}
      {arenas === null ? (
        <Text style={{ color: colors.muted }}>{t("common.loading")}</Text>
      ) : arenas.length === 0 ? (
        <View style={card}><Text style={{ color: colors.muted }}>{t("arena.empty")}</Text></View>
      ) : (
        arenas.map((a) => (
          <Pressable key={a.id} style={card} onPress={() => router.push(`/arenas/${a.id}` as Href)}>
            <View style={{ flexDirection: "row", justifyContent: "space-between", gap: 8 }}>
              <Text style={{ fontSize: 17, fontWeight: "700", flexShrink: 1 }}>{a.name}</Text>
              <Text style={[ badge, a.status === "running" && { backgroundColor: colors.hot, color: colors.hotInk } ]}>{t(`arena.status_${a.status}`)}</Text>
            </View>
            <Text style={{ color: colors.muted, fontSize: 13, marginTop: 2 }}>{arenaWhen(a, i18n.resolvedLanguage)} · {a.location}</Text>
            <Text style={{ color: colors.muted, fontSize: 12, marginTop: 4 }}>{t("arena.players", { count: a.players_count })}</Text>
          </Pressable>
        ))
      )}
    </View>
  )
}

const cardOf = (colors: Palette) => ({ backgroundColor: colors.surface, borderRadius: 18, padding: 14, borderWidth: 1, borderColor: colors.line }) as const
const badgeOf = (colors: Palette) => ({ alignSelf: "flex-start", backgroundColor: colors.surface2, color: colors.text, fontSize: 11, fontWeight: "600", paddingHorizontal: 8, paddingVertical: 2, borderRadius: 999, overflow: "hidden" }) as const
