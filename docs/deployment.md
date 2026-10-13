# Deploying Duel

> **The host has changed (2026-10-13).** Duel will run on one PS Cloud server
> in Kazakhstan, deployed with Coolify and shared with `dentistry`. The web
> client is served from that server too, and photos move from Cloudinary to
> PS Cloud's object storage. The reasons are in
> [decisions.md](decisions.md#hosting-one-server-in-kazakhstan-shared-with-dentistry).
>
> What follows describes the Render / Vercel blueprints. They were written but
> never applied, and they stay until the Coolify setup replaces them. The
> variables table and the EAS section still hold. So does the reasoning about
> the worker and the sweep, even though the free-plan traps themselves go away
> on our own server.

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
   | `TELEGRAM_GATEWAY_TOKEN` | gateway.telegram.org | Nobody can sign in: no codes go out |
   | `AVO_USERNAME` / `AVO_PASSWORD` | your choice | `/avo` answers 403 to everyone |
   | `DUEL_CORS_ORIGINS` | the Vercel URL, comma-separated | The web client cannot call the API, and cannot open a WebSocket |
   | `APP_HOST` | `duel-api.onrender.com` | Photo URLs point at `localhost:3030` |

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

`eas.json` sets `EXPO_PUBLIC_API_BASE` per profile: `preview` and `production`
point at the deployed API, `development` at `localhost:3030`.

**Change `kz.duel.app` before the first store submission** if you want
something else. `ios.bundleIdentifier` and `android.package` cannot be changed
once an app is published under them.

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
