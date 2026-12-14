import { useState } from "react"
import { Link, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { Loader2, Send } from "lucide-react"
import type { User } from "../api"
import { useAuth } from "../auth"
import { useTelegramLogin } from "../lib/telegramLogin"
import { Button, Card, ErrorBanner } from "../components/ui"

// One screen for signing in and signing up: the Telegram bot confirms who you
// are, and a Telegram nobody has used yet simply becomes a new account. The
// same way in as the owner's other projects (docs/decisions.md).
export default function LoginPage() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { signedIn } = useAuth()
  const [consent, setConsent] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const telegram = useTelegramLogin((user: User, isNew: boolean) => {
    signedIn(user)
    // A new account has its Telegram name and nothing else yet.
    navigate(isNew ? "/welcome" : "/leaderboard")
  })

  const onStart = () => {
    setError(null)
    if (!consent) return setError(t("legal.consent_needed"))
    telegram.begin()
  }

  const outcome =
    telegram.state === "rejected" ? t("auth.telegram_rejected")
    : telegram.state === "expired" ? t("auth.telegram_expired")
    : telegram.state === "suspended" || telegram.state === "error" ? telegram.error ?? t("auth.telegram_failed")
    : null

  if (telegram.state === "waiting" || telegram.state === "done") {
    return (
      <Card className="max-w-sm mx-auto" >
        <div role="status" aria-live="polite">
          <h1 className="text-2xl font-bold flex items-center gap-2">
            <Loader2 className="size-5 animate-spin text-hot-text" aria-hidden />
            {telegram.state === "done" ? t("auth.telegram_done") : t("auth.telegram_waiting")}
          </h1>
          {telegram.state === "waiting" && (
            <p className="mt-2 text-sm text-muted-foreground">{t("auth.telegram_waiting_hint")}</p>
          )}
        </div>
        {telegram.state === "waiting" && (
          <div className="mt-4 flex flex-wrap gap-x-4 gap-y-2 text-sm">
            {telegram.link && (
              <a href={telegram.link} target="_blank" rel="noopener noreferrer" className="font-medium text-hot-text hover:underline">
                {t("auth.telegram_open_again")}
              </a>
            )}
            <button type="button" onClick={telegram.cancel} className="text-muted-foreground hover:underline">
              {t("common.cancel")}
            </button>
          </div>
        )}
      </Card>
    )
  }

  return (
    <Card className="max-w-sm mx-auto">
      <h1 className="text-2xl font-bold">{t("auth.telegram_title")}</h1>
      <p className="mt-1 text-sm text-muted-foreground">{t("auth.telegram_hint")}</p>
      <div className="mt-4 space-y-3">
        <label className="flex items-start gap-2 text-sm cursor-pointer">
          <input type="checkbox" className="mt-1" checked={consent} onChange={(e) => setConsent(e.target.checked)} />
          <span>
            {t("legal.consent")}
            <span className="block mt-1 text-xs">
              <Link to="/terms" target="_blank" className="text-hot-text hover:underline">{t("legal.terms")}</Link>
              {" · "}
              <Link to="/privacy" target="_blank" className="text-hot-text hover:underline">{t("legal.privacy")}</Link>
            </span>
          </span>
        </label>
        <ErrorBanner message={error ?? outcome} />
        {telegram.available === false ? (
          <ErrorBanner message={t("auth.telegram_unavailable")} />
        ) : (
          <Button type="button" onClick={onStart} disabled={!telegram.available} className="w-full h-11 text-base">
            <Send className="size-4" aria-hidden />
            {t("auth.telegram_cta")}
          </Button>
        )}
        <p className="text-xs text-muted-foreground">{t("auth.telegram_footnote")}</p>
      </div>
    </Card>
  )
}
