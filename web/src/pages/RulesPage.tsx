import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { Card } from "../components/ui"

interface Section {
  title: string
  body: string
}

export default function RulesPage() {
  const { t } = useTranslation()
  const sections = t("rules.sections", { returnObjects: true }) as Section[]

  return (
    <div className="max-w-2xl mx-auto space-y-4">
      <div>
        <h1 className="text-[28px] font-semibold tracking-tight">{t("rules.title")}</h1>
        <p className="mt-2 text-muted-foreground leading-relaxed">{t("rules.lead")}</p>
      </div>

      {Array.isArray(sections) &&
        sections.map((section, i) => (
          <Card key={section.title}>
            <div className="flex gap-3">
              <span className="text-muted-foreground tabular-nums text-sm mt-0.5">{i + 1}</span>
              <div>
                <h2 className="font-semibold">{section.title}</h2>
                <p className="mt-1 text-sm text-muted-foreground leading-relaxed">{section.body}</p>
              </div>
            </div>
          </Card>
        ))}

      <Link to="/rating" className="inline-block text-sm text-primary hover:underline">
        {t("rules.rating_link")}
      </Link>
    </div>
  )
}
