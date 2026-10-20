import { useEffect, useState } from "react"
import { useTranslation } from "react-i18next"
import { getRecap, type Recap, shareRecap } from "../api"
import ShareButtons from "./ShareButtons"
import { Card } from "./ui"
import { fmtRating, fmtDelta } from "../lib/ntrp"

function Stat({ value, label }: { value: string | number; label: string }) {
  return (
    <div>
      <div className="text-2xl font-bold tabular-nums">{value}</div>
      <div className="text-xs text-muted-foreground">{label}</div>
    </div>
  )
}

// The year in numbers, on the profile. Nothing at all before the first match.
export default function RecapCard() {
  const { t } = useTranslation()
  const [recap, setRecap] = useState<Recap | null>(null)

  useEffect(() => {
    getRecap().then(setRecap).catch(() => setRecap(null))
  }, [])

  if (!recap || recap.matches === 0) return null
  return (
    <Card>
      <h2 className="text-lg font-bold mb-3">{t("recap.title", { year: recap.year })}</h2>
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-4">
        <Stat value={recap.matches} label={t("recap.matches")} />
        <Stat value={`${recap.wins}–${recap.losses}`} label={t("recap.wins_losses")} />
        {recap.rating && <Stat value={fmtDelta(recap.rating.delta)} label={t("recap.rating", { from: fmtRating(recap.rating.from), to: fmtRating(recap.rating.to) })} />}
        {!!recap.courts && <Stat value={recap.courts} label={t("recap.courts")} />}
      </div>
      <ul className="mt-4 space-y-1 text-sm">
        {recap.top_opponent && <li>{t("recap.top_opponent", { name: recap.top_opponent.user.full_name, count: recap.top_opponent.matches })}</li>}
        {recap.longest && <li>{t("recap.longest", { score: recap.longest.score, name: recap.longest.opponent.full_name })}</li>}
        {recap.best_win && <li>{t("recap.best_win", { gap: recap.best_win.gap, name: recap.best_win.opponent.full_name })}</li>}
      </ul>
      <ShareButtons load={() => shareRecap(recap.year)} onError={(e) => alert(e)} />
    </Card>
  )
}
