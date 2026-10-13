import { useTranslation } from "react-i18next"
import { Button } from "./ui"
import { Calendar } from "@/components/ui/calendar"
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover"
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select"
import { enUS, kk, ru } from "date-fns/locale"
import { CalendarIcon } from "lucide-react"

const DATE_LOCALES = { ru, kk, en: enUS }

// Courts here are booked on the half hour, and the two slots people actually
// want — after work and late evening — are exactly the ones a row of even
// hours left out.
const SLOTS = Array.from({ length: (23 - 6) * 2 + 1 }, (_, i) => {
  const minutes = 6 * 60 + i * 30
  return { h: Math.floor(minutes / 60), m: minutes % 60 }
})
const slotValue = (h: number, m: number) => `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}`

const startOfToday = () => {
  const d = new Date()
  d.setHours(0, 0, 0, 0)
  return d
}

// A native datetime field renders a different control in every browser, and
// in some none at all, so the date comes from a calendar we control.
export default function WhenPicker({
  date,
  onDateChange,
  time,
  onTimeChange,
  clearable = false,
  maxDays,
}: {
  date: Date | undefined
  onDateChange: (d: Date | undefined) => void
  time: string
  onTimeChange: (t: string) => void
  /** Offer a way back to "no time set" — for forms where that is a real answer. */
  clearable?: boolean
  /** How far ahead the calendar goes; open-ended when absent. */
  maxDays?: number
}) {
  const { t, i18n } = useTranslation()
  const lang = i18n.resolvedLanguage || "ru"

  const lastDay = maxDays === undefined ? undefined : (() => {
    const d = startOfToday()
    d.setDate(d.getDate() + maxDays)
    return d
  })()

  return (
    <div className="flex flex-wrap gap-2">
      <Popover>
        <PopoverTrigger asChild>
          <Button type="button" variant="outline" className="justify-start font-normal min-w-52">
            <CalendarIcon className="size-4 opacity-60" />
            {date
              ? date.toLocaleDateString(lang, { weekday: "short", day: "numeric", month: "long" })
              : t("challenges.pick_date")}
          </Button>
        </PopoverTrigger>
        <PopoverContent className="w-auto p-0" align="start">
          <Calendar
            mode="single"
            required={false}
            selected={date}
            onSelect={onDateChange}
            autoFocus
            locale={DATE_LOCALES[lang as keyof typeof DATE_LOCALES] ?? ru}
            // No arranging a game in the past.
            disabled={lastDay ? [{ before: startOfToday() }, { after: lastDay }] : { before: startOfToday() }}
            startMonth={startOfToday()}
            endMonth={lastDay}
          />
        </PopoverContent>
      </Popover>

      <Select value={time} onValueChange={onTimeChange}>
        <SelectTrigger className="w-32">
          <SelectValue placeholder={t("challenges.pick_time")} />
        </SelectTrigger>
        <SelectContent>
          {SLOTS.map(({ h, m }) => (
            <SelectItem key={slotValue(h, m)} value={slotValue(h, m)} className="tabular-nums">
              {slotValue(h, m)}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>

      {clearable && (date || time) && (
        <Button
          type="button"
          variant="ghost"
          onClick={() => {
            onDateChange(undefined)
            onTimeChange("")
          }}
        >
          {t("challenges.clear_when")}
        </Button>
      )}
    </div>
  )
}
