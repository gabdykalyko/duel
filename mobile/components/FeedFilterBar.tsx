import { Pressable, ScrollView, Text, View } from "react-native"
import { useTranslation } from "react-i18next"
import type { Court, FeedFilters, FeedWhen } from "../lib/api"
import { filtersActive, NO_FILTERS } from "../lib/feedFilters"

const WHEN: FeedWhen[] = ["soon", "today", "tomorrow", "week"]

function Chip({ on, onPress, label, disabled }: { on: boolean; onPress: () => void; label: string; disabled?: boolean }) {
  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      accessibilityRole="button"
      accessibilityState={{ selected: on }}
      style={{
        paddingHorizontal: 12, paddingVertical: 6, borderRadius: 999, borderWidth: 1,
        borderColor: on ? "#7c3aed" : "#e4e4e7", backgroundColor: on ? "#7c3aed" : "#fff", opacity: disabled ? 0.6 : 1,
      }}
    >
      <Text style={{ fontSize: 13, color: on ? "#fff" : "#3f3f46" }}>{label}</Text>
    </Pressable>
  )
}

// "I want to play tonight": when, near me, which courts, my level — any
// together. The rules (and the distance) are the API's; this only asks.
export default function FeedFilterBar({ value, onChange, onNear, courts, locating }: {
  value: FeedFilters
  onChange: (f: FeedFilters) => void
  onNear: (on: boolean) => void
  courts: Court[]
  locating: boolean
}) {
  const { t } = useTranslation()
  const set = (patch: Partial<FeedFilters>) => onChange({ ...value, ...patch })
  const toggleCourt = (id: number) =>
    set({ courtIds: value.courtIds.includes(id) ? value.courtIds.filter((c) => c !== id) : [ ...value.courtIds, id ] })

  return (
    <View style={{ gap: 8, marginBottom: 8 }}>
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 8 }}>
        {WHEN.map((w) => (
          <Chip key={w} on={value.when === w} label={t(`feed.${w}`)} onPress={() => set({ when: value.when === w ? "" : w })} />
        ))}
      </ScrollView>
      <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: 8, alignItems: "center" }}>
        <Chip on={value.near !== null} disabled={locating} label={`📍 ${locating ? t("feed.locating") : t("feed.near")}`} onPress={() => onNear(value.near === null)} />
        <Chip on={value.levelMine} label={`⚖ ${t("feed.level_mine")}`} onPress={() => set({ levelMine: !value.levelMine })} />
        {courts.map((c) => (
          <Chip key={c.id} on={value.courtIds.includes(c.id)} label={c.name} onPress={() => toggleCourt(c.id)} />
        ))}
        {filtersActive(value) && (
          <Pressable onPress={() => onChange(NO_FILTERS)}>
            <Text style={{ fontSize: 13, color: "#71717a", paddingHorizontal: 4 }}>{t("feed.clear")}</Text>
          </Pressable>
        )}
      </ScrollView>
      {value.near && <Text style={{ fontSize: 12, color: "#71717a" }}>{t("feed.near_hint")}</Text>}
    </View>
  )
}
