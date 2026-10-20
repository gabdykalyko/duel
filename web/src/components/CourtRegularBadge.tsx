import { useTranslation } from "react-i18next"
import type { CourtRegular } from "../api"
import { Star } from "lucide-react"

// «Завсегдатай корта» — on a profile, next to turn-up: a title for coming, not
// for winning.
export default function CourtRegularBadge({ regular }: { regular: CourtRegular }) {
  const { t } = useTranslation()
  return (
    <span
      className="text-amber-700 dark:text-amber-400 font-medium"
      title={t("players.regular_at_hint", { count: regular.matches })}
    >
      <Star className="inline size-[1em] -mt-0.5 mr-1" aria-hidden="true" />{t("players.regular_at", { court: regular.label })}
    </span>
  )
}
