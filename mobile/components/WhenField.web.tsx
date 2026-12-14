import { useTranslation } from "react-i18next"
import { Pressable, View } from "react-native"
import { Text } from "./Text"
import { usePalette } from "../lib/theme"

// The web build's date and time: the browser's own inputs. The phone's picker
// (@react-native-community/datetimepicker) renders nothing on the web, which
// left a posting or a challenge with no way to set a time (WhenField.tsx).

const pad = (n: number) => String(n).padStart(2, "0")
const dateValue = (d: Date | null) => (d ? `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}` : "")
const timeValue = (d: Date | null) => (d ? `${pad(d.getHours())}:${pad(d.getMinutes())}` : "")

// Same first offer as the phone: tomorrow at 19:00, when Almaty's courts book.
function defaultWhen() {
  const d = new Date()
  d.setDate(d.getDate() + 1)
  d.setHours(19, 0, 0, 0)
  return d
}

export default function WhenField({
  value,
  onChange,
  clearable = false,
  maxDate,
}: {
  value: Date | null
  onChange: (d: Date | null) => void
  clearable?: boolean
  maxDate?: Date
}) {
  const colors = usePalette()
  const { t } = useTranslation()

  const input = {
    flex: 1,
    minWidth: 0,
    minHeight: 44,
    boxSizing: "border-box" as const,
    border: `1px solid ${colors.line}`,
    borderRadius: 10,
    padding: "10px 12px",
    background: colors.surface,
    color: value ? colors.text : colors.muted,
    font: "inherit",
    fontSize: 14,
    colorScheme: "light dark",
  }

  const setDate = (text: string) => {
    if (!text) return
    const [y, m, d] = text.split("-").map(Number)
    const next = new Date(value ?? defaultWhen())
    next.setFullYear(y, m - 1, d)
    onChange(next)
  }

  const setTime = (text: string) => {
    if (!text) return
    const [h, min] = text.split(":").map(Number)
    const next = new Date(value ?? defaultWhen())
    next.setHours(h, min, 0, 0)
    onChange(next)
  }

  return (
    <View style={{ flexDirection: "row", gap: 8, alignItems: "center" }}>
      <input
        type="date"
        aria-label={t("challenges.pick_date")}
        value={dateValue(value)}
        min={dateValue(new Date())}
        max={maxDate ? dateValue(maxDate) : undefined}
        onChange={(e) => setDate(e.target.value)}
        style={input}
      />
      <input
        type="time"
        aria-label={t("challenges.pick_time")}
        step={900}
        value={timeValue(value)}
        onChange={(e) => setTime(e.target.value)}
        style={{ ...input, flex: "0 0 112px" }}
      />
      {clearable && value && (
        <Pressable onPress={() => onChange(null)} hitSlop={8}>
          <Text style={{ color: colors.muted, fontSize: 13 }}>{t("challenges.clear_when")}</Text>
        </Pressable>
      )}
    </View>
  )
}
