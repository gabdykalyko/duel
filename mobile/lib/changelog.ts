import { Platform } from "react-native"
import * as SecureStore from "expo-secure-store"

// The newest "What's new" entry opened on this device — per device on purpose,
// as on web.
const SEEN_KEY = "duel.changelog_seen"

export async function changelogSeenId(): Promise<number> {
  try {
    const v = Platform.OS === "web" ? localStorage.getItem(SEEN_KEY) : await SecureStore.getItemAsync(SEEN_KEY)
    return Number(v || 0)
  } catch {
    return 0
  }
}

export async function markChangelogSeen(latestId: number): Promise<void> {
  try {
    if (Platform.OS === "web") localStorage.setItem(SEEN_KEY, String(latestId))
    else await SecureStore.setItemAsync(SEEN_KEY, String(latestId))
  } catch { /* nothing to do */ }
}
