import { useTranslation } from "react-i18next"
import type { Court, FeedFilters, FeedWhen } from "../api"
import { filtersActive, NO_FILTERS } from "../lib/feedFilters"
import { MapPin, Scale } from "lucide-react"

const WHEN: FeedWhen[] = ["soon", "today", "tomorrow", "week"]

function Chip({ on, onClick, children, disabled }: { on: boolean; onClick: () => void; children: React.ReactNode; disabled?: boolean }) {
  return (
    <button
      type="button"
      disabled={disabled}
      onClick={onClick}
      aria-pressed={on}
      className={`shrink-0 inline-flex items-center gap-1 h-9 px-4 rounded-full text-sm font-semibold whitespace-nowrap border transition disabled:opacity-60 ${
        on ? "bg-foreground text-background border-foreground" : "border-border text-muted-foreground hover:text-foreground"
      }`}
    >
      {children}
    </button>
  )
}

// "I want to play tonight": when, near me, which courts, my level — any
// together. The rules (and the distance) are the API's; this only asks.
export default function FeedFilterBar({ value, onChange, onNear, courts, locating }: {
  value: FeedFilters
  onChange: (f: FeedFilters) => void
  /** Turning "near me" on needs a location, which the page asks for. */
  onNear: (on: boolean) => void
  courts: Court[]
  locating: boolean
}) {
  const { t } = useTranslation()
  const set = (patch: Partial<FeedFilters>) => onChange({ ...value, ...patch })
  const toggleCourt = (id: number) =>
    set({ courtIds: value.courtIds.includes(id) ? value.courtIds.filter((c) => c !== id) : [...value.courtIds, id] })

  return (
    <div className="space-y-2 mb-3">
      <div className="flex gap-2 overflow-x-auto no-scrollbar -mx-4 px-4">
        {WHEN.map((w) => (
          <Chip key={w} on={value.when === w} onClick={() => set({ when: value.when === w ? "" : w })}>{t(`feed.${w}`)}</Chip>
        ))}
      </div>
      <div className="flex gap-2 overflow-x-auto no-scrollbar -mx-4 px-4">
        <Chip on={value.near !== null} disabled={locating} onClick={() => onNear(value.near === null)}>
          <MapPin className="inline size-[1em] -mt-0.5 mr-1" aria-hidden="true" />{locating ? t("feed.locating") : t("feed.near")}
        </Chip>
        <Chip on={value.levelMine} onClick={() => set({ levelMine: !value.levelMine })}><Scale className="inline size-[1em] -mt-0.5 mr-1" aria-hidden="true" />{t("feed.level_mine")}</Chip>
        {courts.map((c) => (
          <Chip key={c.id} on={value.courtIds.includes(c.id)} onClick={() => toggleCourt(c.id)}>{c.name}</Chip>
        ))}
        {filtersActive(value) && (
          <button type="button" className="text-sm text-muted-foreground hover:underline whitespace-nowrap px-1" onClick={() => onChange(NO_FILTERS)}>
            {t("feed.clear")}
          </button>
        )}
      </div>
      {value.near && <p className="text-xs text-muted-foreground">{t("feed.near_hint")}</p>}
    </div>
  )
}
