import { useEffect, useState } from "react"
import { useTranslation } from "react-i18next"
import { type Court, followCourt, listCourts, unfollowCourt, unwrapError } from "../api"
import { Card, ErrorBanner } from "./ui"

// "My courts" on the profile: tick the courts you play at, hear when somebody
// posts a game there (CourtFollowersJob on the API decides who is told).
export default function MyCourts({ city }: { city: string | null }) {
  const { t } = useTranslation()
  const [courts, setCourts] = useState<Court[] | null>(null)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    listCourts(city || undefined).then(setCourts).catch(() => setCourts([]))
  }, [city])

  const toggle = async (court: Court) => {
    setError(null)
    const on = !court.followed
    setCourts((list) => list?.map((c) => (c.id === court.id ? { ...c, followed: on } : c)) ?? null)
    try {
      await (on ? followCourt(court.id) : unfollowCourt(court.id))
    } catch (e) {
      setError(unwrapError(e).message)
      setCourts((list) => list?.map((c) => (c.id === court.id ? { ...c, followed: !on } : c)) ?? null)
    }
  }

  if (courts === null) return null
  return (
    <Card>
      <h2 className="text-lg font-bold">{t("my_courts.title")}</h2>
      <p className="text-sm text-muted-foreground mt-1">{t("my_courts.hint")}</p>
      <ErrorBanner message={error} />
      {courts.length === 0 ? (
        <p className="text-sm text-muted-foreground mt-3">{t("my_courts.empty")}</p>
      ) : (
        <ul className="mt-3 space-y-2">
          {courts.map((c) => (
            <li key={c.id}>
              <label className="flex items-center gap-2 text-sm cursor-pointer">
                <input type="checkbox" checked={!!c.followed} onChange={() => toggle(c)} />
                <span>{c.label}</span>
              </label>
            </li>
          ))}
        </ul>
      )}
    </Card>
  )
}
