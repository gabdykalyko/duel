# Deploying Duel

**The live deploy is [DEPLOY.md](../DEPLOY.md)**: Duel runs on the `hokage`
server in Coolify, Docker Compose build pack, next to `dentistry` and
`mybudget` — the root `Dockerfile` (the API and the whole site in one image;
the phone app is built by EAS) and `docker-compose.yaml`. Why one image and `/api`:
[decisions.md](decisions.md#one-image-for-the-api-and-the-web-client-the-api-under-api).
The Render and Vercel blueprints this file used to describe were never
applied, and are gone with the accounts.

This file keeps what DEPLOY.md does not: the phone app's builds, the store
release checklist, and a few things to know once it is up.

## The sweep under every timer

Every deadline in the product is a scheduled job: a reported match
auto-confirms after 48 hours, a dispute is written off after seven days, an
unanswered challenge expires after up to two weeks. A job can be lost (a
restore, a queue that was flushed, a worker that was down), and a lost one is
silent. `OverdueSweepJob` (`bin/rails duel:sweep`) runs hourly, finds anything
whose deadline has passed and hands it to the same jobs; they are idempotent
and re-check their own deadlines. Keep it: it is the difference between a lost
job being invisible and a lost job being an hour late.

## File storage has no silent fallback

Active Storage used to fall back to the local disk when the storage keys were
missing. On a host whose filesystem is rebuilt on every deploy, that threw
away every profile photo at the next release and said nothing. Production
raises unless `ACTIVE_STORAGE_SERVICE` says `local` (honest only on a host
whose disk persists, as the `duel-storage` volume on `hokage` does) or `s3`.

## Mobile — EAS

```bash
cd mobile
npx eas-cli@latest login
npx eas-cli@latest build:configure   # creates the project, writes the id into app.json
npx eas-cli@latest build --profile preview --platform android
```

`eas.json` sets `EXPO_PUBLIC_API_URL` per profile: `preview` and `production`
point at the deployed API, `development` at `localhost:3030`.

**Sentry** (optional): set `EXPO_PUBLIC_SENTRY_DSN` in the EAS environment
(`eas env:create --environment production --name EXPO_PUBLIC_SENTRY_DSN
--visibility plaintext`), and for readable stack traces `SENTRY_ORG`,
`SENTRY_PROJECT` and `SENTRY_AUTH_TOKEN` (secret). Without the DSN the app
initialises nothing; without the other three the build still works and
uploads no source maps.

**Change `kz.duel.app` before the first store submission** if you want
something else. `ios.bundleIdentifier` and `android.package` cannot be changed
once an app is published under them.

## Mobile release checklist

What a store release needs, checked against the code on 2026-10-13. The same
list applies to dentistry's app; keep the two in step.

| | Item | Status |
| --- | --- | --- |
| 1 | **Build numbers the stores never see twice.** `appVersionSource: "remote"` plus `autoIncrement` on `production`; `version` in `app.json` stays the human semver. | Done — `mobile/eas.json` |
| 2 | **A preview channel before production.** Every build profile gets a `channel`, and an update goes to `preview` first. | Todo — profiles exist, no channels, no `expo-updates` |
| 3 | **Over-the-air updates that cannot land on the wrong binary.** `expo-updates` with `runtimeVersion: { policy: "fingerprint" }`; roll out with `--rollout-percentage` and keep the update group id for a rollback. | Todo |
| 4 | **A minimum-version gate served by the API.** A `min_supported_version` the app compares as semver on launch and on returning to the foreground. Soft prompt by default, hard block only for a breaking API change, and if the check itself fails the app keeps working. | Todo |
| 5 | **Crash reports with readable stacks.** Sentry for React Native, source maps uploaded by EAS, tagged with release and environment. | Done — `mobile/lib/sentry.ts` and `metro.config.js` (on when `EXPO_PUBLIC_SENTRY_DSN` is set; source maps with the `SENTRY_*` build variables), `api/config/initializers/sentry.rb` |
| 6 | **Links that open the app.** `apple-app-site-association` and `assetlinks.json` served from the API host for the paths the app handles (a player card, a challenge); `associatedDomains` in `app.json`. Testable only in a dev build, not Expo Go. | Server side done — `AppLinksController` claims the site's pages the app has (`PATHS`, equal to `app.json`'s Android `intentFilters`), 404 until `APPLE_TEAM_ID` / `ANDROID_CERT_SHA256` are set; `+native-intent.tsx` maps a site path to the screen. Needs a native build and the store accounts |
| 7 | **Push devices in their own table.** user, token, platform, app version, locale, last seen; unique on token, deleted on logout, pruned on `DeviceNotRegistered`. Sent from a job, like the in-app `Notification`. | Done — `push_devices` (`PushDevice`, `POST/DELETE /push_devices`), `PushNotificationJob` after every `Notification`, `PushSender` drops `DeviceNotRegistered`; the app's `lib/push.ts`. Needs the EAS project id in `app.json` (step 7) before a phone gets a token |
| 8 | **Nothing personal in a push payload.** "New challenge", not the name and the message; the app fetches the rest after the tap. | Done — the payload is the kind, the notification id and the app path; the text is a generic line per kind (`config/locales/push.*.yml`), a spec checks no name or message leaks |
| 9 | **The token in the keychain.** JWT in `expo-secure-store`, never AsyncStorage. | Done — `mobile/lib/session.ts`; the website is Rails and signs in with the httpOnly session cookie, no token in the browser |
| 10 | **The loop tested end to end on a device.** Maestro flows for sign-in by code and the core loop (challenge → accept → report → confirm). | Todo — no `.maestro/` |

## Once it is up

- `CORS_ORIGINS` must list the site's own origin (the default in
  `docker-compose.yaml` does), or the phone app's socket is refused. Check the
  log for an origin rejection before suspecting anything else.
- `bin/rails duel:sweep` in the `web` container's terminal is the quickest
  way to see whether anything is stuck.
- "Near me" sends the player's position as `near=` on `GET /open_games`,
  rounded by the clients to about a kilometre. Rails filters it from its own
  log; the reverse proxy in front (Coolify's Traefik) logs whole URLs if
  access logs are on — keep them off for the API, or strip query strings.
- "Near me" only measures courts that have coordinates. Fill them in Avo →
  Courts → "Coordinates" (paste from 2GIS) for every court in the directory.
