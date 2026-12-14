import { createContext, useContext } from "react"
import { StyleSheet, Text as RNText, TextInput as RNTextInput, type TextInputProps, type TextProps, type TextStyle } from "react-native"
import { fonts, usePalette } from "../lib/theme"

// Every Text and TextInput in the app comes from here, not from react-native:
// it sets Inter in the weight asked for and the theme's text colour, so a
// screen cannot forget either. A Text inside a Text inherits both, as in
// react-native, unless it asks for its own.
const WEIGHT: Record<string, string> = {
  normal: fonts.regular,
  "100": fonts.regular,
  "200": fonts.regular,
  "300": fonts.regular,
  "400": fonts.regular,
  "500": fonts.medium,
  "600": fonts.semibold,
  bold: fonts.bold,
  "700": fonts.bold,
  "800": fonts.bold,
  "900": fonts.bold,
}

const Nested = createContext(false)

function resolve(style: TextProps["style"], nested: boolean, color: string): TextStyle[] {
  const flat = (StyleSheet.flatten(style) || {}) as TextStyle
  const { fontWeight, fontFamily, ...rest } = flat
  // Unbounded carries its weight in the family name; a weight on top of it
  // makes Android fall back to the system font.
  const family = fontFamily ?? (fontWeight != null || !nested ? WEIGHT[String(fontWeight ?? "400")] : undefined)
  return [nested ? {} : { color }, rest, family ? { fontFamily: family } : {}]
}

export function Text(props: TextProps) {
  const nested = useContext(Nested)
  const colors = usePalette()
  const { style, ...rest } = props
  return (
    <Nested.Provider value>
      <RNText {...rest} style={resolve(style, nested, colors.text)} />
    </Nested.Provider>
  )
}

export function TextInput(props: TextInputProps) {
  const colors = usePalette()
  const { style, placeholderTextColor, ...rest } = props
  return (
    <RNTextInput
      placeholderTextColor={placeholderTextColor ?? colors.muted}
      {...rest}
      style={resolve(style, false, colors.text)}
    />
  )
}
