// A link to the site that the system handed to the app (universal links on
// iOS, app links on Android; AppLinksController on the API says which). The
// site keeps the app's screens under /app and Kazakh under /kk; the app has
// one set of screens and its own language setting, so both prefixes go:
// https://duel.hokage.dev/app/players/12 opens /players/12, and
// /kk/i/<token> opens /i/<token>, the player behind a card. Anything else —
// the app's own scheme, Expo Go's — passes through untouched.
const SITE = /^(https?:\/\/[^/]+)?(?=\/)/
const PREFIXES = /^\/(?:app|kk)(?=\/|$)/

export function redirectSystemPath({ path }: { path: string; initial: boolean }) {
  if (!/^(https?:\/\/[^/]+)?\//.test(path)) return path
  let rest = path.replace(SITE, "")
  while (PREFIXES.test(rest)) rest = rest.replace(PREFIXES, "")
  return rest || "/"
}
