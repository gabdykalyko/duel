import { Link } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { Button, Card } from "../components/ui"

interface Slide {
  title: string
  body: string
}

// Invented players, on purpose. A preview built out of famous names would imply
// they are members, which is neither true nor ours to imply — and for someone in
// Almaty a familiar local name sells "an opponent near me" better anyway.
const PREVIEW = [
  { rank: 1, name: "Данияр К.", district: "Медеуский", score: 1812 },
  { rank: 2, name: "Айгуль С.", district: "Бостандыкский", score: 1740 },
  { rank: 3, name: "Тимур Ж.", district: "Алмалинский", score: 1685 },
  { rank: null, name: "Аружан Б.", district: "Бостандыкский", score: null },
]

export default function WelcomePage() {
  const { t } = useTranslation()
  const slides = t("welcome.slides", { returnObjects: true }) as Slide[]

  return (
    <div className="max-w-3xl mx-auto space-y-6">
      <div className="text-center pt-4">
        <h1 className="text-4xl font-bold tracking-tight">{t("welcome.headline")}</h1>
        <p className="mt-2 text-lg text-zinc-600 dark:text-zinc-400">{t("welcome.sub")}</p>
        <div className="mt-5 flex gap-3 justify-center">
          <Link to="/signup"><Button>{t("welcome.cta")}</Button></Link>
          <Link to="/login"><Button variant="ghost">{t("welcome.have_account")}</Button></Link>
        </div>
      </div>

      <Card>
        <p className="text-xs uppercase tracking-wide text-zinc-500 mb-3">{t("welcome.preview_label")}</p>
        <table className="w-full text-sm">
          <tbody>
            {PREVIEW.map((row) => (
              <tr key={row.name} className="border-t border-zinc-100 dark:border-zinc-800 first:border-0">
                <td className="py-2 w-8 text-zinc-400">{row.rank ?? "—"}</td>
                <td className="py-2 font-medium">{row.name}</td>
                <td className="py-2 text-zinc-500">{row.district}</td>
                <td className="py-2 text-right font-semibold">
                  {row.score ?? <span className="text-zinc-400 font-normal">{t("rating.calibrating")}</span>}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        <p className="mt-3 text-xs text-zinc-500">{t("welcome.why_account")}</p>
      </Card>

      <div className="grid gap-4 sm:grid-cols-3">
        {Array.isArray(slides) &&
          slides.map((slide) => (
            <Card key={slide.title}>
              <h2 className="font-semibold">{slide.title}</h2>
              <p className="mt-1 text-sm text-zinc-600 dark:text-zinc-400">{slide.body}</p>
            </Card>
          ))}
      </div>

      <p className="text-center">
        <Link to="/rating" className="text-violet-600 hover:underline text-sm">{t("rating.title")}</Link>
      </p>
    </div>
  )
}
