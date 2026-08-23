import { useState } from "react"
import type { FormEvent } from "react"
import { Link, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { useAuth } from "../auth"
import { unwrapError, type Locale } from "../api"
import { Button, Card, ErrorBanner, Input } from "../components/ui"

export default function SignupPage() {
  const { t, i18n } = useTranslation()
  const { signup } = useAuth()
  const nav = useNavigate()
  const [form, setForm] = useState({
    email: "",
    password: "",
    first_name: "",
    last_name: "",
    city: "",
  })
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)

  const onSubmit = async (e: FormEvent) => {
    e.preventDefault()
    setError(null)
    setSubmitting(true)
    try {
      await signup({ ...form, locale: (i18n.resolvedLanguage as Locale) || "ru" })
      nav("/me")
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <div className="max-w-sm mx-auto">
      <Card>
        <h1 className="text-2xl font-bold mb-4">{t("auth.signup_title")}</h1>
        <form onSubmit={onSubmit} className="space-y-3">
          <Input label={t("auth.email")} type="email" value={form.email} onChange={(e) => setForm({ ...form, email: e.target.value })} required autoComplete="email" />
          <Input label={t("auth.password")} type="password" value={form.password} onChange={(e) => setForm({ ...form, password: e.target.value })} required minLength={8} autoComplete="new-password" />
          <Input label={t("auth.first_name")} value={form.first_name} onChange={(e) => setForm({ ...form, first_name: e.target.value })} />
          <Input label={t("auth.last_name")} value={form.last_name} onChange={(e) => setForm({ ...form, last_name: e.target.value })} />
          <Input label={t("auth.city")} value={form.city} onChange={(e) => setForm({ ...form, city: e.target.value })} placeholder="Almaty" />
          <ErrorBanner message={error} />
          <Button type="submit" disabled={submitting} className="w-full">
            {submitting ? t("common.loading") : t("auth.signup_cta")}
          </Button>
        </form>
        <p className="text-sm text-zinc-500 mt-4 text-center">
          {t("auth.have_account")}{" "}
          <Link to="/login" className="text-violet-600 hover:underline">
            {t("nav.login")}
          </Link>
        </p>
      </Card>
    </div>
  )
}
