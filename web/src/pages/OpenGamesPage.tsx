import { useEffect, useMemo, useState } from "react"
import type { FormEvent } from "react"
import { Link, useSearchParams } from "react-router-dom"
import { useTranslation } from "react-i18next"
import {
  createOpenGame,
  listCities,
  listCourts,
  listOpenGames,
  listSports,
  respondToOpenGame,
  unwrapError,
  withdrawOpenGame,
  type CityOption,
  type Court,
  type FeedFilters,
  type OpenGame,
  type Sport,
  type Level,
  NTRP_LEVELS,
} from "../api"
import RatedToggle from "../components/RatedToggle"
import FeedFilterBar from "../components/FeedFilterBar"
import { filtersActive, loadFilters, locate, saveFilters } from "../lib/feedFilters"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner, Input, Textarea } from "../components/ui"
import WhenPicker from "../components/WhenPicker"
import { combineWhen } from "../lib/when"
import { ntrpText, fmtRating } from "../lib/ntrp"
import { MapPin, Scale } from "lucide-react"
import Avatar from "../components/Avatar"

const LEVELS = NTRP_LEVELS

/** "Средний – продвинутый", "от продвинутого", or nothing when open both ways. */
function LevelRange({ game }: { game: OpenGame }) {
  const { t } = useTranslation()
  const { min_level: min, max_level: max } = game
  if (!min && !max) return null
  const text =
    min && max ? t("levels.ntrp", { level: min === max ? min : `${min}–${max}` })
      : min ? t("games.level_from_only", { level: t("levels.ntrp", { level: min }) })
      : t("games.level_to_only", { level: t("levels.ntrp", { level: max }) })
  return <span>{t("games.level_label")}: {text}</span>
}

// Matches OpenGame::HORIZON and NOTE_LIMIT on the API.
const HORIZON_DAYS = 14
const NOTE_LIMIT = 300

const selectCls =
  "text-sm h-9 px-3 rounded-lg border border-input bg-background outline-none focus-visible:ring-3 focus-visible:ring-ring/50"

function dayKey(iso: string) {
  const d = new Date(iso)
  return `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`
}

export default function OpenGamesPage() {
  const { t, i18n } = useTranslation()
  const { user } = useAuth()
  const lang = i18n.resolvedLanguage || "ru"

  const [sports, setSports] = useState<Sport[]>([])
  const [cities, setCities] = useState<CityOption[]>([])
  const [city, setCity] = useState(user?.city ?? "")
  const [games, setGames] = useState<OpenGame[]>([])
  const [mine, setMine] = useState<OpenGame[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  // «+ Вызов» → «Я свободен» on a phone lands here with ?new=1: the form open.
  // It is read on every render, not copied into state once, so the button
  // works on this page too.
  const [params, setParams] = useSearchParams()
  const [formToggled, setFormToggled] = useState(false)
  const showForm = formToggled || params.get("new") === "1"
  const setShowForm = (open: boolean) => {
    setFormToggled(open)
    if (!open && params.has("new")) setParams({}, { replace: true })
  }
  const [saved] = useState(loadFilters)
  const [filters, setFilters] = useState<FeedFilters>({ ...saved, near: null })
  const [courts, setCourts] = useState<Court[]>([])
  const [locating, setLocating] = useState(saved.near)

  const changeFilters = (f: FeedFilters) => {
    setFilters(f)
    saveFilters(f)
  }

  // "Near me" asks the browser where we are each time it is turned on (and
  // on opening the page, if it was on last time); the answer is only sent
  // with the feed request, rounded to about a kilometre.
  const onNear = async (on: boolean) => {
    if (!on) return changeFilters({ ...filters, near: null })
    setLocating(true)
    setError(null)
    const here = await locate()
    setLocating(false)
    if (!here) {
      setError(t("feed.near_denied"))
      return changeFilters({ ...filters, near: null })
    }
    changeFilters({ ...filters, near: here })
  }

  useEffect(() => {
    if (!saved.near) return
    locate().then((here) => {
      setLocating(false)
      if (here) setFilters((f) => ({ ...f, near: here }))
    })
  }, [saved.near])

  useEffect(() => {
    listCourts(city || undefined).then(setCourts).catch(() => setCourts([]))
  }, [city])

  const refresh = async () => {
    try {
      const [feed, own] = await Promise.all([listOpenGames({ city, filters }), listOpenGames({ mine: true })])
      setGames(feed)
      setMine(own)
    } catch (e) {
      setError(unwrapError(e).message)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    listSports().then(setSports)
    listCities().then((r) => setCities(r.cities)).catch(() => setCities([]))
  }, [])

  useEffect(() => {
    refresh()
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [city, filters])

  // "Today", "Tomorrow", then the date — how people actually say when.
  const dayLabel = (iso: string) => {
    const d = new Date(iso)
    const today = new Date()
    const tomorrow = new Date()
    tomorrow.setDate(today.getDate() + 1)
    if (dayKey(iso) === dayKey(today.toISOString())) return t("games.today")
    if (dayKey(iso) === dayKey(tomorrow.toISOString())) return t("games.tomorrow")
    return d.toLocaleDateString(lang, { weekday: "long", day: "numeric", month: "long" })
  }

  const groups = useMemo(() => {
    // Nearest first is one list, not days: each card says its own day.
    if (filters.near) return [{ key: "near", label: t("feed.near"), games }]
    const out: { key: string; label: string; games: OpenGame[] }[] = []
    for (const g of games) {
      const key = dayKey(g.starts_at)
      const last = out[out.length - 1]
      if (last?.key === key) last.games.push(g)
      else out.push({ key, label: dayLabel(g.starts_at), games: [g] })
    }
    return out
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [games, lang, filters.near])

  if (!user) return null

  return (
    <div className="max-w-2xl mx-auto">
      <div className="flex items-start justify-between gap-4 mb-1">
        <h1 className="heading text-[26px]">{t("sections.free")}</h1>
        {!showForm && <Button onClick={() => setShowForm(true)}>{t("games.post")}</Button>}
      </div>
      <p className="text-sm text-muted-foreground mb-4">{t("games.lead")}</p>

      <ErrorBanner message={error} />

      {showForm && (
        <PostForm
          sports={sports}
          cities={cities}
          defaultCity={user.city || cities[0]?.value || ""}
          onCancel={() => setShowForm(false)}
          onPosted={() => {
            setShowForm(false)
            refresh()
          }}
        />
      )}

      {mine.length > 0 && (
        <section className="mb-6">
          <h2 className="text-sm font-medium text-muted-foreground mb-2">{t("games.mine")}</h2>
          <div className="space-y-2">
            {mine.map((g) => (
              <MyGameCard key={g.id} game={g} onChange={refresh} setError={setError} />
            ))}
          </div>
        </section>
      )}

      <div className="flex items-center gap-2 mb-3">
        <select value={city} onChange={(e) => setCity(e.target.value)} className={selectCls}>
          <option value="">{t("games.all_cities")}</option>
          {cities.map((c) => (
            <option key={c.value} value={c.value}>{c.label}</option>
          ))}
        </select>
      </div>
      <FeedFilterBar value={filters} onChange={changeFilters} onNear={onNear} courts={courts} locating={locating} />

      {loading ? (
        <p className="text-muted-foreground">{t("common.loading")}</p>
      ) : games.length === 0 ? (
        <Card>
          {filtersActive(filters) ? (
            <p className="text-sm">{t("feed.empty")}</p>
          ) : (
            <>
              <p className="font-medium">{t("games.empty")}</p>
              <p className="text-sm text-muted-foreground mt-1">{t("games.empty_hint")}</p>
            </>
          )}
        </Card>
      ) : (
        <div className="space-y-5">
          {groups.map((group) => (
            <section key={group.key}>
              <h2 className="text-sm font-medium text-muted-foreground mb-2 first-letter:uppercase">{group.label}</h2>
              <div className="space-y-2">
                {group.games.map((g) => (
                  <GameCard key={g.id} game={g} onChange={refresh} near={!!filters.near} dayLabel={filters.near ? dayLabel(g.starts_at) : null} />
                ))}
              </div>
            </section>
          ))}
        </div>
      )}
    </div>
  )
}

function timeOf(iso: string, lang: string) {
  return new Date(iso).toLocaleTimeString(lang, { hour: "2-digit", minute: "2-digit" })
}

function GameCard({ game, onChange, near, dayLabel }: { game: OpenGame; onChange: () => void; near: boolean; dayLabel: string | null }) {
  const { t, i18n } = useTranslation()
  const lang = i18n.resolvedLanguage || "ru"
  const [answering, setAnswering] = useState(false)
  const [message, setMessage] = useState("")
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const r = game.author_rating

  const onRespond = async (e: FormEvent) => {
    e.preventDefault()
    setSubmitting(true)
    setError(null)
    try {
      await respondToOpenGame(game.id, message)
      setAnswering(false)
      onChange()
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <Card>
      {/* On a phone the button goes under the text rather than squeezing it. */}
      <div className="flex flex-wrap sm:flex-nowrap items-start gap-3">
        <div className="w-16 shrink-0 num text-base font-bold pt-2">{timeOf(game.starts_at, lang)}</div>
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-3">
            <Avatar user={game.author} size={40} />
            <div className="min-w-0">
              <Link to={`/players/${game.author.id}`} className="font-medium hover:underline">
                {game.author.full_name || "—"}
              </Link>
              <div className="text-xs text-muted-foreground">
                {r.provisional ? t("rating.calibrating") : <span className="tabular-nums">{fmtRating(r.score)}</span>}
                {r.provisional && r.level && <> · {ntrpText(t, r.level, true)}</>}
              </div>
            </div>
          </div>
          <p className="text-sm mt-2">
            <MapPin className="inline size-[1em] -mt-0.5 mr-1" aria-hidden="true" />{game.location}
            {near && (
              <span className={game.distance_km == null ? "text-muted-foreground" : "font-medium"}>
                {" · "}
                {game.distance_km == null
                  ? t("feed.km_unknown")
                  : t("feed.km", { km: game.distance_km.toLocaleString(lang, { maximumFractionDigits: 1 }) })}
              </span>
            )}
            {dayLabel && <span className="text-muted-foreground first-letter:uppercase"> · {dayLabel}</span>}
          </p>
          {(game.min_level || game.max_level || game.even_match || game.fits_my_level === false) && !game.is_mine && (
            <p className="text-xs mt-1 flex flex-wrap gap-x-3 gap-y-1">
              {(game.min_level || game.max_level) && (
                <span className={game.fits_my_level === false ? "text-muted-foreground" : ""}>
                  <LevelRange game={game} />
                  {game.fits_my_level === false && <> · {t("games.out_of_range")}</>}
                </span>
              )}
              {game.even_match && <span className="text-win font-medium"><Scale className="inline size-[1em] -mt-0.5 mr-1" aria-hidden="true" />{t("players.even_match")}</span>}
            </p>
          )}
          {!game.rated && <p className="text-xs mt-1 font-medium text-muted-foreground">{t("rated.friendly_tag")}</p>}
          {game.note && <p className="text-sm mt-1 text-muted-foreground whitespace-pre-line">{game.note}</p>}
          {game.pending_responses > 0 && !game.my_response && (
            <p className="text-xs text-muted-foreground mt-2">{t("games.responses", { count: game.pending_responses })}</p>
          )}

          {answering && (
            <form onSubmit={onRespond} className="mt-3 space-y-2">
              <Input
                value={message}
                onChange={(e) => setMessage(e.target.value)}
                placeholder={t("games.respond_placeholder")}
                maxLength={500}
                autoFocus
              />
              <ErrorBanner message={error} />
              <div className="flex gap-2 justify-end">
                <Button type="button" variant="ghost" onClick={() => setAnswering(false)}>{t("common.cancel")}</Button>
                <Button type="submit" disabled={submitting}>{submitting ? t("common.loading") : t("games.respond_send")}</Button>
              </div>
            </form>
          )}
        </div>
        <div className="w-full sm:w-auto shrink-0 flex justify-end">
          {game.my_response ? (
            <Link to="/challenges" className="text-xs text-hot-text hover:underline block text-right sm:max-w-32">
              {t(game.my_response.status === "accepted" ? "games.you_are_playing" : "games.you_responded")}
            </Link>
          ) : (
            !answering && <Button onClick={() => setAnswering(true)}>{t("games.respond")}</Button>
          )}
        </div>
      </div>
    </Card>
  )
}

function MyGameCard({ game, onChange, setError }: { game: OpenGame; onChange: () => void; setError: (e: string) => void }) {
  const { t, i18n } = useTranslation()
  const lang = i18n.resolvedLanguage || "ru"
  const when = new Date(game.starts_at).toLocaleString(lang, {
    weekday: "short",
    day: "numeric",
    month: "short",
    hour: "2-digit",
    minute: "2-digit",
  })

  const onWithdraw = async () => {
    if (!confirm(t("games.withdraw_confirm"))) return
    try {
      await withdrawOpenGame(game.id)
      onChange()
    } catch (e) {
      setError(unwrapError(e).message)
    }
  }

  return (
    <Card className="bg-secondary/40">
      <div className="flex items-start justify-between gap-3">
        <div className="min-w-0">
          <p className="text-sm font-medium">{when} · {game.location}{!game.rated && <> · {t("rated.friendly_tag")}</>}</p>
          {game.note && <p className="text-xs text-muted-foreground mt-0.5 truncate">{game.note}</p>}
          <p className="text-xs mt-1">
            {game.state === "filled" ? (
              <Link to="/challenges" className="text-hot-text hover:underline">{t("games.filled")}</Link>
            ) : game.pending_responses > 0 ? (
              <Link to="/challenges" className="text-hot-text font-medium hover:underline">
                {t("games.pick_from", { count: game.pending_responses })}
              </Link>
            ) : (
              <span className="text-muted-foreground">{t("games.no_responses_yet")}</span>
            )}
          </p>
        </div>
        {game.state === "open" && (
          <Button variant="ghost" onClick={onWithdraw}>{t("games.withdraw")}</Button>
        )}
      </div>
    </Card>
  )
}

function PostForm({
  sports,
  cities,
  defaultCity,
  onCancel,
  onPosted,
}: {
  sports: Sport[]
  cities: CityOption[]
  defaultCity: string
  onCancel: () => void
  onPosted: () => void
}) {
  const { t } = useTranslation()
  const [date, setDate] = useState<Date | undefined>(undefined)
  const [time, setTime] = useState("")
  // Cities arrive after the form opens, so until one is picked the default
  // stands in rather than an empty choice.
  const [picked, setPicked] = useState("")
  const city = picked || defaultCity
  const [courts, setCourts] = useState<Court[]>([])
  const [location, setLocation] = useState("")
  const [note, setNote] = useState("")
  const [rated, setRated] = useState(true)
  const [minLevel, setMinLevel] = useState<Level | "">("")
  const [maxLevel, setMaxLevel] = useState<Level | "">("")
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)

  // A court we have not listed must never make a posting impossible, so the
  // field stays free text and the list only offers what we know.
  useEffect(() => {
    if (!city) return
    listCourts(city).then(setCourts).catch(() => setCourts([]))
  }, [city])

  const onSubmit = async (e: FormEvent) => {
    e.preventDefault()
    const startsAt = combineWhen(date, time)
    if (!startsAt || !location.trim()) {
      setError(t("games.fill_when_where"))
      return
    }
    const sport = sports.find((s) => s.slug === "tennis")
    if (!sport) return

    setSubmitting(true)
    setError(null)
    try {
      const court = courts.find((c) => c.label === location.trim())
      await createOpenGame({
        sport_id: sport.id,
        starts_at: startsAt,
        city,
        location: location.trim(),
        court_id: court?.id ?? null,
        note: note.trim() || null,
        min_level: minLevel || null,
        max_level: maxLevel || null,
        rated,
      })
      onPosted()
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <Card className="mb-6">
      <form onSubmit={onSubmit} className="space-y-3">
        <div>
          <span className="block text-sm font-medium mb-1.5">{t("challenges.scheduled_for_label")}</span>
          <WhenPicker date={date} onDateChange={setDate} time={time} onTimeChange={setTime} maxDays={HORIZON_DAYS} />
        </div>
        <div className="grid gap-3 sm:grid-cols-[auto_1fr] items-end">
          <label className="block">
            <span className="block text-sm font-medium mb-1.5">{t("games.city")}</span>
            <select value={city} onChange={(e) => setPicked(e.target.value)} className={`${selectCls} w-full`}>
              {cities.map((c) => (
                <option key={c.value} value={c.value}>{c.label}</option>
              ))}
            </select>
          </label>
          <div>
            <Input
              label={t("challenges.location_label")}
              value={location}
              onChange={(e) => setLocation(e.target.value)}
              placeholder={t("challenges.location_placeholder")}
              maxLength={200}
              list="duel-game-courts"
            />
            <datalist id="duel-game-courts">
              {courts.map((c) => (
                <option key={c.id} value={c.label} />
              ))}
            </datalist>
          </div>
        </div>
        {/* Optional: who the author wants to play. Nobody outside it is stopped
            from answering; the feed just says so. */}
        <div>
          <span className="block text-sm font-medium mb-1.5">{t("games.level_label")}</span>
          <div className="flex flex-wrap items-center gap-2 text-sm">
            <select aria-label={t("games.level_from")} value={minLevel} onChange={(e) => setMinLevel(e.target.value as Level | "")} className={selectCls}>
              <option value="">{t("games.level_from")}: {t("games.level_any")}</option>
              {LEVELS.map((l) => <option key={l} value={l}>{t("games.level_from")}: {t("levels.ntrp", { level: l })}</option>)}
            </select>
            <select aria-label={t("games.level_to")} value={maxLevel} onChange={(e) => setMaxLevel(e.target.value as Level | "")} className={selectCls}>
              <option value="">{t("games.level_to")}: {t("games.level_any")}</option>
              {LEVELS.map((l) => <option key={l} value={l}>{t("games.level_to")}: {t("levels.ntrp", { level: l })}</option>)}
            </select>
          </div>
        </div>
        <div>
          <Textarea
            label={t("games.note_label")}
            value={note}
            onChange={(e) => setNote(e.target.value)}
            placeholder={t("games.note_placeholder")}
            maxLength={NOTE_LIMIT}
          />
          <p className="text-xs text-muted-foreground mt-1">{t("games.note_hint")}</p>
        </div>
        <RatedToggle value={rated} onChange={setRated} />
        <ErrorBanner message={error} />
        <div className="flex gap-2 justify-end">
          <Button type="button" variant="ghost" onClick={onCancel}>{t("common.cancel")}</Button>
          <Button type="submit" disabled={submitting}>{submitting ? t("common.loading") : t("games.publish")}</Button>
        </div>
      </form>
    </Card>
  )
}
