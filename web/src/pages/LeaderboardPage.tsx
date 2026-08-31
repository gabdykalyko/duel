import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { listPlayers, listSports, type Level, type PlayerListItem, type Sport } from "../api"
import { Card } from "../components/ui"

export default function LeaderboardPage() {
  const { t } = useTranslation()
  const [sports, setSports] = useState<Sport[]>([])
  const [activeSport, setActiveSport] = useState<string>("tennis")
  const [city, setCity] = useState("")
  const [level, setLevel] = useState<Level | "">("")
  const [players, setPlayers] = useState<PlayerListItem[]>([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    listSports().then(setSports)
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
      <h1 className="text-2xl font-bold mb-4">{t("leaderboard.title")}</h1>

      <div className="flex gap-2 mb-4 items-end flex-wrap">
        <div className="flex gap-1">
          {sports.map((s) => (
            <button
              key={s.slug}
              onClick={() => setActiveSport(s.slug)}
              className={`px-3 py-1.5 rounded text-sm font-medium ${
                s.slug === activeSport
                  ? "bg-violet-600 text-white"
                  : "bg-zinc-100 dark:bg-zinc-800 text-zinc-700 dark:text-zinc-300"
              }`}
            >
              {s.name}
            </button>
          ))}
        </div>
        <input
          placeholder={t("leaderboard.filter_city")}
          value={city}
          onChange={(e) => setCity(e.target.value)}
          className="text-sm px-3 py-1.5 rounded border border-zinc-300 dark:border-zinc-700 bg-white dark:bg-zinc-900"
        />
        <select
          value={level}
          onChange={(e) => setLevel(e.target.value as Level | "")}
          className="text-sm px-3 py-1.5 rounded border border-zinc-300 dark:border-zinc-700 bg-white dark:bg-zinc-900"
        >
          <option value="">{t("leaderboard.filter_level")}</option>
          <option value="beginner">{t("levels.beginner")}</option>
          <option value="intermediate">{t("levels.intermediate")}</option>
          <option value="advanced">{t("levels.advanced")}</option>
          <option value="pro">{t("levels.pro")}</option>
        </select>
      </div>

      <Card className="p-0 overflow-hidden">
        {loading ? (
          <p className="p-6 text-zinc-500">{t("common.loading")}</p>
        ) : players.length === 0 ? (
          <p className="p-6 text-zinc-500">{t("leaderboard.empty")}</p>
        ) : (
          <table className="w-full">
            <thead className="bg-zinc-50 dark:bg-zinc-800/50">
              <tr className="text-left text-sm text-zinc-500">
                <th className="p-3 w-12">{t("leaderboard.rank")}</th>
                <th className="p-3">{t("leaderboard.player")}</th>
                <th className="p-3 text-right">{t("leaderboard.score")}</th>
                <th className="p-3 text-right">{t("leaderboard.matches")}</th>
              </tr>
            </thead>
            <tbody>
              {players.map((p) => (
                <tr key={p.user.id} className="border-t border-zinc-100 dark:border-zinc-800">
                  <td className="p-3 text-zinc-500">{p.rank ?? "—"}</td>
                  <td className="p-3">
                    <Link to={`/players/${p.user.id}`} className="flex items-center gap-3 hover:underline">
                      {p.user.photo_url ? (
                        <img src={p.user.photo_url} alt="" className="w-8 h-8 rounded-full object-cover" />
                      ) : (
                        <div className="w-8 h-8 rounded-full bg-zinc-200 dark:bg-zinc-700 flex items-center justify-center text-xs font-bold">
                          {(p.user.first_name?.[0] || "?").toUpperCase()}
                        </div>
                      )}
                      <div>
                        <div className="font-medium">{p.user.full_name || "—"}</div>
                        {p.user.city && <div className="text-xs text-zinc-500">{p.user.city}</div>}
                      </div>
                    </Link>
                  </td>
                  <td className="p-3 text-right font-semibold">
                    {p.provisional ? (
                      <span
                        className="text-zinc-400 font-normal"
                        title={t("rating.calibrating_hint", { count: p.matches_to_calibrate })}
                      >
                        {t("rating.calibrating")}
                      </span>
                    ) : (
                      p.score
                    )}
                  </td>
                  <td className="p-3 text-right text-zinc-500">{p.matches_played}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Card>
    </div>
  )
}
