import { useEffect, useState } from "react"
import { Link, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import {
  challengeOnLadder,
  joinLadder,
  type Ladder,
  type LadderRung,
  leaveLadder,
  listLadders,
  setLadderAway,
  unwrapError,
} from "../api"
import { Button, Card, ErrorBanner } from "./ui"
import { fmtRating } from "../lib/ntrp"

const AWAY_DAYS = [7, 14, 30]

// Club ladders, on the league page: the other standing competition, without
// seasons. The rules are the API's (Ladder#refusal); this only shows them.
// `bare`: inside the rating's «Лестница» chip, which already says what this is.
export default function Ladders({ bare = false }: { bare?: boolean }) {
  const { t } = useTranslation()
  const [ladders, setLadders] = useState<Ladder[] | null>(null)
  const [error, setError] = useState<string | null>(null)

  const refresh = () => listLadders().then(setLadders).catch((e) => setError(unwrapError(e).message))
  useEffect(() => {
    listLadders().then(setLadders).catch((e) => setError(unwrapError(e).message))
  }, [])

  return (
    <section className={bare ? "" : "mt-8"}>
      {!bare && <h2 className="heading text-xl">{t("ladder.title")}</h2>}
      <ErrorBanner message={error} />
      {ladders === null ? (
        <p className="text-muted-foreground mt-2">{t("common.loading")}</p>
      ) : ladders.length === 0 ? (
        <Card className="mt-3"><p className="text-muted-foreground">{t("ladder.empty")}</p></Card>
      ) : (
        <div className="space-y-4 mt-3">
          {ladders.map((l) => <LadderCard key={l.id} ladder={l} onChange={refresh} setError={setError} />)}
        </div>
      )}
    </section>
  )
}

function LadderCard({ ladder, onChange, setError }: {
  ladder: Ladder
  onChange: () => void
  setError: (e: string | null) => void
}) {
  const { t, i18n } = useTranslation()
  const navigate = useNavigate()
  const [busy, setBusy] = useState(false)
  const [days, setDays] = useState(14)
  const me = ladder.me

  const act = async (fn: () => Promise<unknown>, after?: () => void) => {
    setBusy(true)
    setError(null)
    try { await fn(); if (after) after(); else onChange() } catch (e) { setError(unwrapError(e).message) } finally { setBusy(false) }
  }

  const challenge = (rung: LadderRung) => {
    if (!confirm(t("ladder.challenge_confirm", { name: rung.user.full_name || "—" }))) return
    act(() => challengeOnLadder(ladder.id, rung.user.id), () => navigate("/challenges"))
  }

  return (
    <Card>
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h3 className="text-lg font-bold">{ladder.name}</h3>
          <p className="text-sm text-muted-foreground">{ladder.city} · {t("ladder.players", { count: ladder.players_count })}</p>
        </div>
        {me ? (
          <Button variant="ghost" disabled={busy} onClick={() => { if (confirm(t("ladder.leave_confirm"))) act(() => leaveLadder(ladder.id)) }}>
            {t("ladder.leave")}
          </Button>
        ) : (
          <Button disabled={busy} onClick={() => act(() => joinLadder(ladder.id))}>{t("ladder.join")}</Button>
        )}
      </div>
      <p className="text-xs text-muted-foreground mt-2">{t("ladder.lead", { reach: ladder.reach })}</p>

      {me && (
        <div className="mt-3 text-sm space-y-1">
          <p className="font-medium">{t("ladder.you_are_at", { position: me.position })}</p>
          {me.open_challenge_id && (
            <p>{t("ladder.open_challenge")} <Link to="/challenges" className="text-hot-text hover:underline">{t("ladder.open_challenge_link")}</Link></p>
          )}
          {me.away_until ? (
            <p className="flex flex-wrap items-center gap-2">
              <span>{t("ladder.away_until", { date: new Date(me.away_until).toLocaleDateString(i18n.resolvedLanguage, { day: "numeric", month: "long" }) })}</span>
              <Button variant="ghost" disabled={busy} onClick={() => act(() => setLadderAway(ladder.id, 0))}>{t("ladder.come_back")}</Button>
            </p>
          ) : !me.open_challenge_id && (
            <p className="flex flex-wrap items-center gap-2">
              <Button variant="ghost" disabled={busy} onClick={() => act(() => setLadderAway(ladder.id, days))}>{t("ladder.go_away")}</Button>
              <select
                className="h-8 rounded-md border border-border bg-background px-2 text-sm"
                value={days}
                onChange={(e) => setDays(Number(e.target.value))}
                aria-label={t("ladder.go_away")}
              >
                {AWAY_DAYS.map((d) => <option key={d} value={d}>{t("ladder.days", { count: d })}</option>)}
              </select>
            </p>
          )}
        </div>
      )}

      <ol className="mt-4 divide-y divide-border">
        {ladder.rungs.map((r) => (
          <li key={r.user.id} className={`flex items-center gap-3 py-2 ${me && r.position === me.position ? "bg-secondary/60 -mx-2 px-2 rounded-md font-medium" : ""}`}>
            <span className="w-7 text-right num font-bold text-muted-foreground">{r.position}</span>
            <span className="flex-1 min-w-0">
              {r.user.deleted ? (
                <span className="text-muted-foreground">{r.user.full_name}</span>
              ) : (
                <Link to={`/players/${r.user.id}`} className="hover:underline truncate">{r.user.full_name || "—"}</Link>
              )}
              <span className="block text-xs text-muted-foreground">
                {r.score != null ? fmtRating(r.score) : t("ladder.calibrating")}
                {r.away_until && <> · {t("ladder.away_badge")}</>}
                {r.busy && <> · {t("ladder.busy_badge")}</>}
              </span>
            </span>
            {r.can_challenge && <Button disabled={busy} onClick={() => challenge(r)}>{t("ladder.challenge")}</Button>}
          </li>
        ))}
      </ol>
    </Card>
  )
}
