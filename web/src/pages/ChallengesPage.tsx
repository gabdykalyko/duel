import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import {
  sendMatchFeedback,
  shareMatch,
  attendChallenge,
  reportNoShow,
  scheduleChallenge,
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
import WhenPicker from "../components/WhenPicker"
import ShareButtons from "../components/ShareButtons"
import { combineWhen } from "../lib/when"
import { CalendarDays, MapPin, X } from "lucide-react"
import Avatar from "../components/Avatar"
import { fmtDelta } from "../lib/ntrp"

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

  // "Now" as of the last load, so a render stays pure and the buttons that
  // depend on the game's time agree with the data they were drawn from.
  const [now, setNow] = useState(() => Date.now())
  const [scheduling, setScheduling] = useState<number | null>(null)

  const refresh = async () => {
    setLoading(true)
    try {
      const [c, m] = await Promise.all([listChallenges(), listMatches()])
      setChallenges(c)
      setMatches(m)
      setNow(Date.now())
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
  // On a ladder, saying no gives the place up — say so before.
  const onDecline = async (c: Challenge) => {
    if (c.ladder && !confirm(t("challenges.ladder_decline_confirm"))) return
    try { await declineChallenge(c.id); refresh() } catch (e) { setError(unwrapError(e).message) }
  }
  // Inside the last day a cancellation counts against your turn-up; say so
  // before, not after.
  const onCancel = async (c: Challenge) => {
    const late = c.status === "accepted" && c.scheduled_for &&
      new Date(c.scheduled_for).getTime() - now < 24 * 3600 * 1000
    if (late && !confirm(t("challenges.cancel_late_confirm"))) return
    if (c.ladder && c.status === "accepted" && c.opponent.id === user.id && !confirm(t("challenges.ladder_decline_confirm"))) return
    try { await cancelChallenge(c.id); refresh() } catch (e) { setError(unwrapError(e).message) }
  }
  const onAttend = async (id: number) => {
    try { await attendChallenge(id); refresh() } catch (e) { setError(unwrapError(e).message) }
  }
  const onNoShow = async (id: number) => {
    if (!confirm(t("challenges.no_show_confirm"))) return
    try { await reportNoShow(id); refresh() } catch (e) { setError(unwrapError(e).message) }
  }

  const isAhead = (c: Challenge) => !!c.scheduled_for && new Date(c.scheduled_for).getTime() > now
  const myRole = (c: Challenge) => (c.challenger.id === user.id ? "challenger" : "opponent")
  const theirRole = (c: Challenge) => (c.challenger.id === user.id ? "opponent" : "challenger")
  const canReportNoShow = (c: Challenge) =>
    c.status === "accepted" && !!c.scheduled_for && !isAhead(c) &&
    !!c.no_show_until && new Date(c.no_show_until).getTime() > now &&
    !matches.some((m) => m.challenge_id === c.id)

  // What the person looking at this is expected to do, if anything. Ordering by
  // it puts the whole to-do list on top and everything else out of the way.
  const turnOf = (c: Challenge) => {
    const m = matches.find((x) => x.challenge_id === c.id)
    if (c.status === "pending") return c.opponent.id === user.id ? "you" : "them"
    if (c.status === "accepted" && !m && isAhead(c)) return c.confirmed[myRole(c)] ? "them" : "you"
    if (c.status === "accepted" && !m) return "you"
    if (m?.status === "reported") return m.reporter_id === user.id ? "them" : "you"
    if (m?.status === "disputed") return m.correctable && m.reporter_id === user.id ? "you" : "them"
    return "done"
  }

  const hint = (c: Challenge) => {
    const m = matches.find((x) => x.challenge_id === c.id)
    if (c.status === "pending") return c.opponent.id === user.id ? "challenges.your_move" : "challenges.their_move"
    if (c.status === "accepted" && !m && isAhead(c)) return c.confirmed[myRole(c)] ? "challenges.game_ahead" : "challenges.confirm_attendance"
    if (c.status === "accepted" && !m && c.league && !c.scheduled_for) return "challenges.agree_time"
    if (c.status === "accepted" && !m) return "challenges.report_it"
    if (m?.status === "reported") return m.reporter_id === user.id ? "challenges.awaiting_confirm" : "challenges.confirm_it"
    return null
  }

  const order = { you: 0, them: 1, done: 2 } as const
  const sorted = [...challenges].sort((a, b) => order[turnOf(a)] - order[turnOf(b)])

  return (
    <div>
      <h1 className="heading text-[26px] mb-4">{t("sections.games")}</h1>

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
                {/* Side by side on a computer; on a phone the actions go under
                    the card, the main one first and widest. */}
                <div className="flex flex-col sm:flex-row justify-between items-stretch sm:items-start gap-4">
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-3">
                      <Avatar user={opp} size={44} />
                      <div className="min-w-0">
                        {opp.deleted ? (
                          <span className="font-medium text-muted-foreground">{opp.full_name}</span>
                        ) : (
                          <Link to={`/players/${opp.id}`} className="font-semibold hover:underline break-words">
                            {opp.full_name || "—"}
                          </Link>
                        )}
                        <div className="text-xs text-muted-foreground">
                          {c.sport.name} · <span className={`status-${c.status}`}>{t(`challenges.status.${c.status}`)}</span>
                          {c.open_game_id && <> · {t(isChallenger ? "challenges.by_their_posting" : "challenges.by_posting")}</>}
                          {c.league && <> · <Link to="/league" className="hover:underline">{t("challenges.league_tag", { division: c.league.division_name })}</Link></>}
                          {!c.rated && <> · {t("rated.friendly_tag")}</>}
                          {c.ladder && <> · <Link to="/league" className="hover:underline">{t("challenges.ladder_tag", { name: c.ladder.name })}</Link></>}
                        </div>
                        {hint(c) && (
                          <div className={`text-xs mt-0.5 ${turnOf(c) === "you" ? "text-hot-text font-semibold" : "text-muted-foreground"}`}>
                            {t(hint(c) as string)}
                          </div>
                        )}
                      </div>
                    </div>
                    {(c.scheduled_for || c.location) && (
                      <p className="text-sm mt-2 flex flex-wrap gap-x-4 gap-y-1">
                        {c.scheduled_for && <span><CalendarDays className="inline size-[1em] -mt-0.5 mr-1" aria-hidden="true" />{formatWhen(c.scheduled_for, i18n.resolvedLanguage)}</span>}
                        {c.location && <span><MapPin className="inline size-[1em] -mt-0.5 mr-1" aria-hidden="true" />{c.location}</span>}
                      </p>
                    )}
                    {c.status === "pending" && c.expires_at && (
                      <p className="text-xs text-muted-foreground mt-1">
                        {t("challenges.expires_at", { when: formatWhen(c.expires_at, i18n.resolvedLanguage) })}
                        {c.ladder && !isChallenger && <span className="block text-hot-text">{t("challenges.ladder_pending_hint")}</span>}
                      </p>
                    )}
                    {c.message && <p className="text-sm mt-2 text-muted-foreground">{c.message}</p>}
                    {c.status === "accepted" && isAhead(c) && (c.confirmed.challenger || c.confirmed.opponent) && (
                      <p className="text-xs mt-2 flex flex-wrap gap-x-3 text-win font-medium">
                        {c.confirmed[myRole(c)] && <span>✓ {t("challenges.you_confirmed")}</span>}
                        {c.confirmed[theirRole(c)] && <span>✓ {t("challenges.they_confirmed")}</span>}
                      </p>
                    )}
                    {c.status === "no_show" && (
                      <p className="text-xs mt-2 text-muted-foreground">
                        {t(c.no_show_user_id === user.id ? "challenges.no_show_you" : "challenges.no_show_them")}
                      </p>
                    )}
                    {c.status === "cancelled" && c.cancelled_late && c.cancelled_by_id === user.id && (
                      <p className="text-xs mt-2 text-muted-foreground">{t("challenges.cancelled_late_you")}</p>
                    )}
                    {scheduling === c.id && (
                      <ScheduleForm challenge={c} onDone={() => { setScheduling(null); refresh() }} onCancel={() => setScheduling(null)} />
                    )}
                    {myMatch && (
                      <MatchBlock match={myMatch} currentUserId={user.id} onCorrect={() => setCorrecting({ challenge: c, match: myMatch })} onChange={refresh} setError={setError} />
                    )}
                  </div>
                  <div className="flex flex-wrap gap-2 empty:hidden sm:flex-col sm:w-48 *:flex-1 sm:*:flex-none *:min-w-[9rem] sm:*:min-w-0 *:whitespace-normal *:h-auto *:min-h-10 *:py-2">
                    {c.status === "pending" && !isChallenger && (
                      <>
                        <Button onClick={() => onAccept(c.id)}>{t("challenges.accept")}</Button>
                        <Button variant="ghost" onClick={() => onDecline(c)}>{t("challenges.decline")}</Button>
                      </>
                    )}
                    {c.status === "accepted" && isAhead(c) && !c.confirmed[myRole(c)] && (
                      <Button onClick={() => onAttend(c.id)}>{t("challenges.attend")}</Button>
                    )}
                    {c.status === "accepted" && !myMatch && (
                      <Button variant={isAhead(c) ? "ghost" : "primary"} onClick={() => setReportingFor(c)}>{t("challenges.report_match")}</Button>
                    )}
                    {c.status === "accepted" && !myMatch && (!c.scheduled_for || isAhead(c)) && scheduling !== c.id && (
                      <Button variant="ghost" onClick={() => setScheduling(c.id)}>
                        {t(c.scheduled_for ? "challenges.reschedule" : "challenges.schedule")}
                      </Button>
                    )}
                    {canReportNoShow(c) && (
                      <Button variant="ghost" onClick={() => onNoShow(c.id)}>{t("challenges.no_show")}</Button>
                    )}
                    {((c.status === "pending" && isChallenger) || (c.status === "accepted" && !myMatch)) && (
                      <Button variant="ghost" onClick={() => onCancel(c)}>{t("challenges.cancel")}</Button>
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

// Setting or moving the time of an agreed game — how a league pairing, which
// starts with none, gets one. Both are asked to confirm again afterwards.
function ScheduleForm({ challenge, onDone, onCancel }: { challenge: Challenge; onDone: () => void; onCancel: () => void }) {
  const { t } = useTranslation()
  const initial = challenge.scheduled_for ? new Date(challenge.scheduled_for) : undefined
  const [date, setDate] = useState<Date | undefined>(initial)
  const [time, setTime] = useState(
    initial ? `${String(initial.getHours()).padStart(2, "0")}:${String(initial.getMinutes()).padStart(2, "0")}` : "",
  )
  const [location, setLocation] = useState(challenge.location ?? "")
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  const save = async () => {
    const at = combineWhen(date, time)
    if (!at) { setError(t("challenges.schedule_pick")); return }
    setBusy(true)
    setError(null)
    try {
      await scheduleChallenge(challenge.id, { scheduled_for: at, location: location.trim() || null })
      onDone()
    } catch (e) {
      setError(unwrapError(e).message)
      setBusy(false)
    }
  }

  return (
    <div className="mt-3 p-3 rounded bg-muted/40 space-y-2">
      <WhenPicker date={date} onDateChange={setDate} time={time} onTimeChange={setTime} />
      <Input value={location} onChange={(e) => setLocation(e.target.value)} placeholder={t("challenges.location_placeholder")} maxLength={200} />
      <ErrorBanner message={error} />
      <div className="flex gap-2 justify-end">
        <Button variant="ghost" type="button" onClick={onCancel}>{t("common.cancel")}</Button>
        <Button type="button" disabled={busy} onClick={save}>{busy ? t("common.loading") : t("challenges.schedule_save")}</Button>
      </div>
    </div>
  )
}

// Hinge's "We met": private, and a no keeps that player's postings out of your
// feed. Not a rating of the person — nobody else ever sees the answer.
function PlayAgain({ match, onError }: { match: Match; onError: (e: string) => void }) {
  const { t } = useTranslation()
  const [answer, setAnswer] = useState<boolean | null>(match.my_feedback ?? null)
  const [editing, setEditing] = useState(false)

  const send = async (again: boolean) => {
    try {
      setAnswer((await sendMatchFeedback(match.id, again)).my_feedback ?? again)
      setEditing(false)
    } catch (e) {
      onError(unwrapError(e).message)
    }
  }

  if (answer !== null && !editing) {
    return (
      <p className="mt-3 text-xs text-muted-foreground">
        {t(answer ? "matches.again_thanks_yes" : "matches.again_thanks_no")}{" "}
        <button type="button" className="underline" onClick={() => setEditing(true)}>{t("matches.again_change")}</button>
      </p>
    )
  }
  return (
    <div className="mt-3 flex flex-wrap items-center gap-2 text-sm">
      <span>{t("matches.again_question")}</span>
      <Button variant="ghost" onClick={() => send(true)}>{t("matches.again_yes")}</Button>
      <Button variant="ghost" onClick={() => send(false)}>{t("matches.again_no")}</Button>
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
            <span className={`ml-2 tabular-nums font-medium ${myDelta >= 0 ? "text-win" : "text-loss"}`}>
              {t("matches.your_delta", { delta: fmtDelta(myDelta) })}
            </span>
          )}
        </div>
        {match.score_data?.sets && (
          <div className="num font-bold">
            {/* From the winner's side, so it reads with "Победа: …" next to it. */}
            {match.score_data.sets.map(([a, b]) => (match.winner_id === match.player1.id ? [a, b] : [b, a])).map(([a, b], i) => (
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
      {match.rating_outcome === "friendly" && (
        <div className="mt-2 text-xs text-muted-foreground">{t("rated.match_friendly")}</div>
      )}
      {match.rating_outcome === "skipped_gap" && (
        <div className="mt-2 text-xs text-hot-text">
          {t("matches.rating_capped", { cap: match.rating_gap_cap })}
        </div>
      )}
      {canAct && (
        <div className="flex gap-2 mt-2">
          <Button onClick={onConfirm}>{t("matches.confirm")}</Button>
          <Button variant="danger" onClick={onDispute}>{t("matches.dispute")}</Button>
        </div>
      )}
      {/* A confirmed result, to the chats where the players already are. */}
      {match.status === "confirmed" && <ShareButtons load={() => shareMatch(match.id)} onError={setError} />}
      {match.status === "confirmed" && <PlayAgain match={match} onError={setError} />}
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
                  <span aria-hidden="true">:</span>
                  <Input className="w-20" type="number" min={0} max={20} value={s[1]} onChange={(e) => updateSet(i, 1, e.target.value)} />
                  {sets.length > 1 && (
                    <button type="button" onClick={() => removeSet(i)} aria-label={t("matches.remove_set")} className="p-2 rounded-lg text-muted-foreground hover:text-foreground hover:bg-secondary"><X className="size-4" aria-hidden="true" /></button>
                  )}
                </div>
              ))}
              <button type="button" onClick={addSet} className="text-sm font-semibold text-hot-text">+ {t("matches.add_set")}</button>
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
