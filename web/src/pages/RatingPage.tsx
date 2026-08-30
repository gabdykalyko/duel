import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { Card } from "../components/ui"

interface Section {
  title: string
  body: string
}

export default function RatingPage() {
  const { t } = useTranslation()
  // Written out in i18n.ts so all three languages stay side by side.
  const sections = t("rating.sections", { returnObjects: true }) as Section[]

  return (
    <div className="max-w-2xl mx-auto space-y-4">
      <Card>
        <h1 className="text-2xl font-bold">{t("rating.title")}</h1>
        <p className="mt-2 text-zinc-600 dark:text-zinc-400">{t("rating.intro")}</p>
      </Card>

      {sections.map((section) => (
        <Card key={section.title}>
          <h2 className="font-semibold">{section.title}</h2>
          <p className="mt-1 text-sm text-zinc-600 dark:text-zinc-400">{section.body}</p>
        </Card>
      ))}

      <Link to="/leaderboard" className="inline-block text-violet-600 hover:underline">
        {t("players.back_to_leaderboard")}
      </Link>
    </div>
  )
}
