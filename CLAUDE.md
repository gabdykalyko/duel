# Duel — project context for coding agents

A monorepo Rails API + React web client + Expo mobile app for sports
ratings, peer challenges, and chat. Tennis-first, multi-sport-ready.
Targeted at the Almaty / Kazakhstan tennis community. UI in ru / kk / en.

## Layout

```
api/      Rails 8.1 API-only
web/      React + Vite client (dev: localhost:5180, strict-port)
mobile/   Expo SDK 54 app (dev: localhost:8081)
docs/     Architecture, decisions, roadmap
```

## Stack

- **API**: Rails 8.1, Postgres 16 (port **5433**), Redis, Devise +
  devise-jwt, Avo admin (Community), alba serializers, glicko2 gem
- **Web**: Vite + React 19 + TypeScript + Tailwind v4 (`@tailwindcss/vite`)
- **Mobile**: Expo SDK 54 + React Native 0.81 + expo-router
- **Job queue**: ActiveJob `:async` adapter in dev; `:sidekiq` in
  production (`config/sidekiq.yml`, needs a worker and `REDIS_URL`)

## Where things live

| Concern                  | File                                                          |
| ------------------------ | ------------------------------------------------------------- |
| Routes                   | `api/config/routes.rb`                                        |
| Glicko-2                 | `api/app/services/rating_recalculator.rb`                     |
| Auto-confirm match (48h) | `api/app/jobs/match_auto_confirm_job.rb`                      |
| Catching a lost job      | `api/app/jobs/overdue_sweep_job.rb`, `bin/rails duel:sweep`   |
| Deploy                   | `docs/deployment.md` (moving to PS Cloud + Coolify; `render.yaml` and `web/vercel.json` are superseded), `mobile/eas.json` |
| Auth (phone + one-time code) | `api/app/controllers/otp_controller.rb`, `api/app/models/phone_verification.rb` |
| Code delivery adapters   | `api/app/services/otp_delivery.rb`                            |
| Privacy enforcement      | `api/app/serializers/public_user_serializer.rb`               |
| Phone sharing            | `api/app/models/user.rb` (`shares_phone_with?`), `PublicUserSerializer.for_viewer` |
| User model + signup hook | `api/app/models/user.rb` (`seed_default_ratings` after_create)|
| Open postings ("who's free") | `api/app/models/open_game.rb`, `api/app/controllers/open_games_controller.rb`, `web/src/pages/OpenGamesPage.tsx`, `mobile/app/(tabs)/games.tsx` |
| Conversation gating      | `api/app/models/conversation.rb` (status enum + `can_send_message?`) |
| Live chat                | `api/app/channels/`, `web/src/cable.ts`, `mobile/lib/cable.ts` |
| Block filtering          | `api/app/controllers/players_controller.rb`, conversation/challenge create paths |
| Reporting a player       | `api/app/models/report.rb`, `api/app/controllers/reports_controller.rb`, `api/app/avo/resources/report.rb` |
| RSpec helpers + factories| `api/spec/support/`, `api/spec/factories/`                     |
| Web API client           | `web/src/api.ts`                                              |
| Web auth context         | `web/src/auth.tsx`                                            |
| Web i18n bundles         | `web/src/i18n.ts`                                             |
| Mobile API client        | `mobile/lib/api.ts`                                           |
| Mobile screens           | `mobile/app/**` (file-based routing via expo-router)          |

## Conventions

- TypeScript with `verbatimModuleSyntax: true` — always `import type` for
  type-only imports, otherwise Vite fails at runtime (web).
- Serializers use **alba**, not jsonapi-serializer.
- API responses wrap entities: `{ user: ... }`, `{ challenges: [...] }`.
- **Privacy** is enforced inside `PublicUserSerializer`. New endpoints
  that expose user data should reuse it instead of hand-rolling.
- Models use `enum :status, ..., prefix: true` so call sites read
  `match.status_confirmed?` etc.
- All `app/*` subdirs are auto-loaded by Zeitwerk, including
  `app/services` and `app/serializers`. New top-level subdirs need a
  server restart the first time.
- Rails generates `t.references` migrations with FK to a pluralized
  table name. For self-referential refs (`challenger`, `opponent`,
  `player1`, `blocker`, `requester`), always pass
  `foreign_key: { to_table: :users }`.

## Important decisions (more in `docs/decisions.md`)

- **Glicko-2**, not Elo: (mu, rd, volatility).
- **+400 mu gap cap** in `RatingRecalculator`: match still recorded but
  ratings unchanged when gap is too wide. Anti-sandbag. The match carries
  `rating_outcome` (`pending` / `applied` / `skipped_gap`) so clients can
  explain a frozen rating instead of leaving players guessing.
- **Answering is accepting**: one message until answered
  (`Conversation#can_send_message?`); a block refuses and closes.
- **Privacy is opt-out**, except the phone, which is opt-in.
- **The phone number is the account.** No passwords anywhere. `devise_for
  :users, skip: :all` keeps the warden mapping and generates no routes;
  `POST /otp/verify` is the JWT dispatch request. See `docs/decisions.md`.
- **Devise + JWT requires session middleware** in API mode (added in
  `api/config/application.rb`). JWT clients ignore the cookie; this is
  the documented devise-jwt fix.
- **JWT signing key** is `Rails.application.secret_key_base` (override
  with `DEVISE_JWT_SECRET`), not `credentials.secret_key_base` — the
  latter is nil wherever `config/master.key` is absent, and warden-jwt
  then signs tokens that fail every later verification with a bare 401.
- **Avo needs Propshaft + Cookies + Session + Flash** middleware — all
  present in `api/config/application.rb`. Don't remove without verifying
  `/avo` still loads.
- **Rating recalculation runs at most once per match.** `RatingRecalculator`
  takes a row lock and refuses a match whose `rating_outcome` has left
  `pending`. A confirm racing the auto-confirm job, or a retried job, used
  to move the ratings again and count the match twice.
- **The phone is shared through one door.** `GET /players/:id` is the only
  payload that can carry a number, and only when `User#shares_phone_with?`
  says so: the toggle is on, the two of them accepted a challenge or played a
  match, and neither has blocked the other. `PublicUserSerializer` keeps it
  behind an Alba trait that is off by default, so the leaderboard and the
  public invite card cannot leak one.
- **An upload is validated before it becomes a blob.** `MeController` reads the
  file with Marcel — the declared `Content-Type` is a header the uploader
  writes — and `User` re-validates for Avo's file field. See
  `User::PHOTO_CONTENT_TYPES` and `PHOTO_MAX_BYTES`.
- **Production has no file-storage fallback.** Without `CLOUDINARY_*` it
  raises; `ALLOW_LOCAL_STORAGE=1` is the escape hatch. A silent `:local`
  fallback loses every photo on the next redeploy.
- **Chat is a WebSocket with the poll kept as a fallback.** `Message`
  broadcasts on `after_create_commit`; each chat screen polls whenever the
  socket is not confirmed live and stops when it is. Don't delete the poll —
  tunnels and proxies eat WebSockets. `is_mine` is not in the broadcast: one
  payload reaches both readers, and each client derives it from `sender_id`.
- **The socket authenticates on the same JWT**, passed as `?token=`, decoded by
  `Warden::JWTAuth::UserDecoder` in `ApplicationCable::Connection` — so the
  signature, the scope and the logout denylist are all checked the same way a
  REST request checks them.
- **A report is silent and separate from a block**: the reported player is
  never told; one open report per pair plus `Report::DAILY_LIMIT`.
- **A block closes conversations that already exist**, not just new ones:
  `Conversation#can_send_message?` re-checks it, so `MessagesController`
  gets it for free. Pass `blocked_ids:` when listing many conversations.
- **Avo fails closed** — see `AdminCredentials`. `admin`/`admin` applies in
  dev and test only; elsewhere an unset `AVO_USERNAME` locks Avo.
- **A response to an open posting is a challenge.** `OpenGame` holds the time,
  place and note; answering it creates a `Challenge` to the author with
  `open_game_id` set, so the match loop is untouched. `ChallengesController#accept`
  fills the posting (`OpenGame#fill_with!`, row-locked) and declines the other
  responses. A posting has no expiry job — `OpenGame.listed` is a time filter.
- **Match payload carries `challenge_id` and `reporter_id`.** Clients used
  to pair a match to a challenge by its two players, which attached a
  rematch to every earlier challenge between the same pair.

## Gotchas

- **Port 5432** is occupied (Docker on the dev machine), so the
  Postgres-16 cluster runs on **5433**. `database.yml` reflects this.
- **Port 3000** is occupied; web uses **5180** (strictPort) and Expo
  picks 8081.
- **Every deadline in the product is a job scheduled up to two weeks out**, and
  a lost one is silent — the match simply never confirms. `OverdueSweepJob`
  (hourly, `bin/rails duel:sweep`) is the floor under that. If you add another
  scheduled transition, add it to the sweep.
- **Action Cable's dev adapter is `async`, which is in-process.** A broadcast
  from `rails runner` or any other process will not reach a client connected to
  the running server — it looks like the socket is broken when it is not.
  Production is on the redis adapter and does not have this problem.
- **Auto-confirm** only fires while the dev server is running because
  ActiveJob is on the `:async` adapter in development. Production is
  wired to `:sidekiq` (`config/environments/production.rb`), which needs
  a `bundle exec sidekiq -C config/sidekiq.yml` worker and `REDIS_URL`.
- **Match-affecting fields** are validated in the model; controller
  checks `match.status_confirmed?` before triggering recalc.
- **WSL2 + Expo Go on phone**: needs cloudflared (or ngrok) for both
  Metro and the API. Setup docs in `docs/development.md`. Tunnel
  hostnames are whitelisted in `api/config/environments/development.rb`.
- **Tests**: `cd api && bundle exec rspec`. Specs cover the Glicko-2
  service, the challenge / match / conversation state machines, and the
  match + leaderboard + chat endpoints. Two request specs assert a
  *constant* query count so the leaderboard and inbox can't regress into
  an N+1. `spec/support/api_helpers.rb` logs in over the real `/login`
  and then drops the cookie jar, because Devise's session middleware
  would otherwise let the first user signed in win over later `Authorization`
  headers.

## Boundaries

- **Always**: put a rule in the API, never only in a client; reuse
  `PublicUserSerializer` for anything that shows a user; add a spec with a
  behaviour change; record a choice with a rejected alternative in
  `docs/decisions.md`.
- **Ask first**: a schema change on a table with data in it, a new gem or npm
  package, anything in auth or token handling, deleting files, changing the
  bundle id.
- **Never**: commit secrets or `.env`; weaken the phone-as-account rule or
  the one-door phone sharing to make a screen easier; drop the chat poll or
  the overdue sweep.

## Verification

Done means the checks CI runs pass locally for every project you touched:

- `cd api && bundle exec rubocop && bundle exec rspec`
- `cd web && npm run lint && npm run build` (the build runs `tsc -b`)
- `cd mobile && npx tsc --noEmit && npm run lint`

A screen change is run, not just compiled: web in the browser, mobile in
Expo (simulator or Expo Go), and the report says what was looked at. If a
platform could not be checked, say which and why, rather than implying it
was.

## Running things

Full setup in `docs/development.md`. The loop: API `cd api && bin/rails
server -p 3030 -b 127.0.0.1`, web `cd web && npm run dev`, mobile
`cd mobile && npx expo start`. Avo is at `localhost:3030/avo`, `admin` /
`admin` in dev.
