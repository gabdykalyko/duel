import { Text } from "react-native"
import { useTranslation } from "react-i18next"
import type { CourtRegular } from "../lib/api"
import Glyph from "./Glyph"

// «Завсегдатай корта» — on a profile, next to turn-up: a title for coming, not
// for winning.
export default function CourtRegularBadge({ regular }: { regular: CourtRegular }) {
  const { t } = useTranslation()
  return (
    <Text style={{ fontSize: 12, color: "#b45309", fontWeight: "600" }}>
      <Glyph name="star" size={12} color="#b45309" /> {t("players.regular_at", { court: regular.label })}
      <Text style={{ fontWeight: "400", color: "#71717a" }}> · {t("players.regular_at_hint", { count: regular.matches })}</Text>
    </Text>
  )
}
