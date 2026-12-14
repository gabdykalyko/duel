// The web build's first language: ?lng= on the link (a Kazakh public page
// sends lng=kk), then what this browser chose last time, then the browser's
// own languages, then Russian. Signing in replaces it with the profile's
// (lib/auth.tsx). A language is a preference, not a credential, so it may
// live in localStorage.
export type AppLanguage = "ru" | "kk" | "en"

const KEY = "duel.lang"
const SUPPORTED: AppLanguage[] = ["ru", "kk", "en"]
const pick = (value: string | null | undefined) =>
  SUPPORTED.find((lng) => value?.toLowerCase().startsWith(lng)) ?? null

export function initialLanguage(): AppLanguage {
  try {
    const fromLink = pick(new URLSearchParams(window.location.search).get("lng"))
    if (fromLink) {
      rememberLanguage(fromLink)
      return fromLink
    }
    const saved = pick(window.localStorage.getItem(KEY))
    if (saved) return saved
  } catch {
    // Storage can be off (a private window): the browser's languages decide.
  }
  for (const lng of window.navigator.languages ?? [window.navigator.language]) {
    const found = pick(lng)
    if (found) return found
  }
  return "ru"
}

export function rememberLanguage(lng: AppLanguage) {
  try { window.localStorage.setItem(KEY, lng) } catch { /* see above */ }
}
