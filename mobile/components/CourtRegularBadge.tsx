import { Text } from "./Text"
import { useTranslation } from "react-i18next"
import type { CourtRegular } from "../lib/api"
import Glyph from "./Glyph"
import { usePalette } from "../lib/theme"

// «Завсегдатай корта» — on a profile, next to turn-up: a title for coming, not
// for winning.
export default function CourtRegularBadge({ regular }: { regular: CourtRegular }) {
  const colors = usePalette()
  const { t } = useTranslation()
  return (
    <Text style={{ fontSize: 12, color: colors.hotText, fontWeight: "600" }}>
      <Glyph name="star" size={12} color={colors.hotText} /> {t("players.regular_at", { court: regular.label })}
      <Text style={{ fontWeight: "400", color: colors.muted }}> · {t("players.regular_at_hint", { count: regular.matches })}</Text>
    </Text>
  )
}
