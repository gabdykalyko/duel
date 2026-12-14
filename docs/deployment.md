# Deploying Duel

> **Live deploy: see [DEPLOY.md](../DEPLOY.md)** (2026-12-14). Duel runs on the
> `hokage` server in Coolify, Docker Compose build pack, next to `dentistry`
> and `mybudget`: the root `Dockerfile` (the API, its public pages and the app's web build in one image) and
> `docker-compose.yaml` (web with the jobs inside, Postgres; no Redis since
> December 2026). The sweep is a recurring job in `api/config/recurring.yml`. Why one image and `/api`:
> [decisions.md](decisions.md#one-image-for-the-api-and-the-web-client-the-api-under-api).
>
> What follows describes the Render / Vercel blueprints (`render.yaml`,
> `web/vercel.json` — gone with `web/` — and `api/Dockerfile`). They were never applied and are
> superseded. The variables table, the EAS section, the mobile checklist and
> the reasoning about the sweep still hold; Sidekiq and Redis are gone.

Three pieces, three hosts: the API and its worker on **Render**
([render.yaml](../render.yaml)), the web client on **Vercel**
([web/vercel.json](../web/vercel.json)), the phone app through **EAS**
([mobile/eas.json](../mobile/eas.json)).

Nothing here has been run against a live account yet — the blueprints are
written from Render's and Vercel's current schemas, not from a deploy that
happened. Expect to fix a plan name or a path on the first apply.

## Read this first

Two things about the free plans will quietly break **this** app, as opposed to
a generic Rails app.

### A free worker does not exist, and the app needs one

Every deadline in the product is a scheduled job: a reported match
auto-confirms after 48 hours, a dispute is written off after seven days, an
unanswered challenge expires after up to two weeks. Without `duel-sidekiq`
running, none of that happens and nothing says so — a match sits `reported`
forever and the rating never moves.

Render has no free background worker, so this is the one line on the bill.

### A free Key Value store forgets the queue

Free Key Value "does not continually persist state to disk". Action Cable does
not care — it uses Redis for pub/sub, and every chat screen falls back to
polling when the socket drops. **Sidekiq does care.** Its scheduled set is
where those 48-hour and two-week timers live, and a restart drops them.

That is what `OverdueSweepJob` is for: `duel-sweep` runs `bin/rails duel:sweep`
hourly, finds anything whose deadline has passed, and hands it to the same
jobs. They are idempotent and re-check their own deadlines, so the sweep is
safe to run as often as you like and does nothing when nothing is overdue.

Keep the sweep even on a paid, persistent plan. It is the difference between a
lost job being invisible and a lost job being an hour late.

## API — Render

1. Push this repo to GitHub, then **New → Blueprint** and point Render at it.
   It reads `render.yaml` from the root.
2. Fill in every var marked `sync: false`. Render will not create the services
   until they have values, and **both the web service and the worker need all
   of them** — the worker boots the same `production.rb`, which refuses to
   start without file storage.

   | Variable | Where it comes from | What happens without it |
   | --- | --- | --- |
   | `DEVISE_JWT_SECRET` | any long random string; **the same on every service** | Tokens are signed with `SECRET_KEY_BASE` instead, which differs per service |
   | `CLOUDINARY_CLOUD_NAME` / `_API_KEY` / `_API_SECRET` | Cloudinary dashboard | **Boot fails**, on purpose — see below |
   | `TELEGRAM_BOT_TOKEN` | @BotFather → `/newbot` (DEPLOY.md, step 1) | Nobody can sign in: the button says sign-in is unavailable |
   | `AVO_USERNAME` / `AVO_PASSWORD` | your choice | `/avo` answers 403 to everyone |
   | `DUEL_CORS_ORIGINS` | the Vercel URL, comma-separated | The web client cannot call the API, and cannot open a WebSocket |
   | `APP_HOST` | `duel-api.onrender.com` | Photo URLs point at `localhost:3030` |
   | `PUBLIC_SHARE_URL` | the public origin that serves `/s/*`, e.g. `https://duel.kz` | Shared match links point at `http://APP_HOST` |
   | `WEB_APP_URL` | the web client's origin | "Join Duel" on a shared match card opens `localhost:5180` |
   | `SUPPORT_USER_ID` | the id of your own player account | "Write to the developer" goes to the first admin, or is not offered if there is none |
   | `LEGAL_OPERATOR` | who operates the personal data, e.g. your full name (see `docs/legal.md`) | the terms and privacy policy say "[operator not set]" |
   | `LEGAL_EMAIL` | the address for data requests | the documents say "[email not set]" |

   A shared match link (`/s/<token>`) is answered by the API, not the SPA:
   WhatsApp and Telegram read its Open Graph tags and never run JavaScript. On
   one host, route `/s/` to the API in the proxy and point `PUBLIC_SHARE_URL`
   at the web domain, so the link people see is the product's, not the API's.

3. Migrations run themselves: the image's entrypoint calls `db:prepare` when
   the command is the server.
4. Check `/up`, then `/avo`.

`DEVISE_JWT_SECRET` is worth generating once and keeping: rotating it signs out
every player at once.

### Why boot fails without Cloudinary

Active Storage used to fall back to the local disk when the keys were missing.
On Render the filesystem is rebuilt on every deploy, so that fallback threw
away every profile photo at the next release and said nothing. Production now
raises instead. `ALLOW_LOCAL_STORAGE=1` is the escape hatch, and it is only
honest on a host whose disk actually persists.

## Web — Vercel

Import the repo, set the **root directory to `web/`**, and Vercel picks up
`web/vercel.json`.

- **Edit the rewrite** in that file if the API is not at
  `duel-api.onrender.com`. It sends `/api/*` to the API, which keeps the
  browser same-origin and CORS out of the picture for ordinary requests.
- **Set `VITE_CABLE_URL`** to `wss://<api-host>/cable`. Vercel rewrites do not
  carry WebSockets, so the socket goes to the API directly — which is also why
  `DUEL_CORS_ORIGINS` has to name the Vercel origin.
- The catch-all rewrite is the SPA fallback. Vercel checks the filesystem
  first, so assets still serve.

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
| 6 | **Links that open the app.** `apple-app-site-association` and `assetlinks.json` served from the API host for the paths the app handles (a player card, a challenge); `associatedDomains` in `app.json`. Testable only in a dev build, not Expo Go. | Todo — only the `duel://` scheme |
| 7 | **Push devices in their own table.** user, token, platform, app version, locale, last seen; unique on token, deleted on logout, pruned on `DeviceNotRegistered`. Sent from a job, like the in-app `Notification`. | Todo — `notifications` is the in-app bell, not push |
| 8 | **Nothing personal in a push payload.** "New challenge", not the name and the message; the app fetches the rest after the tap. | Rule for when push lands |
| 9 | **The token in the keychain.** JWT in `expo-secure-store`, never AsyncStorage. | Done — `mobile/lib/session.ts`; the web build has no token at all, it signs in with the httpOnly session cookie (`mobile/lib/session.web.ts`) |
| 10 | **The loop tested end to end on a device.** Maestro flows for sign-in by code and the core loop (challenge → accept → report → confirm). | Todo — no `.maestro/` |

## Once it is up

- `DUEL_CORS_ORIGINS` must list the real web origin, or both the API calls and
  the socket fail — and they fail differently, which is confusing. Check the
  browser console for an origin rejection before suspecting anything else.
- A free web service sleeps after 15 minutes. The first request after that
  takes about a minute, and any open WebSocket dies — chat falls back to
  polling on its own, which is why the poll was kept.
- The free Postgres expires 30 days after creation. Move off it or lose it.
- Sidekiq has no web UI mounted. `bin/rails duel:sweep` on the worker's shell
  is the quickest way to see whether anything is stuck.
- "Near me" sends the player's position as `near=` on `GET /open_games`,
  rounded by the clients to about a kilometre. Rails filters it from its own
  log; the reverse proxy in front (Coolify's Traefik) logs whole URLs if
  access logs are on — keep them off for the API, or strip query strings.
- "Near me" only measures courts that have coordinates. Fill them in Avo →
  Courts → "Coordinates" (paste from 2GIS) for every court in the directory.
