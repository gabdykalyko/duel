---
paths:
  - "mobile/**"
---

# Mobile rules (Expo SDK 58, `mobile/`)

- Brand colour is clay `#a54a28` (the web's `--primary`); red is for errors
  only. Interface icons go through `components/Glyph.tsx` (Ionicons), never
  emoji. Grey text is `#71717a` at the lightest — `#a1a1aa` fails contrast.
- Screens are files under `app/` (expo-router). Five tabs in `app/(tabs)/`;
  notifications sit behind the header bell (`components/NotificationBell.tsx`)
  at `app/notifications.tsx`, because a sixth tab truncated every label.
- API client `lib/api.ts`: the token is in `expo-secure-store` on native and
  `localStorage` only on the web target. Socket `lib/cable.ts`.
- Every string goes through `t()` with a key present in ru, kk and en —
  a `defaultValue` hides a missing key, which is how the match buttons shipped
  in English. CI runs
  `node ../scripts/check-i18n.mjs lib/i18n.ts app components lib`.
- Build profiles are in `eas.json`; the store release checklist is in
  `docs/deployment.md`. `ios.bundleIdentifier` and `android.package` never
  change once published.
- Upgrade the SDK only once Expo Go in the stores runs it (its settings show
  the SDK on a real phone) — npm's `latest` tag moves days earlier, and an
  app ahead of the store's Expo Go cannot be opened on a phone.
- Expo-pinned packages move with `npx expo install --fix` at an SDK upgrade,
  not one by one — and one SDK at a time; Expo Go in the stores opens only the
  current SDK, so falling behind means the app cannot be opened on a phone.
- Since SDK 56 app code imports navigation from `expo-router` entry points
  (`expo-router/react-navigation`), never from `@react-navigation/*`.
- Every request waits for the stored token (`storedTokenRead` in `lib/api.ts`):
  screens fetch before AuthProvider's effect runs, so do not move the token
  read back into a component.
- A phone on WSL2 needs a tunnel for both Metro and the API
  (`docs/development.md`).
- Done: `npx tsc --noEmit && npm run lint`, and the screen looked at — Expo Go
  or a simulator, or at least `npx expo export --platform web` in a browser,
  saying which.
