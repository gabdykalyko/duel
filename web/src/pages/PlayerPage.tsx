import { useEffect, useMemo, useState } from "react"
import type { FormEvent } from "react"
import { Link, useNavigate, useParams } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { blockUser, createChallenge, getPlayer, listBlocks, listCourts, listSports, openConversation, type Court, type PlayerListItem, type Sport, unblockUser, unwrapError } from "../api"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner, Input, Textarea } from "../components/ui"

const DAYS_AHEAD = 7
const HOURS = [8, 10, 12, 14, 16, 18, 20]

function dayLabel(offset: number, lang: string | undefined, today: string, tomorrow: string) {
  if (offset === 0) return today
  if (offset === 1) return tomorrow
  const d = new Date()
  d.setDate(d.getDate() + offset)
  return d.toLocaleDateString(lang || "ru", { weekday: "short", day: "numeric" })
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
  const [dayOffset, setDayOffset] = useState<number | null>(null)
  const [hour, setHour] = useState<number | null>(null)
  const [location, setLocation] = useState("")
  const [notFound, setNotFound] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [success, setSuccess] = useState(false)
  const [submitting, setSubmitting] = useState(false)
  const [isBlocked, setIsBlocked] = useState(false)

  useEffect(() => {
    listSports().then(setSports)
    // A court we have not listed must never make a challenge unsendable, so the
    // field stays free text and this only offers what we know.
    listCourts().then(setCourts).catch(() => setCourts([]))
  }, [])

  useEffect(() => {
    if (!user) return
    listBlocks().then((bs) => setIsBlocked(bs.some((b) => b.id === Number(id))))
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
  // in some none at all. A week of days and a row of round hours is the same
  // everywhere, and it fits how a game actually gets arranged.
  const scheduledFor = useMemo(() => {
    if (dayOffset === null || hour === null) return null
    const when = new Date()
    when.setDate(when.getDate() + dayOffset)
    when.setHours(hour, 0, 0, 0)
    return when.toISOString()
  }, [dayOffset, hour])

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
            </div>
          )}
        </div>

        {showChallenge && user && !isMe && (
          <form onSubmit={onSendChallenge} className="mt-4 space-y-3 border-t border-border pt-4">
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="sm:col-span-2">
                <span className="block text-sm font-medium mb-1.5">{t("challenges.scheduled_for_label")}</span>
                <div className="flex gap-1.5 overflow-x-auto pb-1">
                  {Array.from({ length: DAYS_AHEAD }, (_, i) => i).map((offset) => (
                    <button
                      key={offset}
                      type="button"
                      onClick={() => setDayOffset(dayOffset === offset ? null : offset)}
                      className={`shrink-0 h-9 px-3 rounded-full border text-sm transition-colors ${
                        dayOffset === offset
                          ? "border-primary bg-primary text-primary-foreground font-medium"
                          : "border-input hover:border-primary"
                      }`}
                    >
                      {dayLabel(offset, i18n.resolvedLanguage, t("challenges.today"), t("challenges.tomorrow"))}
                    </button>
                  ))}
                </div>
                <div className="flex gap-1.5 overflow-x-auto mt-1.5 pb-1">
                  {HOURS.map((h) => (
                    <button
                      key={h}
                      type="button"
                      onClick={() => setHour(hour === h ? null : h)}
                      className={`shrink-0 h-9 px-3 rounded-full border text-sm tabular-nums transition-colors ${
                        hour === h
                          ? "border-primary bg-primary text-primary-foreground font-medium"
                          : "border-input hover:border-primary"
                      }`}
                    >
                      {h}:00
                    </button>
                  ))}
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

        {success && (
          <p className="text-sm text-green-600 mt-3">
            ✓ <Link to="/challenges" className="underline">{t("nav.challenges")}</Link>
          </p>
        )}
      </Card>
    </div>
  )
}
