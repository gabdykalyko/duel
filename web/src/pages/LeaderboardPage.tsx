import { useEffect, useState } from "react"
import { Link, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { listCities, listPlayers, listSports, NTRP_LEVELS, type Level, type PlayerListItem, type Sport, type CityOption } from "../api"
import { Card } from "../components/ui"
import { Scale } from "lucide-react"
import { ntrpText, fmtRating } from "../lib/ntrp"

export default function LeaderboardPage() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [sports, setSports] = useState<Sport[]>([])
  const [cities, setCities] = useState<CityOption[]>([])
  const [activeSport, setActiveSport] = useState<string>("tennis")
  const [city, setCity] = useState("")
  const [level, setLevel] = useState<Level | "">("")
  const [players, setPlayers] = useState<PlayerListItem[]>([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    listSports().then(setSports)
  }, [])

  useEffect(() => {
    listCities().then((res) => setCities(res.cities)).catch(() => setCities([]))
  }, [])

  useEffect(() => {
    setLoading(true)
    listPlayers({
      sport: activeSport,
      city: city || undefined,
      level: (level || undefined) as Level | undefined,
    })
      .then((res) => setPlayers(res.players))
      .finally(() => setLoading(false))
  }, [activeSport, city, level])

  return (
    <div>
      <h1 className="text-[28px] font-semibold tracking-tight mb-4">{t("leaderboard.title")}</h1>

      <div className="flex gap-2 mb-4 items-end flex-wrap">
        <div className="flex gap-1">
          {sports.map((s) => (
            <button
              key={s.slug}
              onClick={() => setActiveSport(s.slug)}
              className={`h-9 px-3 rounded-lg text-sm font-medium transition-colors ${
                s.slug === activeSport
                  ? "bg-secondary text-secondary-foreground"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              {s.name}
            </button>
          ))}
        </div>
        <select
          value={city}
          onChange={(e) => setCity(e.target.value)}
          className="text-sm h-9 px-3 rounded-lg border border-input bg-background outline-none focus-visible:ring-3 focus-visible:ring-ring/50"
        >
          <option value="">{t("leaderboard.filter_city")}</option>
          {cities.map((c) => (
            <option key={c.value} value={c.value}>{c.label}</option>
          ))}
        </select>
        <select
          value={level}
          onChange={(e) => setLevel(e.target.value as Level | "")}
          className="text-sm h-9 px-3 rounded-lg border border-input bg-background outline-none focus-visible:ring-3 focus-visible:ring-ring/50"
        >
          <option value="">{t("leaderboard.filter_level")}</option>
          {NTRP_LEVELS.map((l) => <option key={l} value={l}>{t("levels.ntrp", { level: l })}</option>)}
        </select>
      </div>

      <Card className="p-0 overflow-hidden">
        {loading ? (
          <p className="p-6 text-muted-foreground">{t("common.loading")}</p>
        ) : players.length === 0 ? (
          <p className="p-6 text-muted-foreground">{t("leaderboard.empty")}</p>
        ) : (
          <table className="w-full">
            <thead>
              <tr className="text-left text-[13px] text-muted-foreground">
                <th className="px-3 h-10 w-12 font-medium">{t("leaderboard.rank")}</th>
                <th className="px-3 h-10 font-medium">{t("leaderboard.player")}</th>
                <th className="px-3 h-10 text-right font-medium">{t("leaderboard.matches")}</th>
                <th className="px-3 h-10 text-right font-medium">{t("leaderboard.score")}</th>
              </tr>
            </thead>
            <tbody>
              {players.map((p) => (
                <tr
                  key={p.user.id}
                  // The name is a real link, for keyboard and open-in-new-tab.
                  // But the row is what a reader aims at, so a click anywhere
                  // in it — the score, the city, the empty space — opens the
                  // player too.
                  onClick={(e) => {
                    if ((e.target as HTMLElement).closest("a")) return
                    navigate(`/players/${p.user.id}`)
                  }}
                  className={`border-t border-border cursor-pointer hover:bg-muted/60 ${p.provisional ? "bg-muted/40" : ""}`}
                >
                  <td className="p-3 text-muted-foreground tabular-nums">{p.rank ?? "—"}</td>
                  <td className="p-3">
                    <Link to={`/players/${p.user.id}`} className="flex items-center gap-3 hover:underline">
                      {p.user.photo_url ? (
                        <img src={p.user.photo_url} alt="" className="w-8 h-8 rounded-full object-cover" />
                      ) : (
                        <div className="w-8 h-8 rounded-full bg-secondary text-secondary-foreground flex items-center justify-center text-xs font-semibold">
                          {(p.user.first_name?.[0] || "?").toUpperCase()}
                        </div>
                      )}
                      <div>
                        <div className="font-medium">
                          {p.user.full_name || "—"}
                          {p.even_match && (
                            <span className="ml-2 text-xs font-medium text-green-700 dark:text-green-500" title={t("players.even_match_hint")}>
                              <Scale className="inline size-[1em] -mt-0.5 mr-1" aria-hidden="true" />{t("players.even_match")}
                            </span>
                          )}
                        </div>
                        <div className="text-xs text-muted-foreground">
                          {[p.user.district, p.user.city].filter(Boolean).join(", ") || "\u00a0"}
                        </div>
                      </div>
                    </Link>
                  </td>
                  <td className="p-3 text-right text-muted-foreground tabular-nums">{p.matches_played}</td>
                  <td className="p-3 text-right">
                    {p.provisional ? (
                      <span
                        className="inline-flex items-center h-5 px-2 rounded-full bg-secondary text-secondary-foreground text-xs font-medium"
                        title={t("rating.calibrating_hint", { count: p.matches_to_calibrate })}
                      >
                        {t("rating.calibrating")}
                      </span>
                    ) : (
                      <span className="text-[17px] font-semibold tabular-nums">{fmtRating(p.score)}</span>
                    )}
                    {p.provisional && p.level && <span className="block text-xs text-muted-foreground">{ntrpText(t, p.level, p.provisional)}</span>}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Card>
    </div>
  )
}
