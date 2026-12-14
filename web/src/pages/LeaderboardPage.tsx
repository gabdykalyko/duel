import { useEffect, useState } from "react"
import { Link, useNavigate, useSearchParams } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { listCities, listPlayers, listSports, type CityOption, type PlayerListItem, type PlayerListResponse, type Sport } from "../api"
import { useAuth } from "../auth"
import { Button } from "../components/ui"
import Avatar from "../components/Avatar"
import Ladders from "../components/Ladders"
import { Scale } from "lucide-react"
import { ntrpText, fmtRating } from "../lib/ntrp"

type Tab = "rating" | "ladder" | "newcomers"

const chip = (on: boolean) =>
  `shrink-0 inline-flex items-center h-9 px-4 rounded-full text-sm font-semibold whitespace-nowrap border transition-colors ${
    on ? "bg-foreground text-background border-foreground" : "border-border text-muted-foreground hover:text-foreground"
  }`

// The rating per direction A («Ночной корт»): a podium for the top three, the
// table below, the viewer's own place pinned to the bottom with the gap to the
// next place and who is catching them up (meta.you from the API — the client
// only shows it). Places do not show ▲▼ yet: there is no weekly snapshot to
// compare with, and an arrow made up on the client would be a lie.
export default function LeaderboardPage() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [params, setParams] = useSearchParams()
  const tab: Tab = params.get("tab") === "ladder" ? "ladder" : params.get("tab") === "newcomers" ? "newcomers" : "rating"
  const [sports, setSports] = useState<Sport[]>([])
  const [cities, setCities] = useState<CityOption[]>([])
  const [activeSport, setActiveSport] = useState<string>("tennis")
  const [city, setCity] = useState("")
  const [myLevel, setMyLevel] = useState(false)
  const [res, setRes] = useState<PlayerListResponse | null>(null)
  // Which query the list on screen answers: a new one keeps the old list,
  // dimmed, until it arrives, rather than flashing "loading".
  const [shownKey, setShownKey] = useState<string | null>(null)

  const mine = user?.ratings.find((r) => r.sport_slug === activeSport)
  const level = myLevel ? mine?.ntrp ?? undefined : undefined

  useEffect(() => {
    listSports().then(setSports)
  }, [])

  useEffect(() => {
    listCities().then((r) => setCities(r.cities)).catch(() => setCities([]))
  }, [])

  const queryKey = [activeSport, city, level ?? "", tab].join("|")
  const loading = shownKey !== queryKey

  useEffect(() => {
    if (tab === "ladder") return
    let live = true
    listPlayers({
      sport: activeSport,
      city: city || undefined,
      level,
      standing: tab === "newcomers" ? "calibrating" : "ranked",
      per_page: 100,
    })
      .then((r) => {
        if (!live) return
        setRes(r)
        setShownKey([activeSport, city, level ?? "", tab].join("|"))
      })
      .catch(() => live && setShownKey([activeSport, city, level ?? "", tab].join("|")))
    return () => {
      live = false
    }
  }, [activeSport, city, level, tab])

  const setTab = (next: Tab) => setParams(next === "rating" ? {} : { tab: next }, { replace: true })

  const players = res?.players ?? []
  const you = res?.meta.you ?? null
  const calibrating = res?.meta.calibrating
  const sportName = sports.find((s) => s.slug === activeSport)?.name
  const cityLabel = cities.find((c) => c.value === city)?.label
  const podium = tab === "rating" && players.length >= 3 ? players.slice(0, 3) : []
  const rows = podium.length ? players.slice(3) : players

  return (
    <div className="max-w-3xl mx-auto">
      <p className="text-sm text-muted-foreground">{[sportName, cityLabel].filter(Boolean).join(" · ") || " "}</p>
      <h1 className="heading text-[26px] sm:text-[32px] mb-4">{t("sections.rating")}</h1>

      {sports.length > 1 && (
        <div className="flex gap-2 mb-3 overflow-x-auto no-scrollbar -mx-4 px-4">
          {sports.map((s) => (
            <button key={s.slug} onClick={() => setActiveSport(s.slug)} className={chip(s.slug === activeSport)}>
              {s.name}
            </button>
          ))}
        </div>
      )}

      {/* The competitions, side by side rather than one buried in another
          page: chips that scroll sideways, since «Жаңадан келгендер» does not
          fit a phone beside three others. */}
      <div className="flex gap-2 mb-3 overflow-x-auto no-scrollbar -mx-4 px-4" role="tablist">
        <button role="tab" aria-selected={tab === "rating"} onClick={() => setTab("rating")} className={chip(tab === "rating")}>
          {t("sections.rating")}
        </button>
        <button role="tab" aria-selected={tab === "ladder"} onClick={() => setTab("ladder")} className={chip(tab === "ladder")}>
          {t("sections.ladder")}
        </button>
        <Link to="/league" className={chip(false)}>{t("sections.league")}</Link>
        <button role="tab" aria-selected={tab === "newcomers"} onClick={() => setTab("newcomers")} className={chip(tab === "newcomers")}>
          {t("sections.newcomers")}
          {calibrating != null && calibrating > 0 && <span className="ml-1.5 opacity-70">{calibrating}</span>}
        </button>
      </div>

      {tab === "ladder" ? (
        <Ladders bare />
      ) : (
        <>
          <div className="flex gap-2 mb-4 overflow-x-auto no-scrollbar -mx-4 px-4">
            <button onClick={() => { setCity(""); setMyLevel(false) }} className={chip(!city && !myLevel)}>
              {t("board.all")}
            </button>
            {mine?.ntrp && (
              <button onClick={() => setMyLevel(!myLevel)} className={chip(myLevel)}>
                {t("board.my_level")}
              </button>
            )}
            {cities.map((c) => (
              <button key={c.value} onClick={() => setCity(city === c.value ? "" : c.value)} className={chip(city === c.value)}>
                {c.label}
              </button>
            ))}
          </div>

          {tab === "newcomers" && <p className="text-sm text-muted-foreground mb-3">{t("board.newcomers_hint")}</p>}

          {loading && !res ? (
            <p className="py-6 text-muted-foreground">{t("common.loading")}</p>
          ) : players.length === 0 ? (
            tab === "rating" && calibrating ? (
              <div className="rounded-2xl border border-border bg-card p-5">
                {/* 5 is Rating::PROVISIONAL_AFTER. */}
                <p className="text-muted-foreground">{t("board.ranked_empty", { count: 5 })}</p>
                <Button className="mt-3" onClick={() => setTab("newcomers")}>{t("board.see_newcomers")}</Button>
              </div>
            ) : (
              <p className="rounded-2xl border border-border bg-card p-5 text-muted-foreground">{t("leaderboard.empty")}</p>
            )
          ) : (
            // Room under the last row for the pinned bar on a phone.
            <div className={`${loading ? "opacity-60" : ""} transition-opacity ${tab === "rating" ? "pb-24 sm:pb-0" : ""}`}>
              {podium.length > 0 && <Podium players={podium} meId={user?.id} />}
              <ol className="rounded-2xl border border-border bg-card overflow-hidden">
                {rows.map((p, i) => (
                  <Row key={p.user.id} p={p} me={p.user.id === user?.id} first={i === 0} />
                ))}
              </ol>
            </div>
          )}

          {tab === "rating" && user && (
            you ? <YouBar you={you} name={user.first_name} /> : mine?.provisional ? <CalibratingBar count={mine.matches_to_calibrate} /> : null
          )}
        </>
      )}
    </div>
  )
}

function EvenBadge() {
  const { t } = useTranslation()
  return (
    <span className="inline-flex items-center gap-1 rounded-md bg-ball-soft text-win px-1.5 py-0.5 text-[11px] font-bold align-middle" title={t("players.even_match_hint")}>
      <Scale className="size-3" aria-hidden="true" />
      {t("players.even_match")}
    </span>
  )
}

function Podium({ players, meId }: { players: PlayerListItem[]; meId?: number }) {
  const { t } = useTranslation()
  const navigate = useNavigate()
  // Second, first, third: the champion stands in the middle.
  const order = [players[1], players[0], players[2]]
  return (
    <div className="grid grid-cols-[1fr_1.15fr_1fr] gap-2 sm:gap-4 items-end mb-4">
      {order.map((p) => {
        const first = p.rank === 1
        return (
          <button
            key={p.user.id}
            onClick={() => navigate(`/players/${p.user.id}`)}
            className={`min-w-0 rounded-2xl border text-center px-2 pb-3 ${first ? "pt-4 border-ball/60 bg-ball-soft" : "pt-3 border-border bg-card"} ${p.user.id === meId ? "ring-2 ring-ball" : ""}`}
          >
            <div className={`num font-extrabold text-[13px] ${first ? "text-win" : "text-muted-foreground"}`}>
              #{p.rank}
              {first && <span className="block text-[11px] tracking-wide uppercase font-sans font-bold">{t("board.champion")}</span>}
            </div>
            <Avatar user={p.user} size={first ? 64 : 52} className={`mx-auto my-2 ${first ? "ring-3 ring-ball" : ""}`} />
            <div className="text-[13px] font-semibold leading-tight break-words line-clamp-2">{p.user.full_name || "—"}</div>
            <div className={`num font-bold mt-1.5 ${first ? "text-2xl text-win" : "text-xl"}`}>{fmtRating(p.score)}</div>
          </button>
        )
      })}
    </div>
  )
}

function Row({ p, me, first }: { p: PlayerListItem; me: boolean; first: boolean }) {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const place = [p.user.district || p.user.city, t("leaderboard.matches_count", { count: p.matches_played })].filter(Boolean).join(" · ")
  return (
    <li
      // The name is a real link, for keyboard and open-in-new-tab. But the
      // row is what a reader aims at, so a click anywhere in it opens the
      // player too.
      onClick={(e) => {
        if ((e.target as HTMLElement).closest("a")) return
        navigate(`/players/${p.user.id}`)
      }}
      className={`flex items-center gap-3 px-3 sm:px-4 py-3 cursor-pointer hover:bg-secondary/60 ${first ? "" : "border-t border-border"} ${me ? "bg-ball-soft" : ""}`}
    >
      <span className="num font-bold text-[15px] text-muted-foreground w-7 shrink-0 text-center">{p.rank ?? "—"}</span>
      <Avatar user={p.user} size={40} />
      <div className="flex-1 min-w-0">
        <Link to={`/players/${p.user.id}`} className="font-semibold text-[15px] leading-tight hover:underline break-words">
          {p.user.full_name || "—"}
        </Link>
        {p.even_match && <> <EvenBadge /></>}
        <div className="text-xs text-muted-foreground truncate">
          {p.provisional && p.level ? [ntrpText(t, p.level, true), t("rating.calibrating_hint", { count: p.matches_to_calibrate })].join(" · ") : place}
        </div>
      </div>
      <div className="text-right shrink-0">
        {p.provisional ? (
          <span className="inline-flex items-center h-6 px-2 rounded-full bg-secondary text-muted-foreground text-xs font-semibold">
            {t("rating.calibrating")}
          </span>
        ) : (
          <span className="num font-bold text-lg">{fmtRating(p.score)}</span>
        )}
      </div>
    </li>
  )
}

// Pinned above the tab bar on a phone, to the bottom of the window on a
// computer: where you are, what the next place costs, who is behind you.
function YouBar({ you, name }: { you: NonNullable<PlayerListResponse["meta"]["you"]>; name: string | null }) {
  const { t } = useTranslation()
  return (
    <div className="fixed sm:sticky inset-x-3 sm:inset-x-auto bottom-[calc(4.5rem+env(safe-area-inset-bottom))] sm:bottom-4 z-30 mt-4">
      <div className="rounded-2xl bg-ball text-ball-ink px-4 py-3 flex items-center gap-3 shadow-[0_6px_16px_rgba(0,0,0,.25)]">
        <span className="num font-extrabold text-xl shrink-0">{you.rank}</span>
        <div className="flex-1 min-w-0 text-[13px] leading-snug">
          <div className="font-bold text-[15px] truncate">{[t("board.you"), name].filter(Boolean).join(" · ")}</div>
          <div className="opacity-80">
            {you.ahead ? t("board.to_next", { rank: you.ahead.rank, gap: you.ahead.gap.toFixed(2) }) : t("board.top")}
          </div>
          {you.behind && (
            <div className="opacity-80 truncate">
              {t("board.chaser", { name: you.behind.user.first_name || you.behind.user.full_name, gap: you.behind.gap.toFixed(2) })}
            </div>
          )}
        </div>
        <span className="num font-extrabold text-[22px] shrink-0">{fmtRating(you.score)}</span>
      </div>
    </div>
  )
}

function CalibratingBar({ count }: { count: number }) {
  const { t } = useTranslation()
  return (
    <div className="fixed sm:sticky inset-x-3 sm:inset-x-auto bottom-[calc(4.5rem+env(safe-area-inset-bottom))] sm:bottom-4 z-30 mt-4">
      <div className="rounded-2xl bg-card border border-border px-4 py-3 text-sm">
        <span className="font-bold">{t("board.you")}</span> · {t("rating.calibrating_hint_self", { count })}
      </div>
    </div>
  )
}
