import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { type Arena, listArenas, unwrapError } from "../api"
import { arenaWhen } from "../lib/arena"
import { Card, ErrorBanner } from "./ui"

// Weekend arenas on the league page: what is on, soon, or just finished.
export default function Arenas() {
  const { t, i18n } = useTranslation()
  const [arenas, setArenas] = useState<Arena[] | null>(null)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    listArenas().then(setArenas).catch((e) => setError(unwrapError(e).message))
  }, [])

  return (
    <section className="mt-8">
      <h2 className="text-xl font-bold">{t("arena.title")}</h2>
      <p className="text-sm text-muted-foreground mt-1">{t("arena.lead")}</p>
      <ErrorBanner message={error} />
      {arenas === null ? (
        <p className="text-muted-foreground mt-2">{t("common.loading")}</p>
      ) : arenas.length === 0 ? (
        <Card className="mt-3"><p className="text-muted-foreground">{t("arena.empty")}</p></Card>
      ) : (
        <div className="space-y-3 mt-3">
          {arenas.map((a) => (
            <Link key={a.id} to={`/arenas/${a.id}`} className="block">
              <Card className="hover:ring-primary/40 transition">
                <div className="flex flex-wrap items-start justify-between gap-2">
                  <div>
                    <h3 className="text-lg font-bold">{a.name}</h3>
                    <p className="text-sm text-muted-foreground">{arenaWhen(a, i18n.resolvedLanguage)} · {a.location}</p>
                    <p className="text-xs text-muted-foreground mt-1">{t("arena.players", { count: a.players_count })}</p>
                  </div>
                  <span className={`inline-flex items-center h-6 px-2 rounded-full text-xs font-medium ${a.status === "running" ? "bg-primary text-primary-foreground" : "bg-secondary text-secondary-foreground"}`}>
                    {t(`arena.status_${a.status}`)}
                  </span>
                </div>
              </Card>
            </Link>
          ))}
        </div>
      )}
    </section>
  )
}
