import { useState } from "react"
import { Modal, Platform, StyleSheet, View } from "react-native"
import { Pressable } from "./Pressable"
import { Text } from "./Text"
import DateTimePicker, { type DateTimePickerEvent } from "@react-native-community/datetimepicker"
import { useTranslation } from "react-i18next"
import { usePalette, useStyles, type Palette } from "../lib/theme"

// A sensible first offer when the picker opens on nothing: tomorrow evening,
// which is when courts in Almaty actually get booked.
function defaultWhen() {
  const d = new Date()
  d.setDate(d.getDate() + 1)
  d.setHours(19, 0, 0, 0)
  return d
}

// A week of chips could not express "next Saturday" or 19:00, and those are
// most of the games. The platform's own calendar can.
export default function WhenField({
  value,
  onChange,
  clearable = false,
  maxDate,
}: {
  value: Date | null
  onChange: (d: Date | null) => void
  /** Offer a way back to "no time set" — for forms where that is a real answer. */
  clearable?: boolean
  maxDate?: Date
}) {
  const colors = usePalette()
  const styles = useStyles(makeStyles)
  const { t, i18n } = useTranslation()
  const lang = i18n.resolvedLanguage || "ru"
  const [picking, setPicking] = useState<"date" | "time" | null>(null)

  // Android hands back a dialog result and closes itself; iOS renders inline
  // and stays until it is dismissed.
  const onPicked = (event: DateTimePickerEvent, selected?: Date) => {
    if (Platform.OS === "android") setPicking(null)
    if (event.type === "dismissed" || !selected) return
    onChange(selected)
  }

  return (
    <>
      <View style={{ flexDirection: "row", gap: 8, alignItems: "center" }}>
        <Pressable style={styles.field} onPress={() => setPicking("date")}>
          <Text style={value ? styles.fieldValue : styles.fieldPlaceholder}>
            {value
              ? value.toLocaleDateString(lang, { weekday: "short", day: "numeric", month: "long" })
              : t("challenges.pick_date", { defaultValue: "Pick a date" })}
          </Text>
        </Pressable>
        <Pressable style={[styles.field, { flex: 0, minWidth: 92 }]} onPress={() => setPicking("time")}>
          <Text style={value ? styles.fieldValue : styles.fieldPlaceholder}>
            {value
              ? value.toLocaleTimeString(lang, { hour: "2-digit", minute: "2-digit" })
              : t("challenges.pick_time", { defaultValue: "Time" })}
          </Text>
        </Pressable>
        {clearable && value && (
          <Pressable onPress={() => onChange(null)} hitSlop={8}>
            <Text style={{ color: colors.muted, fontSize: 13 }}>{t("challenges.clear_when", { defaultValue: "Clear" })}</Text>
          </Pressable>
        )}
      </View>

      {picking !== null && (Platform.OS === "ios" ? (
        <Modal transparent animationType="slide" visible onRequestClose={() => setPicking(null)}>
          <Pressable style={styles.sheetBackdrop} onPress={() => setPicking(null)} accessibilityLabel={t("common.done")} />
          <View style={styles.sheet}>
            <DateTimePicker
              value={value ?? defaultWhen()}
              mode={picking}
              display={picking === "date" ? "inline" : "spinner"}
              minimumDate={picking === "date" ? new Date() : undefined}
              maximumDate={picking === "date" ? maxDate : undefined}
              locale={lang}
              onChange={onPicked}
            />
            <Pressable style={styles.primaryBtn} onPress={() => setPicking(null)}>
              <Text style={styles.primaryBtnText}>{t("common.done", { defaultValue: "Done" })}</Text>
            </Pressable>
          </View>
        </Modal>
      ) : (
        <DateTimePicker
          value={value ?? defaultWhen()}
          mode={picking}
          minimumDate={picking === "date" ? new Date() : undefined}
          maximumDate={picking === "date" ? maxDate : undefined}
          onChange={onPicked}
        />
      ))}
    </>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  field: { flex: 1, borderWidth: 1, borderColor: colors.line, borderRadius: 10, paddingHorizontal: 12, paddingVertical: 10, backgroundColor: colors.surface },
  fieldValue: { fontSize: 14, color: colors.text },
  fieldPlaceholder: { fontSize: 14, color: colors.muted },
  sheetBackdrop: { flex: 1, backgroundColor: "rgba(0,0,0,0.35)" },
  sheet: { backgroundColor: colors.surface, padding: 16, paddingBottom: 32, gap: 12, borderTopLeftRadius: 16, borderTopRightRadius: 16, maxHeight: "85%" },
  primaryBtn: { backgroundColor: colors.hot, padding: 12, borderRadius: 8, alignItems: "center" },
  primaryBtnText: { color: colors.hotInk, fontWeight: "600" },
})
