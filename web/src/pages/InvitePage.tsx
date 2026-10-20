import { useEffect, useState } from "react"
import { Link, useParams } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { getInvite, type PlayerListItem } from "../api"
import { Button, Card } from "../components/ui"
import { fmtRating } from "../lib/ntrp"

// The only player anybody can see without an account, and only because they were
// handed the link. Everything else stays behind the sign-in wall.
export default function InvitePage() {
  const { token } = useParams()
  const { t } = useTranslation()
  const [player, setPlayer] = useState<PlayerListItem | null>(null)
  const [missing, setMissing] = useState(false)

  useEffect(() => {
    getInvite(String(token))
      .then((p) => {
        setPlayer(p)
        setMissing(false)
      })
      .catch(() => {
        setPlayer(null)
        setMissing(true)
      })
  }, [token])

  if (missing) return <Card className="max-w-md mx-auto">{t("invite.not_found")}</Card>
  if (!player) return <p className="text-muted-foreground">{t("common.loading")}</p>

  return (
    <Card className="max-w-md mx-auto text-center">
      {player.user.photo_url ? (
        <img src={player.user.photo_url} alt="" className="w-24 h-24 rounded-full object-cover mx-auto" />
      ) : (
        <div className="w-24 h-24 rounded-full bg-secondary mx-auto flex items-center justify-center text-3xl font-bold">
          {(player.user.first_name?.[0] || "?").toUpperCase()}
        </div>
      )}

      <h1 className="text-xl font-bold mt-4">{t("invite.title", { name: player.user.full_name || "" })}</h1>

      <div className="mt-3 flex items-baseline justify-center gap-3">
        {player.provisional ? (
          <span className="text-xl font-medium text-muted-foreground">{t("rating.calibrating")}</span>
        ) : (
          <span className="text-3xl font-bold tabular-nums">{fmtRating(player.score)}</span>
        )}
        <span className="text-sm text-muted-foreground">
          {t("leaderboard.matches_count", { count: player.matches_played })}
        </span>
      </div>
      {player.user.city && <p className="text-sm text-muted-foreground mt-1">{player.user.city}</p>}

      <p className="mt-4 text-sm text-muted-foreground">{t("invite.body")}</p>
      <Link to="/signup" className="inline-block mt-4"><Button>{t("invite.cta")}</Button></Link>
    </Card>
  )
}
