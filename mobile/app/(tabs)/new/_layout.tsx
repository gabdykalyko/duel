import { useTranslation } from "react-i18next"
import TabStack from "../../../components/TabStack"

export default function Layout() {
  const { t } = useTranslation()
  return <TabStack title={t("sections.challenge")} />
}
