import { useEffect, useState } from "react"
import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { getLegal, type LegalDocument, type LegalId, unwrapError } from "../api"
import { ErrorBanner } from "../components/ui"

// The terms of use or the privacy policy, public — the stores link here, and
// anybody deciding whether to sign up should be able to read them first.
export default function LegalPage({ id }: { id: LegalId }) {
  const { t, i18n } = useTranslation()
  const [doc, setDoc] = useState<LegalDocument | null>(null)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    getLegal(id, i18n.resolvedLanguage).then(setDoc).catch((e) => setError(unwrapError(e).message))
  }, [id, i18n.resolvedLanguage])

  if (!doc) return <div className="max-w-2xl mx-auto"><ErrorBanner message={error} /><p className="text-muted-foreground">{t("common.loading")}</p></div>
  const date = new Date(doc.version).toLocaleDateString(i18n.resolvedLanguage, { day: "numeric", month: "long", year: "numeric" })
  return (
    <article className="max-w-2xl mx-auto">
      <h1 className="text-2xl font-bold">{doc.title}</h1>
      <p className="text-sm text-muted-foreground mt-1">{t("legal.version", { date })}</p>
      {doc.sections.map((s) => (
        <section key={s.heading} className="mt-6">
          <h2 className="text-lg font-semibold">{s.heading}</h2>
          {s.paragraphs.map((p, i) => <p key={i} className="mt-2 text-sm leading-relaxed">{p}</p>)}
        </section>
      ))}
      <p className="mt-8 text-sm">
        <Link to={id === "terms" ? "/privacy" : "/terms"} className="text-hot-text hover:underline">
          {t(id === "terms" ? "legal.privacy" : "legal.terms")}
        </Link>
      </p>
    </article>
  )
}
