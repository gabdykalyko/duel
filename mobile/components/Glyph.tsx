import Ionicons from "@expo/vector-icons/Ionicons"
import MaterialCommunityIcons from "@expo/vector-icons/MaterialCommunityIcons"
import type { ComponentProps } from "react"

// "balance" is the one glyph Ionicons does not have (its "scale" is a bathroom
// scale, which reads as a box at text size), so it comes from MDI.
export type GlyphName = ComponentProps<typeof Ionicons>["name"] | "balance"

// An interface icon, sized to sit inside a line of text. Emoji stood in for
// these and rendered differently on every phone — and as empty boxes where
// there was no emoji font.
export default function Glyph({ name, size = 14, color }: { name: GlyphName; size?: number; color?: string }) {
  if (name === "balance") {
    return <MaterialCommunityIcons name="scale-balance" size={size} color={color} accessible={false} importantForAccessibility="no" />
  }
  return <Ionicons name={name} size={size} color={color} accessible={false} importantForAccessibility="no" />
}
