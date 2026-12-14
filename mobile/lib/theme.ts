import { useMemo } from "react"
import { useColorScheme } from "react-native"
import { palette, type Palette } from "./tokens"

export type { Palette }
export { radius, space, typeScale } from "./tokens"

// The theme follows the phone: dark is the night court, light is the same
// tokens on warm paper for a court in the sun (design/tokens.json).
export function usePalette(): Palette {
  return useColorScheme() === "dark" ? palette.dark : palette.light
}

export function useIsDark() {
  return useColorScheme() === "dark"
}

// A screen's StyleSheet, built once per theme: `const styles = useStyles(makeStyles)`.
export function useStyles<T>(make: (colors: Palette) => T): T {
  const colors = usePalette()
  return useMemo(() => make(colors), [make, colors])
}

// Inter for text, Unbounded for numbers and short headings. A custom font on
// Android has no weights of its own, so each weight is its own family; the
// Text wrapper (components/Text.tsx) picks one from fontWeight.
export const fonts = {
  regular: "Inter_400Regular",
  medium: "Inter_500Medium",
  semibold: "Inter_600SemiBold",
  bold: "Inter_700Bold",
  displaySemibold: "Unbounded_600SemiBold",
  display: "Unbounded_700Bold",
  displayHeavy: "Unbounded_800ExtraBold",
} as const

export const fontFiles = {
  [fonts.regular]: require("../assets/fonts/Inter_400Regular.ttf"),
  [fonts.medium]: require("../assets/fonts/Inter_500Medium.ttf"),
  [fonts.semibold]: require("../assets/fonts/Inter_600SemiBold.ttf"),
  [fonts.bold]: require("../assets/fonts/Inter_700Bold.ttf"),
  [fonts.displaySemibold]: require("../assets/fonts/Unbounded_600SemiBold.ttf"),
  [fonts.display]: require("../assets/fonts/Unbounded_700Bold.ttf"),
  [fonts.displayHeavy]: require("../assets/fonts/Unbounded_800ExtraBold.ttf"),
}
