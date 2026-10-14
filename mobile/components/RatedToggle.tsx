import { Switch, Text, View } from "react-native"
import { useTranslation } from "react-i18next"

// "On the rating" or just a game. Chosen before the game and fixed once sent,
// so a loss cannot turn friendly afterwards.
export default function RatedToggle({ value, onChange }: { value: boolean; onChange: (v: boolean) => void }) {
  const { t } = useTranslation()
  return (
    <View style={{ flexDirection: "row", alignItems: "center", gap: 10, marginVertical: 8 }}>
      <Switch value={value} onValueChange={onChange} />
      <View style={{ flex: 1 }}>
        <Text style={{ fontWeight: "600" }}>{t("rated.label")}</Text>
        <Text style={{ fontSize: 12, color: "#71717a" }}>{t(value ? "rated.hint_on" : "rated.hint_off")}</Text>
      </View>
    </View>
  )
}
