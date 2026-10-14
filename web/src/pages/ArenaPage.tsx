import { useCallback, useEffect, useState } from "react"
import { Link, useParams } from "react-router-dom"
import { useTranslation } from "react-i18next"
import {
  type Arena,
  type ArenaGame,
  arenaCancelGame,
  arenaCheckIn,
  arenaFinish,
  arenaPause,
  arenaPausePlayer,
  arenaResult,
  arenaStart,
  getArena,
  parseSets,
  unwrapError,
} from "../api"
import { Button, Card, ErrorBanner, Input } from "../components/ui"
import { arenaWhen } from "../lib/arena"

// While an arena is on, courts change hands every few minutes; nobody should
// have to reload to learn they are on court 3.
const POLL_MS = 10_000

export default function ArenaPage() {
  const { id } = useParams()
  const { t, i18n } = useTranslation()
  const [arena, setArena] = useState<Arena | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  const load = useCallback(() => getArena(Number(id)).then(setArena).catch((e) => setError(unwrapError(e).message)), [id])
  useEffect(() => {
    load()
    const timer = setInterval(load, POLL_MS)
    return () => clearInterval(timer)
  }, [load])

  const act = async (fn: () => Promise<Arena>) => {
    setBusy(true)
    setError(null)
    try { setArena(await fn()) } catch (e) { setError(unwrapError(e).message) } finally { setBusy(false) }
  }

  if (!arena) return <div className="max-w-3xl mx-auto"><ErrorBanner message={error} /><p className="text-muted-foreground">{t("common.loading")}</p></div>
  const me = arena.me
  const open = arena.status !== "finished"

  return (
    <div className="max-w-3xl mx-auto space-y-4">
      <Link to="/league" className="text-sm text-muted-foreground hover:underline">{t("arena.back")}</Link>
      <div>
        <h1 className="text-2xl font-bold">{arena.name}</h1>
        <p className="text-sm text-muted-foreground mt-1">
          {arenaWhen(arena, i18n.resolvedLanguage)} · {arena.location}
        </p>
        <p className="text-xs mt-1 flex flex-wrap gap-x-3 items-center">
          <span className="inline-flex items-center h-5 px-2 rounded-full bg-secondary text-secondary-foreground font-medium">{t(`arena.status_${arena.status}`)}</span>
          <span className="text-muted-foreground">{t("arena.host", { name: arena.host.full_name || "—" })}</span>
          <span className="text-muted-foreground">{t("arena.players", { count: arena.players_count })}</span>
        </p>
        <p className="text-xs text-muted-foreground mt-2">{t("arena.rules")}</p>
      </div>
      <ErrorBanner message={error} />

      <Card>
        {arena.is_host ? (
          <p className="text-sm text-muted-foreground">{t("arena.host_self")}</p>
        ) : !me ? (
          open ? (
            <div className="flex flex-wrap items-center justify-between gap-3">
              <p className="text-sm">{t("arena.check_in_hint")}</p>
              <Button disabled={busy} onClick={() => act(() => arenaCheckIn(arena.id))}>{t("arena.check_in")}</Button>
            </div>
          ) : <p className="text-sm text-muted-foreground">{t("arena.status_finished")}</p>
        ) : (
          <div className="space-y-2">
            {me.final_place ? (
              <p className="text-lg font-bold">🏆 {t("arena.final_place", { place: me.final_place, players: arena.players_count })}</p>
            ) : me.state === "playing" && me.court ? (
              <p className="text-lg font-bold text-primary">{t("arena.playing", { court: me.court, name: me.opponent?.full_name || "—" })}</p>
            ) : me.state === "paused" ? (
              <p className="text-sm">{t("arena.paused")}</p>
            ) : open ? (
              <p className="text-sm">{t("arena.waiting")}</p>
            ) : null}
            <p className="text-sm font-medium">{t("arena.you", { points: me.points, wins: me.wins, losses: me.losses })}</p>
            {me.on_fire && open && <p className="text-sm text-amber-700 dark:text-amber-400">{t("arena.on_fire")}</p>}
            {open && (
              me.state === "paused" ? (
                <Button disabled={busy} onClick={() => act(() => arenaPause(arena.id, false))}>{t("arena.resume")}</Button>
              ) : (
                <Button variant="ghost" disabled={busy} onClick={() => act(() => arenaPause(arena.id, true))}>{t("arena.pause")}</Button>
              )
            )}
          </div>
        )}
      </Card>

      {arena.is_host && open && (
        <Card className="border border-primary/30">
          <p className="text-sm">{t("arena.host_panel")}</p>
          <div className="mt-3 flex flex-wrap gap-2">
            {arena.status === "scheduled" && (
              <>
                <Button disabled={busy} onClick={() => act(() => arenaStart(arena.id))}>{t("arena.start")}</Button>
                <Button variant="ghost" disabled={busy} onClick={() => { if (confirm(t("arena.cancel_arena_confirm"))) act(() => arenaFinish(arena.id)) }}>
                  {t("arena.cancel_arena")}
                </Button>
              </>
            )}
            {arena.status === "running" && (
              <Button variant="danger" disabled={busy} onClick={() => { if (confirm(t("arena.finish_confirm"))) act(() => arenaFinish(arena.id)) }}>
                {t("arena.finish")}
              </Button>
            )}
          </div>
        </Card>
      )}

      {arena.status === "running" && arena.courts && (
        <section>
          <h2 className="text-lg font-bold mb-2">{t("arena.courts")}</h2>
          <div className="grid sm:grid-cols-2 gap-3">
            {arena.courts.map((c) => (
              <Card key={c.number}>
                <h3 className="font-semibold">{t("arena.court", { number: c.number })}</h3>
                {c.game ? (
                  <>
                    <p className="text-sm mt-1">{c.game.player1.full_name} — {c.game.player2.full_name}</p>
                    {arena.is_host && <ScoreForm key={c.game.id} arenaId={arena.id} game={c.game} busy={busy} act={act} setError={setError} />}
                  </>
                ) : (
                  <p className="text-sm text-muted-foreground mt-1">{t(c.taken ? "arena.court_taken" : "arena.court_free")}</p>
                )}
              </Card>
            ))}
          </div>
        </section>
      )}

      {arena.standings && arena.standings.length > 0 && (
        <section>
          <h2 className="text-lg font-bold mb-2">{t("arena.table")}</h2>
          <Card>
            <table className="w-full text-sm tabular-nums">
              <thead>
                <tr className="text-xs text-muted-foreground text-right">
                  <th className="p-1 text-left">#</th>
                  <th className="p-1 text-left">{t("arena.col_player")}</th>
                  <th className="p-1">{t("arena.col_record")}</th>
                  <th className="p-1">{t("arena.col_points")}</th>
                  {arena.is_host && open && <th className="p-1" />}
                </tr>
              </thead>
              <tbody>
                {arena.standings.map((r) => (
                  <tr key={r.user.id} className="border-t border-border text-right">
                    <td className="p-1 text-left text-muted-foreground">{r.place}</td>
                    <td className="p-1 text-left">
                      <Link to={`/players/${r.user.id}`} className="hover:underline">{r.user.full_name || "—"}</Link>
                      {r.on_fire && open && " 🔥"}
                      {open && <span className="block text-xs text-muted-foreground">{t(`arena.state_${r.state}`)}</span>}
                    </td>
                    <td className="p-1">{r.wins}–{r.losses}</td>
                    <td className="p-1 font-semibold">{r.points}</td>
                    {arena.is_host && open && (
                      <td className="p-1">
                        <button
                          className="text-xs text-primary hover:underline disabled:opacity-50"
                          disabled={busy}
                          onClick={() => act(() => arenaPausePlayer(arena.id, r.user.id, r.state !== "paused"))}
                        >
                          {r.state === "paused" ? t("arena.resume") : t("arena.pause_player")}
                        </button>
                      </td>
                    )}
                  </tr>
                ))}
              </tbody>
            </table>
          </Card>
        </section>
      )}

      {arena.recent && arena.recent.length > 0 && (
        <section>
          <h2 className="text-lg font-bold mb-2">{t("arena.recent")}</h2>
          <Card>
            <ul className="text-sm divide-y divide-border">
              {arena.recent.map((g) => {
                const p1won = g.winner_id === g.player1.id
                const [w, l] = p1won ? [g.player1, g.player2] : [g.player2, g.player1]
                const score = (g.sets ?? []).map(([a, b]) => (p1won ? `${a}:${b}` : `${b}:${a}`)).join(" ")
                return (
                  <li key={g.id} className="py-1.5 flex justify-between gap-3">
                    <span><span className="font-medium">{w.full_name}</span> — {l.full_name}</span>
                    <span className="tabular-nums text-muted-foreground">{score}</span>
                  </li>
                )
              })}
            </ul>
          </Card>
        </section>
      )}
    </div>
  )
}

function ScoreForm({ arenaId, game, busy, act, setError }: {
  arenaId: number
  game: ArenaGame
  busy: boolean
  act: (fn: () => Promise<Arena>) => void
  setError: (e: string | null) => void
}) {
  const { t } = useTranslation()
  const [text, setText] = useState("")
  const submit = () => {
    const sets = parseSets(text)
    if (!sets) return setError(t("arena.bad_score"))
    act(() => arenaResult(arenaId, game.id, sets))
  }
  return (
    <div className="mt-2 space-y-2">
      <p className="text-xs text-muted-foreground">{t("arena.score_order", { name: game.player1.full_name || "—" })}</p>
      <div className="flex gap-2">
        <Input value={text} onChange={(e) => setText(e.target.value)} placeholder="6:4" aria-label={t("arena.record")} className="w-28" />
        <Button disabled={busy || !text.trim()} onClick={submit}>{t("arena.record")}</Button>
      </div>
      <div className="flex flex-wrap gap-x-3">
        {[game.player1, game.player2].map((p) => (
          <button
            key={p.id}
            className="text-xs text-muted-foreground hover:underline disabled:opacity-50"
            disabled={busy}
            onClick={() => { if (confirm(t("arena.absent_confirm", { name: p.full_name || "—" }))) act(() => arenaCancelGame(arenaId, game.id, p.id)) }}
          >
            {t("arena.absent", { name: p.full_name || "—" })}
          </button>
        ))}
      </div>
    </div>
  )
}
