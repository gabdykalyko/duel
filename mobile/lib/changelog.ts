import * as SecureStore from "expo-secure-store"

// The newest "What's new" entry opened on this device — per device on purpose.
const SEEN_KEY = "duel.changelog_seen"

export async function changelogSeenId(): Promise<number> {
  try {
    const v = await SecureStore.getItemAsync(SEEN_KEY)
    return Number(v || 0)
  } catch {
    return 0
  }
}

export async function markChangelogSeen(latestId: number): Promise<void> {
  try {
    await SecureStore.setItemAsync(SEEN_KEY, String(latestId))
  } catch { /* nothing to do */ }
}
