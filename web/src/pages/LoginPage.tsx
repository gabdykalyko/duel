import { useEffect, useState } from "react"
import type { FormEvent } from "react"
import { Link, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { listOtpChannels, unwrapError } from "../api"
import type { OtpChannel } from "../api"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner, Input } from "../components/ui"

// One screen for signing in and signing up: in Kazakhstan the number is the
// account, and a number nobody has used yet simply becomes a new one.
export default function LoginPage() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { requestCode, verifyCode } = useAuth()
  const [step, setStep] = useState<"phone" | "code">("phone")
  const [consent, setConsent] = useState(false)
  const [phone, setPhone] = useState("+7 ")
  const [channel, setChannel] = useState<OtpChannel | null>(null)
  const [channels, setChannels] = useState<OtpChannel[]>([])
  const [code, setCode] = useState("")
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  // Offering a channel this deployment cannot send over is a promise it cannot
  // keep, and the API refuses it anyway.
  useEffect(() => {
    listOtpChannels()
      .then((cs) => {
        setChannels(cs)
        setChannel((c) => c ?? cs[0] ?? null)
      })
      .catch(() => setChannels([]))
  }, [])

  const onRequest = async (e: FormEvent) => {
    e.preventDefault()
    setError(null)
    if (!consent) return setError(t("legal.consent_needed"))
    setBusy(true)
    try {
      await requestCode(phone, channel ?? undefined)
      setStep("code")
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setBusy(false)
    }
  }

  const onVerify = async (e: FormEvent) => {
    e.preventDefault()
    setError(null)
    setBusy(true)
    try {
      const isNew = await verifyCode(phone, code)
      // A new account has nothing on it yet, not even a name.
      navigate(isNew ? "/welcome" : "/leaderboard")
    } catch (err) {
      setError(unwrapError(err).message)
      setBusy(false)
    }
  }

  if (step === "code") {
    return (
      <Card className="max-w-sm mx-auto">
        <h1 className="text-2xl font-bold">{t("auth.code_title")}</h1>
        <p className="mt-1 text-sm text-muted-foreground">{t("auth.code_sent", { phone })}</p>
        <form onSubmit={onVerify} className="mt-4 space-y-3">
          <Input
            label={t("auth.code")}
            value={code}
            onChange={(e) => setCode(e.target.value.replace(/\D/g, ""))}
            inputMode="numeric"
            autoComplete="one-time-code"
            maxLength={6}
            autoFocus
          />
          <ErrorBanner message={error} />
          <Button type="submit" disabled={busy || code.length < 6} className="w-full">
            {busy ? "…" : t("auth.code_cta")}
          </Button>
        </form>
        <button
          type="button"
          className="mt-4 text-sm text-muted-foreground hover:underline"
          onClick={() => {
            setStep("phone")
            setCode("")
            setError(null)
          }}
        >
          {t("auth.change_phone")}
        </button>
      </Card>
    )
  }

  return (
    <Card className="max-w-sm mx-auto">
      <h1 className="text-2xl font-bold">{t("auth.phone_title")}</h1>
      <p className="mt-1 text-sm text-muted-foreground">{t("auth.phone_hint")}</p>
      <form onSubmit={onRequest} className="mt-4 space-y-3">
        <Input
          label={t("auth.phone")}
          value={phone}
          onChange={(e) => setPhone(e.target.value)}
          inputMode="tel"
          autoComplete="tel"
          placeholder="+7 777 123 45 67"
          autoFocus
        />
        {channels.length > 1 && (
        <div>
          <span className="block text-sm font-medium mb-1.5">{t("auth.channel")}</span>
          <div className="flex gap-2">
            {channels.map((c) => (
              <button
                key={c}
                type="button"
                onClick={() => setChannel(c)}
                className={`px-3 py-2 rounded border text-sm ${
                  channel === c
                    ? "border-primary bg-secondary text-primary"
                    : "border-input"
                }`}
              >
                {t(`auth.channel_${c}`)}
              </button>
            ))}
          </div>
        </div>
        )}
        <label className="flex items-start gap-2 text-sm cursor-pointer">
          <input type="checkbox" className="mt-1" checked={consent} onChange={(e) => setConsent(e.target.checked)} />
          <span>
            {t("legal.consent")}
            <span className="block mt-1 text-xs">
              <Link to="/terms" target="_blank" className="text-primary hover:underline">{t("legal.terms")}</Link>
              {" · "}
              <Link to="/privacy" target="_blank" className="text-primary hover:underline">{t("legal.privacy")}</Link>
            </span>
          </span>
        </label>
        <ErrorBanner message={error} />
        <Button type="submit" disabled={busy} className="w-full">
          {busy ? "…" : t("auth.phone_cta")}
        </Button>
      </form>
    </Card>
  )
}
