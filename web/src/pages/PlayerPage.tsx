import { useEffect, useMemo, useState } from "react"
import type { FormEvent } from "react"
import { Link, useNavigate, useParams } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { blockUser, createChallenge, getPlayer, listBlocks, listCourts, listReports, listSports, openConversation, REPORT_REASONS, reportUser, type Court, type PlayerListItem, type ReportReason, type Sport, unblockUser, unwrapError } from "../api"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner, Input, Textarea } from "../components/ui"
import { RadioGroup, RadioGroupItem } from "@/components/ui/radio-group"
import WhenPicker from "../components/WhenPicker"
import CourtRegularBadge from "../components/CourtRegularBadge"
import RatedToggle from "../components/RatedToggle"
import { combineWhen } from "../lib/when"
import { MoreHorizontal, Scale, Swords } from "lucide-react"
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover"
import Avatar from "../components/Avatar"
import { fmtRating } from "../lib/ntrp"

export default function PlayerPage() {
  const { id } = useParams()
  const { t } = useTranslation()
  const { user } = useAuth()
  const navigate = useNavigate()
  const [sports, setSports] = useState<Sport[]>([])
  const [courts, setCourts] = useState<Court[]>([])
  const [player, setPlayer] = useState<PlayerListItem | null>(null)
  const [activeSport] = useState<string>("tennis")
  const [showChallenge, setShowChallenge] = useState(false)
  const [message, setMessage] = useState("")
  const [rated, setRated] = useState(true)
  const [date, setDate] = useState<Date | undefined>(undefined)
  const [time, setTime] = useState<string>("")
  const [location, setLocation] = useState("")
  const [notFound, setNotFound] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [success, setSuccess] = useState(false)
  const [submitting, setSubmitting] = useState(false)
  const [isBlocked, setIsBlocked] = useState(false)
  const [showReport, setShowReport] = useState(false)
  const [reported, setReported] = useState(false)
  const [reportReason, setReportReason] = useState<ReportReason | "">("")
  const [reportDetails, setReportDetails] = useState("")
  const [reportAndBlock, setReportAndBlock] = useState(true)
  const [reportError, setReportError] = useState<string | null>(null)
  const [reportSubmitting, setReportSubmitting] = useState(false)
  const [reportSent, setReportSent] = useState(false)

  useEffect(() => {
    listSports().then(setSports)
    // A court we have not listed must never make a challenge unsendable, so the
    // field stays free text and this only offers what we know.
    listCourts().then(setCourts).catch(() => setCourts([]))
  }, [])

  useEffect(() => {
    if (!user) return
    listBlocks().then((bs) => setIsBlocked(bs.some((b) => b.id === Number(id))))
    // An open report is one per pair, so a second attempt would only earn a
    // rejection — say so before the form is filled in rather than after.
    listReports()
      .then((rs) => setReported(rs.some((r) => r.reported.id === Number(id) && r.status === "open")))
      .catch(() => setReported(false))
  }, [user, id])

  useEffect(() => {
    getPlayer(Number(id), activeSport)
      .then((p) => {
        setPlayer(p)
        setNotFound(false)
      })
      .catch(() => {
        setPlayer(null)
        setNotFound(true)
      })
  }, [id, activeSport])

  // Both halves are optional: a challenge with no time on it is a real one,
  // and gets settled in chat.
  const scheduledFor = useMemo(() => combineWhen(date, time), [date, time])

  const toggleBlock = async () => {
    if (!player) return
    if (!isBlocked && !confirm(t("block.confirm"))) return
    try {
      if (isBlocked) {
        await unblockUser(player.user.id)
        setIsBlocked(false)
      } else {
        await blockUser(player.user.id)
        setIsBlocked(true)
      }
    } catch (err) {
      setError(unwrapError(err).message)
    }
  }

  const onSendChallenge = async (e: FormEvent) => {
    e.preventDefault()
    if (!player) return
    setSubmitting(true)
    setError(null)
    try {
      const sport = sports.find((s) => s.slug === activeSport)
      if (!sport) return
      await createChallenge({
        opponent_id: player.user.id,
        sport_id: sport.id,
        scheduled_for: scheduledFor,
        location: location || null,
        message: message || null,
        rated,
      })
      setSuccess(true)
      setShowChallenge(false)
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  const onSendReport = async (e: FormEvent) => {
    e.preventDefault()
    if (!player || !reportReason) return
    setReportSubmitting(true)
    setReportError(null)
    try {
      const { blocked } = await reportUser({
        user_id: player.user.id,
        reason: reportReason,
        details: reportDetails || null,
        block: reportAndBlock,
      })
      if (blocked) setIsBlocked(true)
      setReported(true)
      setReportSent(true)
      setShowReport(false)
    } catch (err) {
      setReportError(unwrapError(err).message)
    } finally {
      setReportSubmitting(false)
    }
  }

  if (notFound) {
    return (
      <Card>
        <p className="font-medium">{t("players.not_found")}</p>
        <p className="text-sm text-muted-foreground mt-1">{t("players.not_found_hint")}</p>
        <Link to="/" className="inline-block mt-3 text-hot-text hover:underline">{t("players.back_to_leaderboard")}</Link>
      </Card>
    )
  }

  if (!player) {
    return <p className="text-muted-foreground">{t("common.loading")}</p>
  }

  const isMe = user?.id === player.user.id

  return (
    <div className="max-w-2xl mx-auto space-y-4">
      <Card className="p-5">
        {/* One column at every width: the actions under the facts, full
            width, so nothing pushes the card past a phone's edge. */}
        <div className="flex items-center gap-4">
          <span className="rounded-full p-1 shrink-0" style={{ background: `conic-gradient(var(--duel-ball) 0 ${player.reliability}%, var(--duel-line) ${player.reliability}% 100%)` }} title={t("players.reliability_hint")}>
            <Avatar user={player.user} size={80} className="border-4 border-card" />
          </span>
          <div className="min-w-0 flex-1">
            <h1 className="text-[22px] font-bold leading-tight break-words">{player.user.full_name || "—"}</h1>
            {player.user.city && <p className="text-muted-foreground text-sm mt-0.5">{player.user.city}{player.user.district && `, ${player.user.district}`}</p>}
            <div className="mt-2 flex flex-wrap gap-1.5">
              {player.level && (
                <span className="inline-flex items-center gap-1.5 rounded-full border border-border bg-secondary px-2.5 py-1 text-xs font-semibold">
                  <span className="size-2 rounded-full bg-ball" aria-hidden="true" />
                  {t("levels.ntrp", { level: player.level })}
                </span>
              )}
              {!isMe && player.even_match && (
                <span className="inline-flex items-center gap-1 rounded-full bg-ball-soft text-win px-2.5 py-1 text-xs font-bold" title={t("players.even_match_hint")}>
                  <Scale className="size-3.5" aria-hidden="true" />{t("players.even_match")}
                </span>
              )}
            </div>
          </div>
        </div>

        <div className="mt-5 flex items-end gap-4 flex-wrap">
          {player.provisional ? (
            <span className="heading text-2xl text-muted-foreground">{t("rating.calibrating")}</span>
          ) : (
            <span className="num font-extrabold text-[56px] leading-none tracking-tight">{fmtRating(player.score)}</span>
          )}
          <div className="pb-1 text-sm text-muted-foreground">
            {player.rank !== null && <span className="num font-bold text-foreground mr-2">#{player.rank}</span>}
            {t("leaderboard.matches_count", { count: player.matches_played })}
          </div>
        </div>
        {player.provisional && (
          <p className="text-xs text-muted-foreground mt-1">
            {t("rating.calibrating_hint", { count: player.matches_to_calibrate })}
          </p>
        )}
        <PlayerFacts player={player} isMe={isMe} />
        {player.user.phone && (
          <p className="text-sm mt-2">
            <span className="text-muted-foreground">{t("players.phone")}: </span>
            <a href={`tel:${player.user.phone}`} className="text-hot-text hover:underline tabular-nums">
              {player.user.phone}
            </a>
          </p>
        )}
        {player.user.bio && (
          <p className="text-sm text-muted-foreground mt-3 leading-relaxed whitespace-pre-line break-words">{player.user.bio}</p>
        )}

        {user && !isMe && (
          <div className="mt-5 flex gap-2">
            {!isBlocked ? (
              <>
                <Button className="flex-1 h-11 text-[15px] font-bold" onClick={() => setShowChallenge(!showChallenge)}>
                  <Swords className="size-4" aria-hidden="true" />
                  {t("challenges.propose_challenge")}
                </Button>
                <Button
                  variant="ghost"
                  className="h-11 px-5"
                  onClick={async () => {
                    try {
                      const c = await openConversation(player.user.id)
                      navigate(`/chat/${c.id}`)
                    } catch (err) {
                      setError(unwrapError(err).message)
                    }
                  }}
                >
                  {t("chat.message_button")}
                </Button>
              </>
            ) : (
              // Unblocking, once blocked, is the one thing left to do.
              <Button variant="ghost" className="flex-1 h-11" onClick={() => toggleBlock()}>{t("block.unblock")}</Button>
            )}
            {/* Blocking and reporting are rare and drastic: behind «···»,
                not a link the size of "Challenge" beside it. */}
            <Popover>
              <PopoverTrigger asChild>
                <Button variant="ghost" className="h-11 w-11 px-0" aria-label={t("board.more")}>
                  <MoreHorizontal className="size-5" aria-hidden="true" />
                </Button>
              </PopoverTrigger>
              <PopoverContent align="end" className="w-56 p-1">
                {!isBlocked && (
                  <button type="button" className="w-full text-left rounded-lg px-3 py-2 text-sm text-destructive hover:bg-secondary" onClick={() => toggleBlock()}>
                    {t("block.block")}
                  </button>
                )}
                {reported ? (
                  <p className="px-3 py-2 text-sm text-muted-foreground">{t("report.already")}</p>
                ) : (
                  <button type="button" className="w-full text-left rounded-lg px-3 py-2 text-sm hover:bg-secondary" onClick={() => setShowReport(!showReport)}>
                    {t("report.report")}
                  </button>
                )}
              </PopoverContent>
            </Popover>
          </div>
        )}

        {showChallenge && user && !isMe && (
          <form onSubmit={onSendChallenge} className="mt-4 space-y-3 border-t border-border pt-4">
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="sm:col-span-2">
                <span className="block text-sm font-medium mb-1.5">{t("challenges.scheduled_for_label")}</span>
                <WhenPicker date={date} onDateChange={setDate} time={time} onTimeChange={setTime} clearable />
              </div>
              <div>
                <Input
                  label={t("challenges.location_label")}
                  value={location}
                  onChange={(e) => setLocation(e.target.value)}
                  placeholder={t("challenges.location_placeholder")}
                  maxLength={200}
                  list="duel-courts"
                />
                <datalist id="duel-courts">
                  {courts.map((c) => (
                    <option key={c.id} value={c.label} />
                  ))}
                </datalist>
              </div>
            </div>
            <Textarea label={t("challenges.message_label")} value={message} onChange={(e) => setMessage(e.target.value)} />
            <RatedToggle value={rated} onChange={setRated} />
            <ErrorBanner message={error} />
            <div className="flex gap-2 justify-end">
              <Button variant="ghost" type="button" onClick={() => setShowChallenge(false)}>{t("common.cancel")}</Button>
              <Button type="submit" disabled={submitting}>{submitting ? t("common.loading") : t("challenges.send")}</Button>
            </div>
          </form>
        )}

        {showReport && user && !isMe && (
          <form onSubmit={onSendReport} className="mt-4 space-y-3 border-t border-border pt-4">
            <div>
              <h2 className="font-medium">{t("report.title")}</h2>
              <p className="text-sm text-muted-foreground mt-1">{t("report.lead")}</p>
            </div>

            <div>
              <span className="block text-sm font-medium mb-1.5">{t("report.reason_label")}</span>
              <RadioGroup value={reportReason} onValueChange={(v) => setReportReason(v as ReportReason)}>
                {REPORT_REASONS.map((reason) => (
                  <label key={reason} className="flex items-center gap-2 text-sm cursor-pointer">
                    <RadioGroupItem value={reason} id={`reason-${reason}`} />
                    {t(`report.reasons.${reason}`)}
                  </label>
                ))}
              </RadioGroup>
            </div>

            <Textarea
              label={t("report.details_label")}
              value={reportDetails}
              onChange={(e) => setReportDetails(e.target.value)}
              placeholder={t("report.details_placeholder")}
              maxLength={1000}
            />

            {!isBlocked && (
              <label className="flex items-start gap-2 text-sm cursor-pointer">
                <input
                  type="checkbox"
                  checked={reportAndBlock}
                  onChange={(e) => setReportAndBlock(e.target.checked)}
                  className="mt-0.5 size-4 accent-primary"
                />
                <span>
                  {t("report.also_block")}
                  <span className="block text-xs text-muted-foreground">{t("report.also_block_hint")}</span>
                </span>
              </label>
            )}

            <ErrorBanner message={reportError} />
            <div className="flex gap-2 justify-end">
              <Button variant="ghost" type="button" onClick={() => setShowReport(false)}>{t("common.cancel")}</Button>
              <Button type="submit" disabled={reportSubmitting || !reportReason}>
                {reportSubmitting ? t("common.loading") : t("report.send")}
              </Button>
            </div>
          </form>
        )}

        {reportSent && <p className="text-sm text-win mt-3">✓ {t("report.sent")}</p>}

        {success && (
          <p className="text-sm text-win mt-3">
            ✓ <Link to="/challenges" className="underline">{t("sections.games")}</Link>
          </p>
        )}
      </Card>
    </div>
  )
}

// What a stranger wants to know before agreeing to meet: how sure the number
// is, whether this player turns up, and whether it would be a game.
function PlayerFacts({ player, isMe }: { player: PlayerListItem; isMe: boolean }) {
  const { t } = useTranslation()
  const turnout = player.turnout
  const total = turnout ? turnout.attended + turnout.missed : 0
  return (
    <div className="mt-2 flex flex-wrap gap-x-4 gap-y-1 text-xs text-muted-foreground">
      {player.matches_played > 0 && (
        <span title={t("players.reliability_hint")}>{t("players.reliability", { pct: player.reliability })}</span>
      )}
      {turnout && total > 0 && (
        <span title={t("players.turnout_hint")}>{t("players.turnout", { attended: turnout.attended, total })}</span>
      )}
      {player.regular_at?.map((r) => <CourtRegularBadge key={r.court_id} regular={r} />)}
      {!isMe && player.win_chance != null && (
        <span>{t("players.win_chance", { pct: player.win_chance })}</span>
      )}
    </div>
  )
}
