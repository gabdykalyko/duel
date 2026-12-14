import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import {
  joinLeagueSeason,
  leaveLeagueSeason,
  listLeagueSeasons,
  type LeagueSeason,
  type LeagueStandingRow,
  unwrapError,
} from "../api"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner } from "../components/ui"
import Ladders from "../components/Ladders"
import Arenas from "../components/Arenas"
import SeasonRecap from "../components/SeasonRecap"

function formatDay(iso: string, lang: string) {
  return new Date(iso).toLocaleDateString(lang, { day: "numeric", month: "long" })
}

export default function LeaguePage() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [seasons, setSeasons] = useState<LeagueSeason[] | null>(null)
  const [error, setError] = useState<string | null>(null)

  const refresh = () => listLeagueSeasons().then(setSeasons).catch((e) => setError(unwrapError(e).message))

  useEffect(() => {
    listLeagueSeasons().then(setSeasons).catch((e) => setError(unwrapError(e).message))
  }, [])

  if (!user) return null

  // The player's own city first: a season elsewhere is something to know
  // about, not something to sign up for by mistake.
  const sorted = [...(seasons ?? [])].sort((a, b) => Number(b.city === user.city) - Number(a.city === user.city))

  return (
    <div className="max-w-3xl mx-auto">
      <h1 className="heading text-[26px]">{t("sections.league")}</h1>
      <p className="text-sm text-muted-foreground mt-1 mb-4">{t("league.lead")}</p>
      <ErrorBanner message={error} />
      {seasons === null ? (
        <p className="text-muted-foreground">{t("common.loading")}</p>
      ) : sorted.length === 0 ? (
        <Card><p className="text-muted-foreground">{t("league.empty")}</p></Card>
      ) : (
        <div className="space-y-4">
          {sorted.map((s) => (
            <SeasonCard key={s.id} season={s} userId={user.id} onChange={refresh} setError={setError} />
          ))}
        </div>
      )}
      <Arenas />
      <Ladders />
    </div>
  )
}

function SeasonCard({ season, userId, onChange, setError }: {
  season: LeagueSeason
  userId: number
  onChange: () => void
  setError: (e: string | null) => void
}) {
  const { t, i18n } = useTranslation()
  const lang = i18n.resolvedLanguage || "ru"
  const [busy, setBusy] = useState(false)
  const mine = season.divisions.find((d) => d.id === season.my_entry?.division_id)
  const others = season.divisions.filter((d) => d !== mine)

  const act = async (fn: () => Promise<unknown>) => {
    setBusy(true)
    setError(null)
    try { await fn(); onChange() } catch (e) { setError(unwrapError(e).message) } finally { setBusy(false) }
  }

  return (
    <Card>
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h2 className="text-lg font-bold">{season.name}</h2>
          <p className="text-sm text-muted-foreground">
            {season.city} · {formatDay(season.starts_at, lang)} — {formatDay(season.ends_at, lang)}
          </p>
          <p className="text-xs mt-1">
            <span className="inline-flex items-center h-5 px-2 rounded-full bg-secondary text-secondary-foreground font-medium">
              {t(`league.status_${season.status}`)}
            </span>
          </p>
        </div>
        {season.status === "registration" && (
          season.my_entry ? (
            <Button variant="ghost" disabled={busy} onClick={() => act(() => leaveLeagueSeason(season.id))}>{t("league.leave")}</Button>
          ) : (
            <Button disabled={busy} onClick={() => act(() => joinLeagueSeason(season.id))}>{t("league.join")}</Button>
          )
        )}
      </div>

      {season.status === "registration" && (
        <p className="text-sm mt-3">
          {t("league.signed_up", { count: season.entries_count })}
          {season.my_entry && <span className="block text-muted-foreground mt-1">{t("league.you_are_in", { size: season.division_size })}</span>}
        </p>
      )}

      {season.status === "finished" && season.my_entry?.final_place && mine && (
        <p className="text-sm font-medium mt-3">
          🏆 {t("league.place_final", { place: season.my_entry.final_place, players: mine.standings.length, division: mine.name })}
        </p>
      )}

      {season.status === "active" && mine && (
        <p className="text-sm mt-3">
          {t("league.deadline", { date: formatDay(season.ends_at, lang) })}{" "}
          <Link to="/challenges" className="text-hot-text hover:underline">{t("league.my_games")}</Link>
        </p>
      )}

      {mine && season.status !== "registration" && <SeasonRecap seasonId={season.id} />}

      {mine && (
        <div className="mt-4">
          <h3 className="text-sm font-semibold mb-2">{t("league.division", { name: mine.name })} · {t("league.your_division")}</h3>
          <StandingsTable rows={mine.standings} userId={userId} />
        </div>
      )}

      {others.length > 0 && (
        <details className="mt-4" open={!mine}>
          <summary className="text-sm text-muted-foreground cursor-pointer">{t("league.other_divisions")}</summary>
          <div className="space-y-4 mt-3">
            {others.map((d) => (
              <div key={d.id}>
                <h3 className="text-sm font-semibold mb-2">{t("league.division", { name: d.name })}</h3>
                <StandingsTable rows={d.standings} userId={userId} />
              </div>
            ))}
          </div>
        </details>
      )}

      {season.divisions.length > 0 && <p className="text-xs text-muted-foreground mt-3">{t("league.scoring")}</p>}
    </Card>
  )
}

function StandingsTable({ rows, userId }: { rows: LeagueStandingRow[]; userId: number }) {
  const { t } = useTranslation()
  return (
    <div className="overflow-x-auto -mx-1">
      <table className="w-full text-sm tabular-nums">
        <thead>
          <tr className="text-xs text-muted-foreground text-right">
            <th className="p-1 text-left">#</th>
            <th className="p-1 text-left">{t("league.col_player")}</th>
            <th className="p-1" title={t("league.col_played_hint")}>{t("league.col_played")}</th>
            <th className="p-1">{t("league.col_wins")}</th>
            <th className="p-1">{t("league.col_losses")}</th>
            <th className="p-1">{t("league.col_sets")}</th>
            <th className="p-1 hidden sm:table-cell">{t("league.col_games")}</th>
            <th className="p-1">{t("league.col_points")}</th>
          </tr>
        </thead>
        <tbody>
          {rows.map((r) => (
            <tr key={r.user.id} className={`border-t border-border text-right ${r.user.id === userId ? "bg-secondary/60 font-medium" : ""}`}>
              <td className="p-1 text-left text-muted-foreground">{r.place}</td>
              <td className="p-1 text-left">
                {r.user.deleted ? (
                  <span className="text-muted-foreground">{r.user.full_name}</span>
                ) : (
                  <Link to={`/players/${r.user.id}`} className="hover:underline">{r.user.full_name || "—"}</Link>
                )}
              </td>
              <td className="p-1">{r.played}</td>
              <td className="p-1">{r.wins}</td>
              <td className="p-1">{r.losses}</td>
              <td className="p-1">{r.sets_won}:{r.sets_lost}</td>
              <td className="p-1 hidden sm:table-cell">{r.games_won}:{r.games_lost}</td>
              <td className="p-1 font-semibold">{r.points}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}
