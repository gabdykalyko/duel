import { useEffect, useState } from "react"
import { useTranslation } from "react-i18next"
import { getChangelog, type ChangelogEntry } from "../api"
import { Card } from "../components/ui"
import { markChangelogSeen } from "../lib/changelog"
import WriteToDeveloper from "../components/WriteToDeveloper"

export default function WhatsNewPage() {
  const { t, i18n } = useTranslation()
  const [entries, setEntries] = useState<ChangelogEntry[] | null>(null)

  useEffect(() => {
    getChangelog(i18n.resolvedLanguage)
      .then((list) => {
        setEntries(list)
        if (list[0]) markChangelogSeen(list[0].id)
      })
      .catch(() => setEntries([]))
  }, [i18n.resolvedLanguage])

  return (
    <div className="max-w-2xl mx-auto">
      <h1 className="heading text-[26px]">{t("whats_new.title")}</h1>
      <p className="text-sm text-muted-foreground mt-1 mb-4">{t("whats_new.lead")}</p>
      {entries === null ? (
        <p className="text-muted-foreground">{t("common.loading")}</p>
      ) : (
        <div className="space-y-3">
          {entries.map((e) => (
            <Card key={e.id}>
              <p className="text-xs text-muted-foreground">
                {new Date(e.date).toLocaleDateString(i18n.resolvedLanguage || "ru", { day: "numeric", month: "long", year: "numeric" })}
              </p>
              <h2 className="font-semibold mt-1">{e.title}</h2>
              <p className="text-sm text-muted-foreground mt-1 leading-relaxed">{e.body}</p>
            </Card>
          ))}
        </div>
      )}
      <p className="text-sm text-muted-foreground mt-6">
        {t("whats_new.ask")}{" "}
        <WriteToDeveloper className="text-hot-text hover:underline">{t("support.title")}</WriteToDeveloper>
      </p>
    </div>
  )
}
