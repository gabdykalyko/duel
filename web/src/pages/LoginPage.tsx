import { useState } from "react"
import type { FormEvent } from "react"
import { Link, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { useAuth } from "../auth"
import { unwrapError } from "../api"
import { Button, Card, ErrorBanner, Input } from "../components/ui"

export default function LoginPage() {
  const { t } = useTranslation()
  const { login } = useAuth()
  const nav = useNavigate()
  const [email, setEmail] = useState("")
  const [password, setPassword] = useState("")
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)

  const onSubmit = async (e: FormEvent) => {
    e.preventDefault()
    setError(null)
    setSubmitting(true)
    try {
      await login(email, password)
      nav("/me")
    } catch (err) {
      const e = unwrapError(err)
      setError(e.status === 401 ? t("auth.wrong_credentials") : e.message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <div className="max-w-sm mx-auto">
      <Card>
        <h1 className="text-2xl font-bold mb-4">{t("auth.login_title")}</h1>
        <form onSubmit={onSubmit} className="space-y-4">
          <Input label={t("auth.email")} type="email" value={email} onChange={(e) => setEmail(e.target.value)} required autoComplete="email" />
          <Input label={t("auth.password")} type="password" value={password} onChange={(e) => setPassword(e.target.value)} required autoComplete="current-password" />
          <ErrorBanner message={error} />
          <Button type="submit" disabled={submitting} className="w-full">
            {submitting ? t("common.loading") : t("auth.login_cta")}
          </Button>
        </form>
        <p className="text-sm text-zinc-500 mt-4 text-center">
          {t("auth.no_account")}{" "}
          <Link to="/signup" className="text-violet-600 hover:underline">
            {t("nav.signup")}
          </Link>
        </p>
      </Card>
    </div>
  )
}
