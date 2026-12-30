import { useEffect, useState, type ReactNode } from "react"
import { Keyboard, KeyboardAvoidingView, Modal, Platform, ScrollView, StyleSheet, View } from "react-native"
import { useTranslation } from "react-i18next"
import { Pressable } from "./Pressable"
import { Text } from "./Text"
import { useStyles, type Palette } from "../lib/theme"

// A form that slides up from the bottom and stays above the keyboard. The
// digit pad has no key to close it, so the sheet has its own "Done", and the
// buttons in `footer` never scroll out of reach.
export default function BottomSheet({
  onRequestClose,
  onBackdrop,
  footer,
  children,
}: {
  onRequestClose: () => void
  /** A tap outside with no keyboard up; leave out to keep what was typed. */
  onBackdrop?: () => void
  footer: ReactNode
  children: ReactNode
}) {
  const styles = useStyles(makeStyles)
  const { t } = useTranslation()
  const [typing, setTyping] = useState(false)

  useEffect(() => {
    const shown = Keyboard.addListener(Platform.OS === "ios" ? "keyboardWillShow" : "keyboardDidShow", () => setTyping(true))
    const hidden = Keyboard.addListener(Platform.OS === "ios" ? "keyboardWillHide" : "keyboardDidHide", () => setTyping(false))
    return () => { shown.remove(); hidden.remove() }
  }, [])

  return (
    <Modal visible transparent animationType="slide" onRequestClose={onRequestClose}>
      <KeyboardAvoidingView style={styles.backdrop} behavior="padding">
        <Pressable style={styles.outside} accessible={false} onPress={() => (typing ? Keyboard.dismiss() : onBackdrop?.())} />
        <View style={styles.sheet}>
          {typing && (
            <Pressable style={styles.done} onPress={() => Keyboard.dismiss()} hitSlop={10}>
              <Text style={styles.doneText}>{t("common.done")}</Text>
            </Pressable>
          )}
          <ScrollView keyboardShouldPersistTaps="handled" keyboardDismissMode="interactive" style={{ flexGrow: 0 }}>
            {children}
          </ScrollView>
          {footer}
        </View>
      </KeyboardAvoidingView>
    </Modal>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  backdrop: { flex: 1, backgroundColor: "rgba(0,0,0,0.5)", justifyContent: "flex-end" },
  outside: { flexGrow: 1 },
  sheet: { flexShrink: 1, maxHeight: "92%", backgroundColor: colors.surface, padding: 20, borderTopLeftRadius: 16, borderTopRightRadius: 16 },
  done: { alignSelf: "flex-end", marginBottom: 4 },
  doneText: { color: colors.hotText, fontWeight: "700", fontSize: 15 },
})
