import { useTranslation } from "react-i18next"

// "On the rating" or just a game. Chosen before the game and fixed once sent,
// so a loss cannot turn friendly afterwards.
export default function RatedToggle({ value, onChange }: { value: boolean; onChange: (v: boolean) => void }) {
  const { t } = useTranslation()
  return (
    <label className="flex items-start gap-2 text-sm cursor-pointer">
      <input type="checkbox" className="mt-1" checked={value} onChange={(e) => onChange(e.target.checked)} />
      <span>
        <span className="font-medium">{t("rated.label")}</span>
        <span className="block text-xs text-muted-foreground">{t(value ? "rated.hint_on" : "rated.hint_off")}</span>
      </span>
    </label>
  )
}
