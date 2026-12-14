import { useEffect, useState } from "react"
import { Link, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { listCities, NTRP_LEVELS, setLevel, skipOnboarding, submitSelfAssessment, unwrapError, updateMe, type CityOption, type Level } from "../api"
import type { SelfAssessment } from "../api"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner, Input } from "../components/ui"

// The order and the options mirror SelfAssessment on the API, which owns the
// mapping from answers to a starting band.
const QUESTIONS = [
  { key: "versus_club_player", options: [ "usually_win", "even", "usually_lose" ] },
  { key: "tournaments", options: [ "regularly", "tried", "never" ] },
  { key: "serve", options: [ "reliable", "half", "not_yet" ] },
] as const

export default function OnboardingPage() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { user, refresh } = useAuth()
  const [step, setStep] = useState(0)
  // First the NTRP, which Almaty's tournaments already use; the questions are
  // for whoever does not know theirs.
  const [knowsNtrp, setKnowsNtrp] = useState(true)
  const [answers, setAnswers] = useState<Partial<SelfAssessment>>({})
  const [done, setDone] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [submitting, setSubmitting] = useState(false)
  // Telegram gives a name, which may be a nickname or in Latin letters, and no
  // city: the wizard shows the name to correct and asks the city first.
  const [profile, setProfile] = useState({
    first_name: user?.first_name ?? "",
    last_name: user?.last_name ?? "",
    city: user?.city ?? "",
  })
  const [cities, setCities] = useState<CityOption[]>([])
  const [named, setNamed] = useState(false)

  const finish = async (complete: SelfAssessment) => {
    setSubmitting(true)
    setError(null)
    try {
      await submitSelfAssessment(complete)
      await refresh()
      setDone(true)
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  const chooseNtrp = async (level: Level) => {
    setSubmitting(true)
    setError(null)
    try {
      await setLevel(level)
      await refresh()
      setDone(true)
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  const choose = (value: string) => {
    const next = { ...answers, [QUESTIONS[step].key]: value }
    setAnswers(next)
    if (step < QUESTIONS.length - 1) {
      setStep(step + 1)
    } else {
      finish(next as SelfAssessment)
    }
  }

  const skip = async () => {
    setSubmitting(true)
    try {
      await skipOnboarding()
      await refresh()
      setDone(true)
    } catch (err) {
      setError(unwrapError(err).message)
      setSubmitting(false)
    }
  }

  // One list, from the API, so a typed "алматы" can never miss the filter.
  useEffect(() => {
    listCities()
      .then((res) => {
        setCities(res.cities)
        setProfile((p) => ({ ...p, city: p.city || res.default }))
      })
      .catch(() => setCities([]))
  }, [])

  const saveName = async (e: React.FormEvent) => {
    e.preventDefault()
    setError(null)
    setSubmitting(true)
    try {
      await updateMe(profile)
      await refresh()
      setNamed(true)
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSubmitting(false)
    }
  }

  if (!named && (!user?.first_name || !user?.city)) {
    return (
      <Card className="max-w-lg mx-auto">
        <h1 className="text-2xl font-bold">{t("onboarding.name_title")}</h1>
        <p className="mt-2 text-sm text-muted-foreground">{t("onboarding.name_hint")}</p>
        <form onSubmit={saveName} className="mt-4 space-y-3">
          <Input
            label={t("auth.first_name")}
            value={profile.first_name}
            onChange={(e) => setProfile({ ...profile, first_name: e.target.value })}
            autoFocus
            required
          />
          <Input
            label={t("auth.last_name")}
            value={profile.last_name}
            onChange={(e) => setProfile({ ...profile, last_name: e.target.value })}
          />
          <label className="block">
            <span className="block text-sm font-medium mb-1.5">{t("auth.city")}</span>
            <select
              value={profile.city}
              onChange={(e) => setProfile({ ...profile, city: e.target.value })}
              className="w-full h-9 px-3 rounded-lg border border-input bg-background text-sm outline-none focus-visible:ring-3 focus-visible:ring-ring/50"
            >
              {cities.map((c) => (
                <option key={c.value} value={c.value}>{c.label}</option>
              ))}
            </select>
          </label>
          <ErrorBanner message={error} />
          <Button type="submit" disabled={submitting || !profile.first_name.trim()} className="w-full">
            {submitting ? "…" : t("onboarding.name_cta")}
          </Button>
        </form>
      </Card>
    )
  }

  if (done) {
    return (
      <Card className="max-w-lg mx-auto">
        <h1 className="text-2xl font-bold">{t("onboarding.done_title")}</h1>
        <p className="mt-2 text-muted-foreground">{t("onboarding.done_body")}</p>
        <Button className="mt-4" onClick={() => navigate("/leaderboard")}>
          {t("onboarding.done_cta")}
        </Button>
      </Card>
    )
  }

  if (knowsNtrp) {
    return (
      <Card className="max-w-lg mx-auto">
        <h1 className="text-2xl font-bold">{t("onboarding.ntrp_title")}</h1>
        <p className="mt-2 text-sm text-muted-foreground">{t("onboarding.ntrp_hint")}</p>
        <div className="mt-4 space-y-2">
          {NTRP_LEVELS.map((level) => (
            <button
              key={level}
              type="button"
              disabled={submitting}
              onClick={() => chooseNtrp(level)}
              className="w-full text-left px-4 py-3 rounded border border-input hover:border-primary hover:bg-secondary disabled:opacity-50"
            >
              <span className="font-semibold tabular-nums">{t("levels.ntrp", { level })}</span>
              <span className="block text-sm text-muted-foreground">{t(`levels.desc_${level.replace(".", "")}`)}</span>
            </button>
          ))}
        </div>
        <ErrorBanner message={error} />
        <p className="mt-3 text-xs text-muted-foreground">{t("onboarding.ntrp_note")}</p>
        <div className="mt-4 flex flex-wrap items-center justify-between gap-3 text-sm">
          <Button variant="ghost" onClick={() => setKnowsNtrp(false)} disabled={submitting}>{t("onboarding.ntrp_unknown")}</Button>
          <button type="button" className="text-muted-foreground hover:underline" onClick={skip} disabled={submitting}>
            {t("onboarding.skip")}
          </button>
        </div>
      </Card>
    )
  }

  const question = QUESTIONS[step]

  return (
    <Card className="max-w-lg mx-auto">
      <p className="text-xs text-muted-foreground">
        {t("onboarding.step", { current: step + 1, total: QUESTIONS.length })}
      </p>
      <h1 className="text-2xl font-bold mt-1">{t("onboarding.title")}</h1>
      <p className="mt-2 text-sm text-muted-foreground">{t("onboarding.subtitle")}</p>

      <h2 className="font-semibold mt-6">{t(`onboarding.q.${question.key}`)}</h2>
      <div className="mt-3 space-y-2">
        {question.options.map((option) => (
          <button
            key={option}
            type="button"
            disabled={submitting}
            onClick={() => choose(option)}
            className="w-full text-left px-4 py-3 rounded border border-input hover:border-primary hover:bg-secondary disabled:opacity-50"
          >
            {t(`onboarding.a.${option}`)}
          </button>
        ))}
      </div>

      <ErrorBanner message={error} />

      <div className="mt-6 flex items-center justify-between text-sm">
        <div className="flex gap-4">
          <button type="button" className="text-muted-foreground hover:underline" onClick={() => (step > 0 ? setStep(step - 1) : setKnowsNtrp(true))}>
            {t("onboarding.back")}
          </button>
          <button type="button" className="text-muted-foreground hover:underline" onClick={skip} disabled={submitting}>
            {t("onboarding.skip")}
          </button>
        </div>
        <Link to="/rating" className="text-hot-text hover:underline">{t("onboarding.why_link")}</Link>
      </div>
    </Card>
  )
}
