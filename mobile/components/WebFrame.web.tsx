import type { ReactNode } from "react"
import { StyleSheet, useWindowDimensions, View } from "react-native"
import { useStyles, type Palette } from "../lib/theme"

// The web build on a computer: every screen is laid out for a phone, so on a
// wide window it sits in a centred column (the old web client's max-w-5xl was
// for its own wide tables) instead of stretching a list row across 1280 px.
// Below the column width it is the phone layout, untouched.
const COLUMN = 760

export default function WebFrame({ children }: { children: ReactNode }) {
  const styles = useStyles(makeStyles)
  const { width } = useWindowDimensions()
  const framed = width > COLUMN + 32
  return (
    <View style={styles.page}>
      <View style={[styles.column, framed && styles.framed]}>{children}</View>
    </View>
  )
}

const makeStyles = (colors: Palette) => StyleSheet.create({
  page: { flex: 1, backgroundColor: colors.surface2, alignItems: "center" },
  column: { flex: 1, width: "100%", backgroundColor: colors.bg },
  framed: { maxWidth: COLUMN, borderLeftWidth: 1, borderRightWidth: 1, borderColor: colors.line },
})
