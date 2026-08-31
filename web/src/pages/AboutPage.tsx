import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { Card } from "../components/ui"

interface Section {
  title: string
  body: string
}

export const TELEGRAM = "gabdykalyk"

export default function AboutPage() {
  const { t } = useTranslation()
  const sections = t("about.sections", { returnObjects: true }) as Section[]

  return (
    <div className="max-w-2xl mx-auto space-y-4">
      <div>
        <h1 className="text-[28px] font-semibold tracking-tight">{t("about.title")}</h1>
        <p className="mt-2 text-muted-foreground leading-relaxed">{t("about.lead")}</p>
      </div>

      {Array.isArray(sections) &&
        sections.map((section) => (
          <Card key={section.title}>
            <h2 className="font-semibold">{section.title}</h2>
            <p className="mt-1 text-sm text-muted-foreground leading-relaxed">{section.body}</p>
          </Card>
        ))}

      <Card>
        <h2 className="font-semibold">{t("about.contact_title")}</h2>
        <p className="mt-1 text-sm text-muted-foreground leading-relaxed">{t("about.contact_body")}</p>
        <a
          href={`https://t.me/${TELEGRAM}`}
          target="_blank"
          rel="noreferrer"
          className="inline-flex items-center gap-2 mt-3 h-9 px-4 rounded-lg bg-primary text-primary-foreground text-sm font-medium hover:bg-primary/90 transition-colors"
        >
          <svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
            <path d="M21.9 4.3 18.7 19.4c-.2 1-.9 1.3-1.7.8l-4.7-3.5-2.3 2.2c-.3.3-.5.5-1 .5l.4-4.9 9-8.1c.4-.3-.1-.5-.6-.2L6.7 13.1l-4.8-1.5c-1-.3-1-1 .2-1.5l18.6-7.2c.9-.3 1.6.2 1.3 1.4z" />
          </svg>
          {t("about.contact_cta")}
        </a>
      </Card>

      <div className="flex gap-4 text-sm">
        <Link to="/rules" className="text-primary hover:underline">{t("nav.rules")}</Link>
        <Link to="/rating" className="text-primary hover:underline">{t("rating.title")}</Link>
      </div>
    </div>
  )
}
