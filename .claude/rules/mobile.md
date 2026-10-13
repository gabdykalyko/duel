---
paths:
  - "mobile/**"
---

# Mobile rules (Expo SDK 54, `mobile/`)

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
- Expo-pinned packages move with `npx expo install --fix` at an SDK upgrade,
  not one by one.
- A phone on WSL2 needs a tunnel for both Metro and the API
  (`docs/development.md`).
- Done: `npx tsc --noEmit && npm run lint`, and the screen looked at — Expo Go
  or a simulator, or at least `npx expo export --platform web` in a browser,
  saying which.
