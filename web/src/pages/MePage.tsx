import { useEffect, useState } from "react"
import type { ChangeEvent, FormEvent } from "react"
import { Link, useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { useAuth } from "../auth"
import { deletePhoto, listCities, listMatches, unwrapError, updateMe, uploadPhoto, type User, type CityOption } from "../api"
import { Button, Card, ErrorBanner, Input, Textarea } from "../components/ui"
import WriteToDeveloper from "../components/WriteToDeveloper"
import RecapCard from "../components/RecapCard"
import MyCourts from "../components/MyCourts"
import CourtRegularBadge from "../components/CourtRegularBadge"
import Avatar from "../components/Avatar"
import { FooterLinks } from "../components/Layout"
import { useChangelogUnseen } from "../lib/changelog"
import { ntrpText, fmtRating } from "../lib/ntrp"

export default function MePage() {
  const { t, i18n } = useTranslation()
  const [copied, setCopied] = useState(false)
  const [cities, setCities] = useState<CityOption[]>([])
  const [awaiting, setAwaiting] = useState(0)

  useEffect(() => {
    listCities().then((res) => setCities(res.cities)).catch(() => setCities([]))
  }, [])

  // A reported match counts for nothing until the opponent answers, so a
  // profile that only says "0 matches" reads as though the game never happened.
  useEffect(() => {
    listMatches()
      .then((ms) => setAwaiting(ms.filter((m) => m.status === "reported").length))
      .catch(() => setAwaiting(0))
  }, [])
  const { user, refresh } = useAuth()
  const [editing, setEditing] = useState(false)
  const [form, setForm] = useState({
    first_name: user?.first_name || "",
    last_name: user?.last_name || "",
    city: user?.city || "",
    district: user?.district || "",
    bio: user?.bio || "",
    phone: user?.phone || "",
    locale: user?.locale || "ru",
  })
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  if (!user) return null

  const onSave = async (e: FormEvent) => {
    e.preventDefault()
    setSaving(true)
    setError(null)
    try {
      await updateMe(form)
      await refresh()
      if (form.locale !== i18n.resolvedLanguage) i18n.changeLanguage(form.locale)
      setEditing(false)
    } catch (err) {
      setError(unwrapError(err).message)
    } finally {
      setSaving(false)
    }
  }

  const onPhoto = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return
    try {
      await uploadPhoto(file)
      await refresh()
    } catch (err) {
      setError(unwrapError(err).message)
    }
  }

  const onRemovePhoto = async () => {
    await deletePhoto()
    await refresh()
  }

  return (
    <div className="max-w-2xl mx-auto space-y-4">
      <Card>
        <div className="flex items-start gap-4">
          <Avatar user={user} size={88} />
          <div className="flex-1 min-w-0">
            <h1 className="text-[22px] font-bold leading-tight break-words">{user.full_name || (user.telegram_username ? `@${user.telegram_username}` : "—")}</h1>
            {user.telegram_username && <p className="text-muted-foreground text-sm">Telegram: @{user.telegram_username}</p>}
            {user.city && <p className="text-sm text-muted-foreground mt-1">{user.city}{user.district && `, ${user.district}`}</p>}
            <div className="mt-3 flex flex-wrap gap-2">
              <label className="inline-flex items-center h-9 text-sm font-medium px-4 rounded-lg bg-secondary hover:bg-secondary/80 cursor-pointer">
                {t("me.upload_photo")}
                <input type="file" accept="image/*" onChange={onPhoto} className="hidden" />
              </label>
              {user.photo_url && (
                <Button variant="ghost" onClick={onRemovePhoto}>
                  {t("me.remove_photo")}
                </Button>
              )}
              <Button variant="ghost" onClick={() => setEditing(!editing)}>
                {editing ? t("me.cancel") : t("me.edit")}
              </Button>
            </div>
          </div>
        </div>
        {user.bio && !editing && <p className="mt-4 text-sm whitespace-pre-wrap">{user.bio}</p>}
      </Card>

      {editing && (
        <Card>
          <form onSubmit={onSave} className="space-y-3">
            <Input label={t("auth.first_name")} value={form.first_name} onChange={(e) => setForm({ ...form, first_name: e.target.value })} />
            <Input label={t("auth.last_name")} value={form.last_name} onChange={(e) => setForm({ ...form, last_name: e.target.value })} />
            <label className="block">
              <span className="block text-sm font-medium mb-1.5">{t("auth.city")}</span>
              <select
                value={form.city}
                onChange={(e) => setForm({ ...form, city: e.target.value })}
                className="w-full h-9 px-3 rounded-lg border border-input bg-background text-sm outline-none focus-visible:ring-3 focus-visible:ring-ring/50"
              >
                <option value="">—</option>
                {cities.map((c) => (
                  <option key={c.value} value={c.value}>{c.label}</option>
                ))}
              </select>
            </label>
            <Input label={t("me.district")} value={form.district} onChange={(e) => setForm({ ...form, district: e.target.value })} />
            <Input label={t("me.phone")} value={form.phone} onChange={(e) => setForm({ ...form, phone: e.target.value })} />
            <Textarea label={t("me.bio")} value={form.bio} onChange={(e) => setForm({ ...form, bio: e.target.value })} />
            <ErrorBanner message={error} />
            <Button type="submit" disabled={saving}>
              {saving ? t("common.loading") : t("me.save")}
            </Button>
          </form>
        </Card>
      )}

      <PrivacyCard user={user} onChange={refresh} />

      <Card>
        <h2 className="heading text-lg mb-3">{t("me.ratings")}</h2>
        {user.ratings.length === 0 ? (
          <p className="text-muted-foreground text-sm">{t("me.no_ratings")}</p>
        ) : (
          <div className="space-y-2">
            <div className="flex items-center gap-4 flex-wrap">
              <Link to="/rating" className="text-sm font-medium text-hot-text hover:underline">
                {t("rating.title")}
              </Link>
              <button
                type="button"
                className="text-sm font-medium text-hot-text hover:underline"
                onClick={async () => {
                  await navigator.clipboard.writeText(`${window.location.origin}/i/${user.invite_token}`)
                  setCopied(true)
                }}
              >
                {copied ? t("invite.copied") : t("invite.copy")}
              </button>
            </div>
            {user.turnout.attended + user.turnout.missed > 0 && (
              <p className="text-xs text-muted-foreground" title={t("players.turnout_hint")}>
                {t("players.turnout", { attended: user.turnout.attended, total: user.turnout.attended + user.turnout.missed })}
              </p>
            )}
            {user.regular_at.length > 0 && (
              <p className="flex flex-wrap gap-x-4 text-xs">
                {user.regular_at.map((r) => <CourtRegularBadge key={r.court_id} regular={r} />)}
              </p>
            )}
            {user.ratings.map((r) => (
              <div key={r.id} className="flex justify-between items-center py-2 border-b border-border last:border-0">
                <div>
                  <div className="font-medium">{r.sport_name}</div>
                  <div className="text-xs text-muted-foreground">
                    {t("leaderboard.matches_count", { count: r.matches_played })}
                    {r.matches_played > 0 && <> · {t("players.reliability", { pct: r.reliability })}</>}
                  </div>
                </div>
                <div className="text-right">
                  {r.provisional ? (
                    <>
                      <div className="text-lg font-medium text-muted-foreground">{t("rating.calibrating")}</div>
                      <div className="text-xs text-muted-foreground">
                        {t("rating.calibrating_hint_self", { count: r.matches_to_calibrate })}
                      </div>
                      {awaiting > 0 && (
                        <div className="text-xs text-hot-text mt-1">
                          {t("matches.awaiting_confirmation", { count: awaiting })}
                        </div>
                      )}
                    </>
                  ) : (
                    <div className="num font-extrabold text-[28px] leading-none">{fmtRating(r.score)}</div>
                  )}
                  {r.provisional && r.ntrp && <div className="text-xs font-semibold text-hot-text text-right">{ntrpText(t, r.ntrp, r.provisional)}</div>}
                </div>
              </div>
            ))}
          </div>
        )}
      </Card>

      <RecapCard />
      <MyCourts city={user.city} />

      <Card>
        <h2 className="text-lg font-bold mb-1">{t("support.title")}</h2>
        <p className="text-sm text-muted-foreground mb-3">{t("support.lead")}</p>
        <WriteToDeveloper className="inline-flex items-center h-9 px-4 rounded-md bg-primary text-primary-foreground text-sm font-medium hover:opacity-90">
          {t("support.button")}
        </WriteToDeveloper>
      </Card>

      <PhoneLinks />
      <DeleteAccountCard />
    </div>
  )
}

// A phone has no footer and no header room once signed in, so the language,
// signing out and the footer's links live here.
function PhoneLinks() {
  const { t, i18n } = useTranslation()
  const { logout } = useAuth()
  const navigate = useNavigate()
  const unseen = useChangelogUnseen()
  return (
    <Card className="sm:hidden space-y-4">
      <div className="flex items-center justify-between gap-3">
        <span className="text-sm font-medium">{t("me.language")}</span>
        <div className="flex gap-1" role="radiogroup" aria-label={t("me.language")}>
          {(["ru", "kk", "en"] as const).map((l) => (
            <button
              key={l}
              type="button"
              role="radio"
              aria-checked={i18n.resolvedLanguage === l}
              onClick={() => i18n.changeLanguage(l)}
              className={`h-9 px-3 rounded-full text-sm font-semibold border ${i18n.resolvedLanguage === l ? "bg-foreground text-background border-foreground" : "border-border text-muted-foreground"}`}
            >
              {l.toUpperCase()}
            </button>
          ))}
        </div>
      </div>
      <nav className="flex flex-wrap gap-x-4 gap-y-2 text-sm text-muted-foreground">
        <FooterLinks unseen={unseen} signedIn />
      </nav>
      <Button
        variant="outline"
        className="w-full h-10"
        onClick={async () => {
          await logout()
          navigate("/login")
        }}
      >
        {t("nav.logout")}
      </Button>
    </Card>
  )
}

// Out of the way at the bottom, behind a confirm, and then immediate: the
// stores ask for in-app deletion, and so does anyone who wants to leave.
function DeleteAccountCard() {
  const { t } = useTranslation()
  const { deleteAccount } = useAuth()
  const navigate = useNavigate()
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)

  const onDelete = async () => {
    if (!confirm(t("me.delete_confirm"))) return
    setBusy(true)
    setError(null)
    try {
      await deleteAccount()
      navigate("/", { replace: true })
    } catch (err) {
      setError(unwrapError(err).message)
      setBusy(false)
    }
  }

  return (
    <Card>
      <h2 className="text-lg font-bold mb-2">{t("me.delete_title")}</h2>
      <p className="text-sm text-muted-foreground mb-3">{t("me.delete_lead")}</p>
      <ErrorBanner message={error} />
      <Button variant="danger" onClick={onDelete} disabled={busy}>
        {busy ? t("common.loading") : t("me.delete_button")}
      </Button>
    </Card>
  )
}

function PrivacyCard({ user, onChange }: { user: User; onChange: () => Promise<void> }) {
  const { t } = useTranslation()
  const toggle = async (field: keyof User, value: boolean) => {
    await updateMe({ [field]: value } as Partial<User>)
    await onChange()
  }
  const Row = ({ field, label, hint }: { field: keyof User; label: string; hint?: string }) => (
    <label className="flex items-start justify-between gap-4 py-2">
      <div className="flex-1">
        <div className="text-sm font-medium">{label}</div>
        {hint && <div className="text-xs text-muted-foreground mt-0.5">{hint}</div>}
      </div>
      <input
        type="checkbox"
        checked={Boolean(user[field])}
        onChange={(e) => toggle(field, e.target.checked)}
        className="mt-1 w-5 h-5 accent-primary"
      />
    </label>
  )
  return (
    <Card>
      <h2 className="text-lg font-bold mb-2">{t("privacy.title")}</h2>
      <Row field="show_in_leaderboard" label={t("privacy.show_in_leaderboard")} />
      <Row field="show_full_name" label={t("privacy.show_full_name")} hint={t("privacy.show_full_name_hint")} />
      <Row field="show_city" label={t("privacy.show_city")} />
      <Row field="show_district" label={t("privacy.show_district")} />
      <Row field="show_phone_to_opponents" label={t("privacy.show_phone_to_opponents")} hint={t("privacy.show_phone_to_opponents_hint")} />
    </Card>
  )
}
