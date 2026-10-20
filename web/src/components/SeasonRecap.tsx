import { useEffect, useState } from "react"
import { useTranslation } from "react-i18next"
import { getSeasonRecap, type SeasonRecap as Recap, shareSeasonRecap } from "../api"
import ShareButtons from "./ShareButtons"
import { fmtRating, fmtDelta } from "../lib/ntrp"

function Stat({ value, label }: { value: string | number; label: string }) {
  return (
    <div>
      <div className="text-2xl font-bold tabular-nums">{value}</div>
      <div className="text-xs text-muted-foreground">{label}</div>
    </div>
  )
}

// A league season in numbers, on the season's card: where you stand and what
// you played. Shareable once the season is over and the place is final.
export default function SeasonRecap({ seasonId }: { seasonId: number }) {
  const { t } = useTranslation()
  const [recap, setRecap] = useState<Recap | null>(null)

  useEffect(() => {
    getSeasonRecap(seasonId).then(setRecap).catch(() => setRecap(null))
  }, [seasonId])

  if (!recap || recap.matches === 0) return null
  const { season } = recap
  const finished = season.status === "finished"
  return (
    <div className="mt-4 rounded-lg bg-secondary/50 p-3">
      <h3 className="text-sm font-semibold mb-2">{t("league.recap_title")}</h3>
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-4">
        {season.place != null && (
          <Stat value={season.place} label={t(finished ? "league.recap_place" : "league.recap_place_now", { players: season.players })} />
        )}
        <Stat value={recap.matches} label={t("recap.matches")} />
        <Stat value={`${recap.wins}–${recap.losses}`} label={t("recap.wins_losses")} />
        {recap.rating && <Stat value={fmtDelta(recap.rating.delta)} label={t("recap.rating", { from: fmtRating(recap.rating.from), to: fmtRating(recap.rating.to) })} />}
      </div>
      <ul className="mt-3 space-y-1 text-sm">
        {recap.longest && <li>{t("recap.longest", { score: recap.longest.score, name: recap.longest.opponent.full_name })}</li>}
        {recap.best_win && <li>{t("recap.best_win", { gap: recap.best_win.gap, name: recap.best_win.opponent.full_name })}</li>}
      </ul>
      {finished && <ShareButtons load={() => shareSeasonRecap(seasonId)} onError={(e) => alert(e)} />}
    </div>
  )
}
