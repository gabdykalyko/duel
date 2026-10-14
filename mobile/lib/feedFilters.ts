import { Platform } from "react-native"
import * as SecureStore from "expo-secure-store"
import * as Location from "expo-location"
import type { FeedFilters, FeedWhen } from "./api"

// The feed's filters are remembered on this device, so "tonight, near me, my
// level" is three taps once and none after. Where the player is, is not
// remembered — only that they asked for "near me"; it is looked up again.
const KEY = "duel.games.filters"

export type SavedFilters = { when: FeedWhen; courtIds: number[]; levelMine: boolean; near: boolean }

export const NO_FILTERS: FeedFilters = { when: "", courtIds: [], levelMine: false, near: null }

export async function loadFilters(): Promise<SavedFilters> {
  try {
    const text = Platform.OS === "web" ? localStorage.getItem(KEY) : await SecureStore.getItemAsync(KEY)
    const raw = JSON.parse(text || "null")
    if (raw && typeof raw === "object") {
      return {
        when: ["soon", "today", "tomorrow", "week"].includes(raw.when) ? raw.when : "",
        courtIds: Array.isArray(raw.courtIds) ? raw.courtIds.filter((n: unknown) => typeof n === "number") : [],
        levelMine: raw.levelMine === true,
        near: raw.near === true,
      }
    }
  } catch { /* storage blocked or garbled: start clean */ }
  return { when: "", courtIds: [], levelMine: false, near: false }
}

export async function saveFilters(f: FeedFilters): Promise<void> {
  const text = JSON.stringify({ when: f.when, courtIds: f.courtIds, levelMine: f.levelMine, near: f.near !== null })
  try {
    if (Platform.OS === "web") localStorage.setItem(KEY, text)
    else await SecureStore.setItemAsync(KEY, text)
  } catch { /* nothing to do */ }
}

export function filtersActive(f: FeedFilters) {
  return f.when !== "" || f.courtIds.length > 0 || f.levelMine || f.near !== null
}

/** Where the phone is, asked only when "near me" is on; null if refused. */
export async function locate(): Promise<{ lat: number; lng: number } | null> {
  try {
    const { status } = await Location.requestForegroundPermissionsAsync()
    if (status !== "granted") return null
    const last = await Location.getLastKnownPositionAsync({ maxAge: 5 * 60_000 })
    const pos = last ?? (await Location.getCurrentPositionAsync({ accuracy: Location.Accuracy.Balanced }))
    return { lat: pos.coords.latitude, lng: pos.coords.longitude }
  } catch {
    return null
  }
}
