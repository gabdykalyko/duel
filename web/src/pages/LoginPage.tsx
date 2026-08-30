import { useState } from "react"
import type { FormEvent } from "react"
import { useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { unwrapError } from "../api"
import type { OtpChannel } from "../api"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner, Input } from "../components/ui"

const CHANNELS: OtpChannel[] = [ "sms", "whatsapp", "telegram" ]

// One screen for signing in and signing up: in Kazakhstan the number is the
// account, and a number nobody has used yet simply becomes a new one.
export default function LoginPage() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { requestCode, verifyCode } = useAuth()
  const [step, setStep] = useState<"phone" | "code">("phone")
  const [phone, setPhone] = useState("+7 ")
  const [channel, setChannel] = useState<OtpChannel>("sms")
  const [code, setCode] = useState("")
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  const onRequest = async (e: FormEvent) => {
    e.preventDefault()
    setError(null)
    setBusy(true)
    try {
      await requestCode(phone, channel)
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
        <p className="mt-1 text-sm text-zinc-500">{t("auth.code_sent", { phone })}</p>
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
          className="mt-4 text-sm text-zinc-500 hover:underline"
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
      <p className="mt-1 text-sm text-zinc-500">{t("auth.phone_hint")}</p>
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
        <div>
          <span className="block text-sm font-medium mb-1">{t("auth.channel")}</span>
          <div className="flex gap-2">
            {CHANNELS.map((c) => (
              <button
                key={c}
                type="button"
                onClick={() => setChannel(c)}
                className={`px-3 py-2 rounded border text-sm ${
                  channel === c
                    ? "border-violet-500 bg-violet-50 dark:bg-violet-950/30 text-violet-700 dark:text-violet-300"
                    : "border-zinc-300 dark:border-zinc-700"
                }`}
              >
                {t(`auth.channel_${c}`)}
              </button>
            ))}
          </div>
        </div>
        <ErrorBanner message={error} />
        <Button type="submit" disabled={busy} className="w-full">
          {busy ? "…" : t("auth.phone_cta")}
        </Button>
      </form>
    </Card>
  )
}
