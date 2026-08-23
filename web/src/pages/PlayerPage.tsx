import { useEffect, useState } from "react"
import type { FormEvent } from "react"
import { Link, useNavigate, useParams } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { blockUser, createChallenge, listBlocks, listPlayers, listSports, openConversation, type PlayerListItem, type Sport, unblockUser, unwrapError } from "../api"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner, Textarea } from "../components/ui"

// Lightweight player view: pull this user from a leaderboard query.
// For a real app we'd add GET /players/:id; for now this is enough for the challenge flow.
export default function PlayerPage() {
  const { id } = useParams()
  const { t } = useTranslation()
  const { user } = useAuth()
  const navigate = useNavigate()
  const [sports, setSports] = useState<Sport[]>([])
  const [player, setPlayer] = useState<PlayerListItem | null>(null)
  const [activeSport] = useState<string>("tennis")
  const [showChallenge, setShowChallenge] = useState(false)
  const [message, setMessage] = useState("")
  const [error, setError] = useState<string | null>(null)
  const [success, setSuccess] = useState(false)
  const [submitting, setSubmitting] = useState(false)
  const [isBlocked, setIsBlocked] = useState(false)

  useEffect(() => {
    listSports().then(setSports)
  }, [])

  useEffect(() => {
    if (!user) return
    listBlocks().then((bs) => setIsBlocked(bs.some((b) => b.id === Number(id))))
  }, [user, id])

  useEffect(() => {
    listPlayers({ sport: activeSport, per_page: 100 }).then((res) => {
      const found = res.players.find((p) => p.user.id === Number(id))
      setPlayer(found || null)
    })
  }, [id, activeSport])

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

  if (!player) {
    return <p className="text-zinc-500">{t("common.loading")}</p>
  }

  const isMe = user?.id === player.user.id

  return (
    <div className="max-w-2xl mx-auto space-y-4">
      <Card>
        <div className="flex items-center gap-4">
          {player.user.photo_url ? (
            <img src={player.user.photo_url} alt="" className="w-20 h-20 rounded-full object-cover" />
          ) : (
            <div className="w-20 h-20 rounded-full bg-zinc-200 dark:bg-zinc-800 flex items-center justify-center text-2xl font-bold">
              {(player.user.first_name?.[0] || "?").toUpperCase()}
            </div>
          )}
          <div className="flex-1">
            <h1 className="text-2xl font-bold">{player.user.full_name || "—"}</h1>
            {player.user.city && <p className="text-zinc-500 text-sm">{player.user.city}{player.user.district && `, ${player.user.district}`}</p>}
            <div className="mt-2 flex items-baseline gap-3">
              <span className="text-3xl font-bold tabular-nums">{player.score}</span>
              <span className="text-sm text-zinc-500">{player.matches_played} {t("leaderboard.matches").toLowerCase()}</span>
              <span className="text-sm text-zinc-500">#{player.rank}</span>
            </div>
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
          <form onSubmit={onSendChallenge} className="mt-4 space-y-3 border-t border-zinc-200 dark:border-zinc-800 pt-4">
            <Textarea label={t("challenges.message_label")} value={message} onChange={(e) => setMessage(e.target.value)} placeholder="Saturday 10am at Almaty Arena?" />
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
