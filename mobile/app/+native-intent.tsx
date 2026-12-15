// A link to the site that the system handed to the app (universal links on
// iOS, app links on Android; AppLinksController on the API says which paths,
// and app.json's intentFilters claim the same). The site's pages after
// sign-in (ADR 0002) have the app's own paths, so /players/12 opens
// players/[id] and /chat/3 opens chat/[id]; the few that differ are
// translated below. The old web build's /app prefix and Kazakh's /kk go:
// the app has one set of screens and its own language setting. Anything
// else — the app's own scheme, Expo Go's — passes through untouched.
const SITE = /^(https?:\/\/[^/]+)?(?=\/)/
const PREFIXES = /^\/(?:app|kk)(?=\/|$|\?)/

// The site's path → the app's, where they are not the same screen name.
const SITE_TO_APP: [RegExp, string][] = [
  [/^\/rating\/how\/?$/, "/rating"], // how the rating works
  [/^\/rating\/?$/, "/"], // the table is the app's first tab
  [/^\/ladders\/?$/, "/league"], // ladders are on the league screen
  [/^\/challenges\/\d+\/?$/, "/challenges"], // a game's card is in the list
  [/^\/terms\/?$/, "/legal/terms"],
  [/^\/privacy\/?$/, "/legal/privacy"],
]

export function redirectSystemPath({ path }: { path: string; initial: boolean }) {
  if (!/^(https?:\/\/[^/]+)?\//.test(path)) return path
  // Only a site's address is translated; a bare path is the app's own already.
  const fromSite = /^https?:\/\//.test(path)
  let rest = path.replace(SITE, "")
  // An /app/... address is the app's own path too.
  const appPath = !fromSite || /^\/app(?=\/|$|\?)/.test(rest)
  while (PREFIXES.test(rest)) rest = rest.replace(PREFIXES, "")
  const [pathname, query] = splitQuery(rest || "/")
  const translated = appPath ? undefined : SITE_TO_APP.find(([site]) => site.test(pathname))
  return `${translated ? translated[1] : pathname || "/"}${query}`
}

function splitQuery(path: string): [string, string] {
  const at = path.indexOf("?")
  return at < 0 ? [path, ""] : [path.slice(0, at), path.slice(at)]
}
