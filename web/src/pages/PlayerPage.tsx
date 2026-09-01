import { useEffect, useMemo, useState } from "react"
import type { FormEvent } from "react"
import { Link, useNavigate, useParams } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { blockUser, createChallenge, getPlayer, listBlocks, listCourts, listReports, listSports, openConversation, REPORT_REASONS, reportUser, type Court, type PlayerListItem, type ReportReason, type Sport, unblockUser, unwrapError } from "../api"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner, Input, Textarea } from "../components/ui"
import { Calendar } from "@/components/ui/calendar"
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover"
import { RadioGroup, RadioGroupItem } from "@/components/ui/radio-group"
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select"
import { enUS, kk, ru } from "date-fns/locale"
import { CalendarIcon } from "lucide-react"

const DATE_LOCALES = { ru, kk, en: enUS }

// Courts here are booked on the half hour, and the two slots people actually
// want — after work and late evening — are exactly the ones a row of even
// hours left out.
const SLOTS = Array.from({ length: (23 - 6) * 2 + 1 }, (_, i) => {
  const minutes = 6 * 60 + i * 30
  return { h: Math.floor(minutes / 60), m: minutes % 60 }
})
const slotValue = (h: number, m: number) => `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}`

const startOfToday = () => {
  const d = new Date()
  d.setHours(0, 0, 0, 0)
  return d
}

export default function PlayerPage() {
  const { id } = useParams()
  const { t, i18n } = useTranslation()
  const { user } = useAuth()
  const navigate = useNavigate()
  const [sports, setSports] = useState<Sport[]>([])
  const [courts, setCourts] = useState<Court[]>([])
  const [player, setPlayer] = useState<PlayerListItem | null>(null)
  const [activeSport] = useState<string>("tennis")
  const [showChallenge, setShowChallenge] = useState(false)
  const [message, setMessage] = useState("")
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

  // A native datetime field renders a different control in every browser, and
  // in some none at all, so the date comes from a calendar we control. Both
  // halves are optional: a challenge with no time on it is a real one, and
  // gets settled in chat.
  const scheduledFor = useMemo(() => {
    if (!date || !time) return null
    const [h, m] = time.split(":").map(Number)
    const when = new Date(date)
    when.setHours(h, m, 0, 0)
    return when.toISOString()
  }, [date, time])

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
        <Link to="/" className="inline-block mt-3 text-primary hover:underline">{t("players.back_to_leaderboard")}</Link>
      </Card>
    )
  }

  if (!player) {
    return <p className="text-muted-foreground">{t("common.loading")}</p>
  }

  const isMe = user?.id === player.user.id

  return (
    <div className="max-w-2xl mx-auto space-y-4">
      <Card>
        <div className="flex items-center gap-4">
          {player.user.photo_url ? (
            <img src={player.user.photo_url} alt="" className="w-20 h-20 rounded-full object-cover" />
          ) : (
            <div className="w-20 h-20 rounded-full bg-secondary flex items-center justify-center text-2xl font-bold">
              {(player.user.first_name?.[0] || "?").toUpperCase()}
            </div>
          )}
          <div className="flex-1">
            <h1 className="text-2xl font-bold">{player.user.full_name || "—"}</h1>
            {player.user.city && <p className="text-muted-foreground text-sm">{player.user.city}{player.user.district && `, ${player.user.district}`}</p>}
            <div className="mt-2 flex items-baseline gap-3">
              {player.provisional ? (
                <span className="text-xl font-medium text-muted-foreground">{t("rating.calibrating")}</span>
              ) : (
                <span className="text-3xl font-bold tabular-nums">{player.score}</span>
              )}
              <span className="text-sm text-muted-foreground">{player.matches_played} {t("leaderboard.matches").toLowerCase()}</span>
              {player.rank !== null && <span className="text-sm text-muted-foreground">#{player.rank}</span>}
            </div>
            {player.provisional && (
              <p className="text-xs text-muted-foreground mt-1">
                {t("rating.calibrating_hint", { count: player.matches_to_calibrate })}
              </p>
            )}
            {player.user.phone && (
              <p className="text-sm mt-2">
                <span className="text-muted-foreground">{t("players.phone")}: </span>
                <a href={`tel:${player.user.phone}`} className="text-primary hover:underline tabular-nums">
                  {player.user.phone}
                </a>
              </p>
            )}
            {player.user.bio && (
              <p className="text-sm text-muted-foreground mt-3 leading-relaxed whitespace-pre-line">{player.user.bio}</p>
            )}
          </div>
          {user && !isMe && (
            <div className="flex flex-col gap-2">
              {!isBlocked && (
                <>
                  <Button onClick={() => setShowChallenge(!showChallenge)}>
                    {t("challenges.propose_challenge")}
                  </Button>
                  <Button
                    variant="ghost"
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
              )}
              <Button
                variant={isBlocked ? "ghost" : "danger"}
                onClick={async () => {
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
                }}
              >
                {isBlocked ? t("block.unblock") : t("block.block")}
              </Button>
              {reported ? (
                <p className="text-xs text-muted-foreground text-center max-w-40">{t("report.already")}</p>
              ) : (
                <button
                  type="button"
                  className="text-xs text-muted-foreground hover:text-foreground underline underline-offset-2"
                  onClick={() => setShowReport(!showReport)}
                >
                  {t("report.report")}
                </button>
              )}
            </div>
          )}
        </div>

        {showChallenge && user && !isMe && (
          <form onSubmit={onSendChallenge} className="mt-4 space-y-3 border-t border-border pt-4">
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="sm:col-span-2">
                <span className="block text-sm font-medium mb-1.5">{t("challenges.scheduled_for_label")}</span>
                <div className="flex flex-wrap gap-2">
                  <Popover>
                    <PopoverTrigger asChild>
                      <Button type="button" variant="outline" className="justify-start font-normal min-w-52">
                        <CalendarIcon className="size-4 opacity-60" />
                        {date
                          ? date.toLocaleDateString(i18n.resolvedLanguage || "ru", {
                              weekday: "short",
                              day: "numeric",
                              month: "long",
                            })
                          : t("challenges.pick_date")}
                      </Button>
                    </PopoverTrigger>
                    <PopoverContent className="w-auto p-0" align="start">
                      <Calendar
                        mode="single"
                        required={false}
                        selected={date}
                        onSelect={setDate}
                        autoFocus
                        locale={DATE_LOCALES[(i18n.resolvedLanguage || "ru") as keyof typeof DATE_LOCALES] ?? ru}
                        // No arranging a match in the past, and nothing past a
                        // season away — the rest of the calendar is open.
                        disabled={{ before: startOfToday() }}
                        startMonth={startOfToday()}
                      />
                    </PopoverContent>
                  </Popover>

                  <Select value={time} onValueChange={setTime}>
                    <SelectTrigger className="w-32">
                      <SelectValue placeholder={t("challenges.pick_time")} />
                    </SelectTrigger>
                    <SelectContent>
                      {SLOTS.map(({ h, m }) => (
                        <SelectItem key={slotValue(h, m)} value={slotValue(h, m)} className="tabular-nums">
                          {slotValue(h, m)}
                        </SelectItem>
                      ))}
                    </SelectContent>
                  </Select>

                  {(date || time) && (
                    <Button
                      type="button"
                      variant="ghost"
                      onClick={() => {
                        setDate(undefined)
                        setTime("")
                      }}
                    >
                      {t("challenges.clear_when")}
                    </Button>
                  )}
                </div>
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

        {reportSent && <p className="text-sm text-green-600 mt-3">✓ {t("report.sent")}</p>}

        {success && (
          <p className="text-sm text-green-600 mt-3">
            ✓ <Link to="/challenges" className="underline">{t("nav.challenges")}</Link>
          </p>
        )}
      </Card>
    </div>
  )
}
