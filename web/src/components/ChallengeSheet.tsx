import { useEffect } from "react"
import { useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { Hand, Swords, X } from "lucide-react"

// The «+ Вызов» button in the phone's tab bar. A challenge needs somebody to
// challenge, so it asks which way in: pick a player from the rating, or post
// «Я свободен» for anyone at your level to answer.
export default function ChallengeSheet({ onClose }: { onClose: () => void }) {
  const { t } = useTranslation()
  const nav = useNavigate()

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && onClose()
    window.addEventListener("keydown", onKey)
    return () => window.removeEventListener("keydown", onKey)
  }, [onClose])

  const go = (to: string) => {
    onClose()
    nav(to)
  }

  const option = "w-full text-left flex gap-3 items-start rounded-2xl border border-border bg-card p-4 hover:bg-secondary transition-colors"

  return (
    <div className="fixed inset-0 z-50 flex items-end sm:items-center justify-center" role="dialog" aria-modal="true" aria-labelledby="challenge-sheet-title">
      <button type="button" aria-label={t("challenge_sheet.close")} onClick={onClose} className="absolute inset-0 bg-black/50" />
      <div className="relative w-full sm:max-w-md bg-background rounded-t-3xl sm:rounded-3xl p-4 pb-[calc(1rem+env(safe-area-inset-bottom))] space-y-3 animate-in slide-in-from-bottom-4 duration-200">
        <div className="flex items-center justify-between">
          <h2 id="challenge-sheet-title" className="heading text-xl">{t("challenge_sheet.title")}</h2>
          <button type="button" onClick={onClose} aria-label={t("challenge_sheet.close")} className="p-2 rounded-full hover:bg-secondary">
            <X className="size-5" aria-hidden="true" />
          </button>
        </div>
        <button type="button" className={option} onClick={() => go("/leaderboard")}>
          <span className="size-10 rounded-xl bg-hot text-hot-ink flex items-center justify-center shrink-0"><Swords className="size-5" aria-hidden="true" /></span>
          <span className="min-w-0">
            <span className="block font-semibold">{t("challenge_sheet.player")}</span>
            <span className="block text-sm text-muted-foreground">{t("challenge_sheet.player_hint")}</span>
          </span>
        </button>
        <button type="button" className={option} onClick={() => go("/games?new=1")}>
          <span className="size-10 rounded-xl bg-ball text-ball-ink flex items-center justify-center shrink-0"><Hand className="size-5" aria-hidden="true" /></span>
          <span className="min-w-0">
            <span className="block font-semibold">{t("challenge_sheet.free")}</span>
            <span className="block text-sm text-muted-foreground">{t("challenge_sheet.free_hint")}</span>
          </span>
        </button>
      </div>
    </div>
  )
}
