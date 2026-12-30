import { useState } from "react"
import { Modal, Platform, StyleSheet, View } from "react-native"
import { Pressable } from "./Pressable"
import { Text } from "./Text"
import DateTimePicker, { type DateTimePickerEvent } from "@react-native-community/datetimepicker"
import { useTranslation } from "react-i18next"
import { useStyles, type Palette } from "../lib/theme"
import { chosenWhen, defaultWhen } from "../lib/when"

// A week of chips could not express "next Saturday" or 19:00, and those are
// most of the games. The platform's own calendar can.
export default function WhenField({
  value,
  onChange,
  maxDate,
}: {
  value: Date | null
  onChange: (d: Date | null) => void
  maxDate?: Date
}) {
  const styles = useStyles(makeStyles)
  const { t, i18n } = useTranslation()
  const lang = i18n.resolvedLanguage || "ru"
  const [picking, setPicking] = useState<"date" | "time" | null>(null)
  // What the picker opened on, so "Done" can keep it untouched.
  const [offered, setOffered] = useState(() => defaultWhen())
  const open = (mode: "date" | "time") => {
    setOffered(value ?? defaultWhen())
    setPicking(mode)
  }
  const done = () => {
    onChange(chosenWhen(value, offered))
    setPicking(null)
  }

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
        <Pressable style={styles.field} onPress={() => open("date")}>
          <Text style={value ? styles.fieldValue : styles.fieldPlaceholder}>
            {value
              ? value.toLocaleDateString(lang, { weekday: "short", day: "numeric", month: "long" })
              : t("challenges.pick_date", { defaultValue: "Pick a date" })}
          </Text>
        </Pressable>
        <Pressable style={[styles.field, { flex: 0, minWidth: 92 }]} onPress={() => open("time")}>
          <Text style={value ? styles.fieldValue : styles.fieldPlaceholder}>
            {value
              ? value.toLocaleTimeString(lang, { hour: "2-digit", minute: "2-digit" })
              : t("challenges.pick_time", { defaultValue: "Time" })}
          </Text>
        </Pressable>
      </View>

      {picking !== null && (Platform.OS === "ios" ? (
        <Modal transparent animationType="slide" visible onRequestClose={() => setPicking(null)}>
          <Pressable style={styles.sheetBackdrop} onPress={() => setPicking(null)} accessibilityLabel={t("common.cancel")} />
          <View style={styles.sheet}>
            <DateTimePicker
              value={value ?? offered}
              mode={picking}
              display={picking === "date" ? "inline" : "spinner"}
              minimumDate={picking === "date" ? new Date() : undefined}
              maximumDate={picking === "date" ? maxDate : undefined}
              locale={lang}
              onChange={onPicked}
            />
            <Pressable style={styles.primaryBtn} onPress={done}>
              <Text style={styles.primaryBtnText}>{t("common.done", { defaultValue: "Done" })}</Text>
            </Pressable>
          </View>
        </Modal>
      ) : (
        <DateTimePicker
          value={value ?? offered}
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
