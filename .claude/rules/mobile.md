---
paths:
  - "mobile/**"
---

# Mobile rules (Expo SDK 58, `mobile/`)

- Colours come from `usePalette()` (`lib/theme.ts`, generated tokens in
  `lib/tokens.ts` from `design/tokens.json`); styles are
  `makeStyles(colors)` through `useStyles`, so light and dark follow the
  phone. Never a raw hex in a screen. Text is `components/Text.tsx` (Inter by
  weight, theme colour); Unbounded (`fonts.display*`) for numbers and short
  headings only. Orange (`hot`) carries `hotInk`, never white; orange text is
  `hotText`. Interface icons go through `components/Glyph.tsx`, never emoji;
  faces through `components/Avatar.tsx`.
- Screens are files under `app/` (expo-router). Tabs in `app/(tabs)/`:
  Рейтинг · Кто свободен · + Вызов (`new.tsx` is a placeholder; the button
  opens `components/ChallengeSheet.tsx`) · Игры · Чаты. The profile is
  `app/me.tsx`, behind the header avatar; notifications behind the bell
  (`app/notifications.tsx`) — a sixth tab truncated every label.
- API client `lib/api.ts`. The credential differs in one place only:
  `lib/session.ts` (iOS/Android: JWT in `expo-secure-store`, Bearer) and
  `lib/session.web.ts` (web build: the httpOnly session cookie and its CSRF
  token). Never a token in `localStorage`. Socket `lib/cable.ts`.
- The web build is the site's product (`/app`), so a web difference lives in
  a `*.web.ts(x)` beside the native file, never in `Platform.OS` branches:
  `session`, `language`, `share`, `telegramWindow` in `lib/`, `WhenField`
  and `WebFrame` (the centred column on a wide window) in `components/`.
  Check a screen at 390 and 1280 px in the web build, ru and kk.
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
- Every request waits for the stored token (`storedTokenRead` in `lib/session.ts`):
  screens fetch before AuthProvider's effect runs, so do not move the token
  read back into a component.
- A phone on WSL2 needs a tunnel for both Metro and the API
  (`docs/development.md`).
- Done: `npx tsc --noEmit && npm run lint`, and the screen looked at — Expo Go
  or a simulator, or at least `npx expo export --platform web` in a browser,
  saying which.
