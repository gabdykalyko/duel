import { Image, View } from "react-native"
import { Text } from "./Text"

// A player's face: the photo, or their initials on a colour picked from the
// id, so the same player keeps the same colour on every screen (the web's
// components/Avatar.tsx uses the same six). Light enough for dark ink in both
// themes.
const SWATCHES = ["#9AD1FF", "#FFB38A", "#C9B8FF", "#8EF0C8", "#FFD66B", "#FF9BB5"]

type Who = { id: number; photo_url?: string | null; first_name?: string | null; last_name?: string | null; full_name?: string | null }

function initials(u: Who) {
  const a = u.first_name?.trim()?.[0] ?? u.full_name?.trim()?.[0] ?? "?"
  const b = u.last_name?.trim()?.[0] ?? ""
  return (a + b).toUpperCase()
}

export default function Avatar({ user, size = 40, ring }: { user: Who; size?: number; ring?: string }) {
  const frame = ring ? { borderWidth: 3, borderColor: ring } : null
  if (user.photo_url) {
    return <Image source={{ uri: user.photo_url }} style={[{ width: size, height: size, borderRadius: size / 2 }, frame]} />
  }
  return (
    <View style={[{ width: size, height: size, borderRadius: size / 2, backgroundColor: SWATCHES[Math.abs(user.id) % SWATCHES.length], alignItems: "center", justifyContent: "center" }, frame]}>
      <Text allowFontScaling={false} style={{ color: "#0B0E13", fontWeight: "700", fontSize: Math.round(size * 0.36) }}>{initials(user)}</Text>
    </View>
  )
}
