import type { FeedFilters, FeedWhen } from "../api"

// The feed's filters are remembered on this device, so "tonight, near me, my
// level" is three taps once and none after. Where the player is, is not
// remembered — only that they asked for "near me"; it is looked up again.
const KEY = "duel.games.filters"

type Saved = { when: FeedWhen; courtIds: number[]; levelMine: boolean; near: boolean }

export const NO_FILTERS: FeedFilters = { when: "", courtIds: [], levelMine: false, near: null }

export function loadFilters(): Saved {
  try {
    const raw = JSON.parse(localStorage.getItem(KEY) || "null")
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

export function saveFilters(f: FeedFilters) {
  try {
    localStorage.setItem(KEY, JSON.stringify({ when: f.when, courtIds: f.courtIds, levelMine: f.levelMine, near: f.near !== null }))
  } catch { /* nothing to do */ }
}

export function filtersActive(f: FeedFilters) {
  return f.when !== "" || f.courtIds.length > 0 || f.levelMine || f.near !== null
}

/** The browser's idea of where we are, or null if refused or unavailable. */
export function locate(): Promise<{ lat: number; lng: number } | null> {
  return new Promise((resolve) => {
    if (!("geolocation" in navigator)) return resolve(null)
    navigator.geolocation.getCurrentPosition(
      (pos) => resolve({ lat: pos.coords.latitude, lng: pos.coords.longitude }),
      () => resolve(null),
      { enableHighAccuracy: false, timeout: 10_000, maximumAge: 5 * 60_000 },
    )
  })
}
