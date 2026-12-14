import { useEffect, useState } from "react"
import { View } from "react-native"
import { Text } from "./Text"
import { useTranslation } from "react-i18next"
import { getSeasonRecap, type SeasonRecap as Recap, shareSeasonRecap } from "../lib/api"
import { notify } from "../lib/confirm"
import ShareButtons from "./ShareButtons"
import { fmtRating, fmtDelta } from "../lib/ntrp"
import { usePalette } from "../lib/theme"

// A league season in numbers, on the season's card: where you stand and what
// you played. Shareable once the season is over and the place is final.
export default function SeasonRecap({ seasonId }: { seasonId: number }) {
  const colors = usePalette()
  const { t } = useTranslation()
  const [recap, setRecap] = useState<Recap | null>(null)

  useEffect(() => {
    getSeasonRecap(seasonId).then(setRecap).catch(() => setRecap(null))
  }, [seasonId])

  if (!recap || recap.matches === 0) return null
  const { season } = recap
  const finished = season.status === "finished"
  const stats: [string, string][] = [
    ...(season.place != null
      ? [[String(season.place), t(finished ? "league.recap_place" : "league.recap_place_now", { players: season.players })] as [string, string]]
      : []),
    [String(recap.matches), t("recap.matches")],
    [`${recap.wins}–${recap.losses}`, t("recap.wins_losses")],
    ...(recap.rating
      ? [[fmtDelta(recap.rating.delta), t("recap.rating", { from: fmtRating(recap.rating.from), to: fmtRating(recap.rating.to) })] as [string, string]]
      : []),
  ]
  return (
    <View style={{ marginTop: 12, backgroundColor: colors.hotSoft, borderRadius: 8, padding: 12 }}>
      <Text style={{ fontWeight: "700" }}>{t("league.recap_title")}</Text>
      <View style={{ flexDirection: "row", flexWrap: "wrap", marginTop: 8, rowGap: 10 }}>
        {stats.map(([value, label]) => (
          <View key={label} style={{ width: "50%" }}>
            <Text style={{ fontSize: 22, fontWeight: "700" }}>{value}</Text>
            <Text style={{ fontSize: 12, color: colors.muted }}>{label}</Text>
          </View>
        ))}
      </View>
      {recap.longest && <Text style={{ marginTop: 8, fontSize: 13 }}>{t("recap.longest", { score: recap.longest.score, name: recap.longest.opponent.full_name })}</Text>}
      {recap.best_win && <Text style={{ marginTop: 4, fontSize: 13 }}>{t("recap.best_win", { gap: recap.best_win.gap, name: recap.best_win.opponent.full_name })}</Text>}
      {finished && <ShareButtons load={() => shareSeasonRecap(seasonId)} onError={notify} />}
    </View>
  )
}
