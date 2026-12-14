import { useEffect, useState } from "react"
import { useTranslation } from "react-i18next"
import { getFaq, type FaqItem } from "../api"
import { Card } from "../components/ui"
import WriteToDeveloper from "../components/WriteToDeveloper"

export default function FaqPage() {
  const { t, i18n } = useTranslation()
  const [items, setItems] = useState<FaqItem[] | null>(null)

  useEffect(() => {
    getFaq(i18n.resolvedLanguage).then(setItems).catch(() => setItems([]))
  }, [i18n.resolvedLanguage])

  return (
    <div className="max-w-2xl mx-auto">
      <h1 className="heading text-[26px]">{t("faq.title")}</h1>
      <p className="text-sm text-muted-foreground mt-1 mb-4">{t("faq.lead")}</p>
      {items === null ? (
        <p className="text-muted-foreground">{t("common.loading")}</p>
      ) : (
        <Card className="divide-y divide-border p-0">
          {items.map((q) => (
            <details key={q.id} id={q.id} className="group px-4 py-3">
              <summary className="cursor-pointer list-none font-medium flex justify-between gap-3">
                {q.question}
                <span className="text-muted-foreground transition-transform group-open:rotate-90">›</span>
              </summary>
              <p className="text-sm text-muted-foreground mt-2 leading-relaxed">{q.answer}</p>
            </details>
          ))}
        </Card>
      )}
      <p className="text-sm text-muted-foreground mt-6">
        {t("faq.not_found")}{" "}
        <WriteToDeveloper className="text-hot-text hover:underline">{t("support.title")}</WriteToDeveloper>
      </p>
    </div>
  )
}
