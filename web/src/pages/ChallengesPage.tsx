import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import {
  acceptChallenge,
  cancelChallenge,
  type Challenge,
  declineChallenge,
  listChallenges,
  listMatches,
  reportMatch,
  confirmMatch,
  correctMatch,
  disputeMatch,
  type Match,
  unwrapError,
} from "../api"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner, Input } from "../components/ui"

function formatWhen(iso: string, lang?: string) {
  return new Date(iso).toLocaleString(lang || "ru", {
    day: "numeric",
    month: "short",
    hour: "2-digit",
    minute: "2-digit",
  })
}

export default function ChallengesPage() {
  const { t, i18n } = useTranslation()
  const { user } = useAuth()
  const [challenges, setChallenges] = useState<Challenge[]>([])
  const [matches, setMatches] = useState<Match[]>([])
  const [loading, setLoading] = useState(true)
  const [reportingFor, setReportingFor] = useState<Challenge | null>(null)
  const [correcting, setCorrecting] = useState<{ challenge: Challenge; match: Match } | null>(null)
  const [error, setError] = useState<string | null>(null)

  const refresh = async () => {
    setLoading(true)
    try {
      const [c, m] = await Promise.all([listChallenges(), listMatches()])
      setChallenges(c)
      setMatches(m)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    refresh()
  }, [])

  if (!user) return null

  const onAccept = async (id: number) => {
    try { await acceptChallenge(id); refresh() } catch (e) { setError(unwrapError(e).message) }
  }
  const onDecline = async (id: number) => {
    try { await declineChallenge(id); refresh() } catch (e) { setError(unwrapError(e).message) }
  }
  const onCancel = async (id: number) => {
    try { await cancelChallenge(id); refresh() } catch (e) { setError(unwrapError(e).message) }
  }

  // What the person looking at this is expected to do, if anything. Ordering by
  // it puts the whole to-do list on top and everything else out of the way.
  const turnOf = (c: Challenge) => {
    const m = matches.find((x) => x.challenge_id === c.id)
    if (c.status === "pending") return c.opponent.id === user.id ? "you" : "them"
    if (c.status === "accepted" && !m) return "you"
    if (m?.status === "reported") return m.reporter_id === user.id ? "them" : "you"
    if (m?.status === "disputed") return m.correctable && m.reporter_id === user.id ? "you" : "them"
    return "done"
  }

  const hint = (c: Challenge) => {
    const m = matches.find((x) => x.challenge_id === c.id)
    if (c.status === "pending") return c.opponent.id === user.id ? "challenges.your_move" : "challenges.their_move"
    if (c.status === "accepted" && !m) return "challenges.report_it"
    if (m?.status === "reported") return m.reporter_id === user.id ? "challenges.awaiting_confirm" : "challenges.confirm_it"
    return null
  }

  const order = { you: 0, them: 1, done: 2 } as const
  const sorted = [...challenges].sort((a, b) => order[turnOf(a)] - order[turnOf(b)])

  return (
    <div>
      <h1 className="text-2xl font-bold mb-4">{t("challenges.title")}</h1>

      <ErrorBanner message={error} />

      {loading ? (
        <p className="text-muted-foreground">{t("common.loading")}</p>
      ) : challenges.length === 0 ? (
        <p className="text-muted-foreground">{t("challenges.empty")}</p>
      ) : (
        <div className="space-y-3">
          {sorted.map((c) => {
            const opp = c.challenger.id === user.id ? c.opponent : c.challenger
            const isChallenger = c.challenger.id === user.id
            const myMatch = matches.find((m) => m.challenge_id === c.id)
            return (
              <Card key={c.id}>
                <div className="flex justify-between items-start gap-4">
                  <div className="flex-1">
                    <div className="flex items-center gap-3">
                      {opp.photo_url ? (
                        <img src={opp.photo_url} alt="" className="w-10 h-10 rounded-full object-cover" />
                      ) : (
                        <div className="w-10 h-10 rounded-full bg-secondary flex items-center justify-center text-sm font-bold">
                          {(opp.first_name?.[0] || "?").toUpperCase()}
                        </div>
                      )}
                      <div>
                        <Link to={`/players/${opp.id}`} className="font-medium hover:underline">
                          {opp.full_name || "—"}
                        </Link>
                        <div className="text-xs text-muted-foreground">
                          {c.sport.name} · <span className={`status-${c.status}`}>{t(`challenges.status.${c.status}`)}</span>
                          {c.open_game_id && <> · {t(isChallenger ? "challenges.by_their_posting" : "challenges.by_posting")}</>}
                        </div>
                        {hint(c) && (
                          <div className={`text-xs mt-0.5 ${turnOf(c) === "you" ? "text-primary font-medium" : "text-muted-foreground"}`}>
                            {t(hint(c) as string)}
                          </div>
                        )}
                      </div>
                    </div>
                    {(c.scheduled_for || c.location) && (
                      <p className="text-sm mt-2 flex flex-wrap gap-x-4 gap-y-1">
                        {c.scheduled_for && <span>📅 {formatWhen(c.scheduled_for, i18n.resolvedLanguage)}</span>}
                        {c.location && <span>📍 {c.location}</span>}
                      </p>
                    )}
                    {c.status === "pending" && c.expires_at && (
                      <p className="text-xs text-muted-foreground mt-1">
                        {t("challenges.expires_at", { when: formatWhen(c.expires_at, i18n.resolvedLanguage) })}
                      </p>
                    )}
                    {c.message && <p className="text-sm mt-2 text-muted-foreground">{c.message}</p>}
                    {myMatch && (
                      <MatchBlock match={myMatch} currentUserId={user.id} onCorrect={() => setCorrecting({ challenge: c, match: myMatch })} onChange={refresh} setError={setError} />
                    )}
                  </div>
                  <div className="flex flex-col gap-2">
                    {c.status === "pending" && !isChallenger && (
                      <>
                        <Button onClick={() => onAccept(c.id)}>{t("challenges.accept")}</Button>
                        <Button variant="ghost" onClick={() => onDecline(c.id)}>{t("challenges.decline")}</Button>
                      </>
                    )}
                    {(c.status === "pending" || c.status === "accepted") && isChallenger && (
                      <Button variant="ghost" onClick={() => onCancel(c.id)}>{t("challenges.cancel")}</Button>
                    )}
                    {c.status === "accepted" && !myMatch && (
                      <Button onClick={() => setReportingFor(c)}>{t("challenges.report_match")}</Button>
                    )}
                  </div>
                </div>
              </Card>
            )
          })}
        </div>
      )}

      {correcting && (
        <ReportMatchModal
          challenge={correcting.challenge}
          currentUserId={user.id}
          correcting={correcting.match}
          onClose={() => setCorrecting(null)}
          onReported={() => {
            setCorrecting(null)
            refresh()
          }}
        />
      )}
      {reportingFor && (
        <ReportMatchModal
          challenge={reportingFor}
          currentUserId={user.id}
          onClose={() => setReportingFor(null)}
          onReported={() => {
            setReportingFor(null)
            refresh()
          }}
        />
      )}
    </div>
  )
}

function MatchBlock({ match, currentUserId, onCorrect, onChange, setError }: { match: Match; currentUserId: number; onCorrect: () => void; onChange: () => void; setError: (e: string) => void }) {
  const { t } = useTranslation()
  const winner = match.winner_id === match.player1.id ? match.player1 : match.player2
  const myDelta = match.rating_deltas?.[match.player1.id === currentUserId ? "player1" : "player2"] ?? null
  // The API refuses both actions to whoever filed the result, so don't offer them.
  const canAct = match.status === "reported" && match.reporter_id !== currentUserId

  const onConfirm = async () => {
    try { await confirmMatch(match.id); onChange() } catch (e) { setError(unwrapError(e).message) }
  }
  const onDispute = async () => {
    try { await disputeMatch(match.id); onChange() } catch (e) { setError(unwrapError(e).message) }
  }

  return (
    <div className="mt-3 p-3 rounded bg-muted/40 text-sm">
      <div className="flex justify-between items-center">
        <div>
          <span className="text-muted-foreground">{t(`matches.${match.status}`)}</span> ·{" "}
          <strong>{t("matches.won_by", { name: winner.full_name || "?" })}</strong>
          {myDelta !== null && (
            <span className={`ml-2 tabular-nums font-medium ${myDelta >= 0 ? "text-green-600" : "text-red-600"}`}>
              {t("matches.your_delta", { delta: myDelta > 0 ? `+${myDelta}` : `${myDelta}` })}
            </span>
          )}
        </div>
        {match.score_data?.sets && (
          <div className="font-mono">
            {match.score_data.sets.map(([a, b], i) => (
              <span key={i} className="mx-1">{a}-{b}</span>
            ))}
          </div>
        )}
      </div>
      {match.status === "disputed" && match.correctable && match.reporter_id === currentUserId && (
        <div className="mt-2">
          <p className="text-xs text-muted-foreground mb-2">{t("matches.disputed_hint_reporter")}</p>
          <Button onClick={onCorrect}>{t("matches.correct")}</Button>
        </div>
      )}
      {match.status === "disputed" && match.reporter_id !== currentUserId && (
        <p className="mt-2 text-xs text-muted-foreground">{t("matches.disputed_hint_opponent")}</p>
      )}
      {match.status === "voided" && (
        <p className="mt-2 text-xs text-muted-foreground">{t("matches.voided_hint")}</p>
      )}
      {match.rating_outcome === "skipped_gap" && (
        <div className="mt-2 text-xs text-amber-700 dark:text-amber-500">
          {t("matches.rating_capped", { cap: match.rating_gap_cap })}
        </div>
      )}
      {canAct && (
        <div className="flex gap-2 mt-2">
          <Button onClick={onConfirm}>{t("matches.confirm")}</Button>
          <Button variant="danger" onClick={onDispute}>{t("matches.dispute")}</Button>
        </div>
      )}
    </div>
  )
}

function ReportMatchModal({ challenge, currentUserId, correcting, onClose, onReported }: { challenge: Challenge; currentUserId: number; correcting?: Match; onClose: () => void; onReported: () => void }) {
  const { t } = useTranslation()
  const [winnerId, setWinnerId] = useState<number>(correcting?.winner_id ?? currentUserId)
  const [sets, setSets] = useState<[string, string][]>(
    correcting?.score_data?.sets?.map(([a, b]) => [String(a), String(b)] as [string, string]) ?? [["6", "0"]],
  )
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)

  const addSet = () => setSets([...sets, ["", ""]])
  const removeSet = (i: number) => setSets(sets.filter((_, idx) => idx !== i))
  const updateSet = (i: number, idx: 0 | 1, v: string) => setSets(sets.map((s, j) => (j === i ? (idx === 0 ? [v, s[1]] : [s[0], v]) : s)))

  const onSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    setError(null)

    // Blank rows used to reach the API as nulls, which it now rejects; catch
    // them here so the player sees a sentence instead of a validation error.
    const filled = sets.filter(([a, b]) => a.trim() !== "" || b.trim() !== "")
    const parsed = filled.map(([a, b]) => [parseInt(a, 10), parseInt(b, 10)] as [number, number])
    if (parsed.length === 0 || !parsed.every(([a, b]) => Number.isInteger(a) && Number.isInteger(b) && a >= 0 && b >= 0)) {
      setError(t("matches.invalid_score"))
      return
    }

    setSubmitting(true)
    try {
      const score_data = { sets: parsed }
      if (correcting) await correctMatch(correcting.id, { winner_id: winnerId, score_data })
      else await reportMatch(challenge.id, { winner_id: winnerId, score_data })
      onReported()
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  const players = [challenge.challenger, challenge.opponent]

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4">
      <Card className="max-w-md w-full">
        <h2 className="text-xl font-bold mb-4">{t(correcting ? "matches.correct_title" : "matches.report_title")}</h2>
        <form onSubmit={onSubmit} className="space-y-3">
          <div>
            <span className="block text-sm font-medium mb-1.5">{t("matches.winner")}</span>
            <div className="grid grid-cols-2 gap-2">
              {players.map((p) => (
                <button
                  key={p.id}
                  type="button"
                  onClick={() => setWinnerId(p.id)}
                  className={`h-auto py-2.5 px-3 rounded-lg border text-sm text-left transition-colors ${
                    winnerId === p.id
                      ? "border-primary bg-primary/10 font-medium"
                      : "border-input hover:border-primary"
                  }`}
                >
                  <span className="block">{p.full_name || "—"}</span>
                  <span className="block text-xs text-muted-foreground mt-0.5">
                    {p.id === currentUserId ? t("matches.you") : t("matches.opponent")}
                  </span>
                </button>
              ))}
            </div>
          </div>

          <div>
            <span className="block text-sm font-medium mb-1">{t("matches.score")}</span>
            <div className="space-y-2">
              {sets.map((s, i) => (
                <div key={i} className="flex gap-2 items-center">
                  <Input className="w-20" type="number" min={0} max={20} value={s[0]} onChange={(e) => updateSet(i, 0, e.target.value)} />
                  <span>-</span>
                  <Input className="w-20" type="number" min={0} max={20} value={s[1]} onChange={(e) => updateSet(i, 1, e.target.value)} />
                  {sets.length > 1 && (
                    <button type="button" onClick={() => removeSet(i)} className="text-red-500 text-sm">×</button>
                  )}
                </div>
              ))}
              <button type="button" onClick={addSet} className="text-sm text-primary">+ set</button>
            </div>
          </div>

          <ErrorBanner message={error} />
          <div className="flex gap-2 justify-end">
            <Button variant="ghost" type="button" onClick={onClose}>{t("common.cancel")}</Button>
            <Button type="submit" disabled={submitting}>{submitting ? t("common.loading") : t("common.save")}</Button>
          </div>
        </form>
      </Card>
    </div>
  )
}
