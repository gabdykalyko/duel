import { useCallback, useState } from "react"
import { Pressable, Text, View } from "react-native"
import { router, useFocusEffect, type Href } from "expo-router"
import { useTranslation } from "react-i18next"
import { type Arena, listArenas, unwrapError } from "../lib/api"
import { arenaWhen } from "../lib/arena"

// Weekend arenas on the league screen: what is on, soon, or just finished.
export default function Arenas() {
  const { t, i18n } = useTranslation()
  const [arenas, setArenas] = useState<Arena[] | null>(null)
  const [error, setError] = useState<string | null>(null)

  const load = useCallback(() => listArenas().then(setArenas).catch((e) => setError(unwrapError(e).message)), [])
  useFocusEffect(useCallback(() => { load() }, [load]))

  return (
    <View style={{ gap: 12, marginTop: 8 }}>
      <Text style={{ fontSize: 20, fontWeight: "700" }}>{t("arena.title")}</Text>
      <Text style={{ fontSize: 13, color: "#52525b", lineHeight: 19 }}>{t("arena.lead")}</Text>
      {error && <Text style={{ color: "#dc2626" }}>{error}</Text>}
      {arenas === null ? (
        <Text style={{ color: "#71717a" }}>{t("common.loading")}</Text>
      ) : arenas.length === 0 ? (
        <View style={card}><Text style={{ color: "#71717a" }}>{t("arena.empty")}</Text></View>
      ) : (
        arenas.map((a) => (
          <Pressable key={a.id} style={card} onPress={() => router.push(`/arenas/${a.id}` as Href)}>
            <View style={{ flexDirection: "row", justifyContent: "space-between", gap: 8 }}>
              <Text style={{ fontSize: 17, fontWeight: "700", flexShrink: 1 }}>{a.name}</Text>
              <Text style={[ badge, a.status === "running" && { backgroundColor: "#a54a28", color: "#fff" } ]}>{t(`arena.status_${a.status}`)}</Text>
            </View>
            <Text style={{ color: "#71717a", fontSize: 13, marginTop: 2 }}>{arenaWhen(a, i18n.resolvedLanguage)} · {a.location}</Text>
            <Text style={{ color: "#71717a", fontSize: 12, marginTop: 4 }}>{t("arena.players", { count: a.players_count })}</Text>
          </Pressable>
        ))
      )}
    </View>
  )
}

const card = { backgroundColor: "#fff", borderRadius: 10, padding: 14, borderWidth: 1, borderColor: "#e5e5e5" } as const
const badge = { alignSelf: "flex-start", backgroundColor: "#f4f4f5", color: "#3f3f46", fontSize: 11, fontWeight: "600", paddingHorizontal: 8, paddingVertical: 2, borderRadius: 999, overflow: "hidden" } as const
