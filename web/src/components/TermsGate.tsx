import { useState } from "react"
import { Link, useLocation } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { acceptTerms, getLegal, unwrapError } from "../api"
import { useAuth } from "../auth"
import { Button, Card, ErrorBanner } from "./ui"

// When the terms changed since this player accepted them, nothing else until
// they accept the new version (the API records which).
export default function TermsGate() {
  const { t } = useTranslation()
  const { user, refresh } = useAuth()
  const { pathname } = useLocation()
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  // The documents themselves stay readable behind it.
  if (!user || user.terms_current || pathname === "/terms" || pathname === "/privacy") return null

  const accept = async () => {
    setBusy(true)
    setError(null)
    try {
      const doc = await getLegal("terms")
      await acceptTerms(doc.version)
      await refresh()
    } catch (e) {
      setError(unwrapError(e).message)
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 bg-black/50 flex items-center justify-center p-4" role="dialog" aria-modal="true">
      <Card className="max-w-md w-full">
        <h2 className="text-lg font-bold">{t("legal.updated_title")}</h2>
        <p className="text-sm mt-2">{t("legal.updated_body")}</p>
        <p className="text-sm mt-3 flex flex-wrap gap-x-4">
          <Link to="/terms" className="text-hot-text hover:underline">{t("legal.terms")}</Link>
          <Link to="/privacy" className="text-hot-text hover:underline">{t("legal.privacy")}</Link>
        </p>
        <ErrorBanner message={error} />
        <Button className="w-full mt-4" disabled={busy} onClick={accept}>{t("legal.accept")}</Button>
      </Card>
    </div>
  )
}
