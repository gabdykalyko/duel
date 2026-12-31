import { useTranslation } from "react-i18next"
import TabStack from "../../../components/TabStack"

export default function Layout() {
  const { t } = useTranslation()
  // An ordinary title here: the large one stayed put while the table scrolled
  // under it (docs/decisions.md).
  return <TabStack title={t("sections.rating")} largeTitle={false} />
}
