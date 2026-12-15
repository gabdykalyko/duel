---
paths:
  - "api/**"
---

# API rules (Rails 8.1, `api/`)

## Where things live

| Concern | File |
| --- | --- |
| Routes | `config/routes.rb` |
| Glicko-2, +400 cap, once per match | `app/services/rating_recalculator.rb` |
| Auto-confirm (48h) / lost-job floor | `app/jobs/match_auto_confirm_job.rb`, `app/jobs/overdue_sweep_job.rb` (`bin/rails duel:sweep`) |
| Telegram sign-in | `app/controllers/telegram_logins_controller.rb`, `app/models/telegram_login.rb` (`confirm_with!`, `claim!`), `app/services/telegram_update.rb` (the bot), `app/services/telegram_bot.rb` (Bot API), `app/controllers/telegram_webhook_controller.rb`, dev stand-in `app/controllers/dev/telegram_logins_controller.rb` |
| Privacy, phone sharing | `app/serializers/public_user_serializer.rb`, `User#shares_phone_with?`, `app/services/player_card.rb` (the card, API and site) |
| The rating table | `app/services/leaderboard.rb` (`GET /players` and the site's `/rating`) |
| Signup hook | `User#seed_default_ratings` (after_create) |
| Challenges and results (API and site) | `app/models/challenge.rb` (`issue`, `accept_by!`, `cancel_by!`, `schedule_by`, …), `app/models/match.rb` (`report`, `confirm_by!`, `dispute_by!`, `correct_by`, …), `ActionRefused`; the site's list `app/services/game_card.rb` |
| Conversation gating, blocks | `app/models/conversation.rb` (`can_send_message?`, `open_by`, `post_by`), `User#block!`, `app/services/inbox.rb` (the list, API and site) |
| Open postings | `app/models/open_game.rb` (`answer`, `take_down!`), `app/services/open_game_feed.rb` (the feed, API and site), `app/controllers/open_games_controller.rb` |
| Reports | `app/models/report.rb` (`Report.file`), `app/controllers/reports_controller.rb`, `app/avo/resources/report.rb` |
| League | `app/models/league/` (`Season`, `Standings`), `app/controllers/league_controller.rb`, `app/avo/actions/*_league_season.rb` |
| Club ladders | `app/models/ladder.rb` (`refusal`, `settle`), `app/controllers/ladders_controller.rb`; challenging is `POST /challenges` with `ladder_id` |
| Weekend arena | `app/models/arena.rb` (`pair!`, `record!`, `finish!`), `app/controllers/arenas_controller.rb` and the site's `site/arenas_controller.rb` (host-only actions) |
| Shared match card | `app/services/match_card.rb`, `app/controllers/share_controller.rb` (public `/s/:token`) |
| The site after sign-in (ADR 0002): layout, menu, sign-in page, gates | `app/controllers/site_controller.rb`, `app/controllers/site/`, `app/views/layouts/site.html.erb`, `app/views/site/`, `app/helpers/site_helper.rb`, `app/models/site_nav.rb` (where the menu goes), `lib/constraints/site_page.rb`, Stimulus in `app/javascript/controllers/` (import map, `config/importmap.rb`) |
| The site's words | `config/locales/app.*.yml` (generated from `mobile/lib/i18n.ts` by `scripts/build-i18n.mjs`, `t("app.…")`), `config/locales/site.*.yml` (what only the site says) |
| Public pages (landing, `/i/:token`, documents; ru, kk under `/kk`) | `app/controllers/public_controller.rb`, `pages_controller.rb`, `app/views/pages/`, `app/views/layouts/public.html.erb`, `config/locales/pages.{ru,kk}.yml`, Tailwind in `app/assets/tailwind/` |
| Notifications and the profile (API and site) | `Notification#href` / `#read!`, `User.photo_upload_error`, `User#follow_court`, `RecapShare.year_card_for`, `Conversation.open_support_for`, `AccountDeletion`; the site's `site/notifications_controller.rb`, `site/me_controller.rb` |
| Live chat | `app/channels/` (the app), `Message#refresh_pages` (a Turbo refresh for the site's pages; the poll stays in both) |
| Push to phones | `app/models/push_device.rb`, `app/services/push_sender.rb`, `app/jobs/push_notification_job.rb` (after every `Notification`), `config/locales/push.*.yml` — kind and id only, never a name or a message |
| Universal links | `app/controllers/app_links_controller.rb` (`/.well-known/*`, from `APPLE_TEAM_ID`, `ANDROID_CERT_SHA256`; `PATHS` equal to `mobile/app.json`'s Android `intentFilters`, a spec checks) |
| The old `/app/...` addresses | `app/controllers/app_redirects_controller.rb` (`TABLE`, 301 to the site's page) |
| Spec helpers, factories | `spec/support/`, `spec/factories/` |

## Conventions

- Serializers are **alba**. Responses wrap entities: `{ user: ... }`,
  `{ challenges: [...] }`. Anything that shows a user goes through
  `PublicUserSerializer`.
- `enum :status, ..., prefix: true`, so call sites read `match.status_confirmed?`.
- Zeitwerk loads every `app/*` subdir; a new top-level one needs a restart.
- Self-referential `t.references` (`challenger`, `opponent`, `player1`,
  `blocker`, `requester`) always take `foreign_key: { to_table: :users }`.
- Match-affecting fields are validated in the model; the controller checks
  `match.status_confirmed?` before a recalculation.
- Every scheduled transition is a job up to two weeks out, and a lost one is
  silent. A new one goes into `OverdueSweepJob` too — game reminders do
  (`Challenge.due_reminder`, `GameReminderJob`).
- A list of conversations takes `blocked_ids:` so `can_send_message?` does not
  query blocks per row.
- `OpenGame#fill_with!` is row-locked; a posting has no expiry job —
  `OpenGame.listed` is a time filter.
- Reports: one open report per pair (partial unique index) plus
  `Report::DAILY_LIMIT`; the reported player is never notified and
  `GET /reports` returns only your own.

## Wiring that looks removable and is not

- **`devise_for :users, skip: :all`** keeps the warden mapping and generates
  no routes; `POST /auth/telegram/poll` is the JWT dispatch request (the
  phone app). `POST /auth/telegram/session` is the same poll for the site's
  sign-in page and answers with the session cookie, never a JWT.
- **Two credentials**: a Bearer JWT (phone) or the `_duel_session` cookie
  (the site, httpOnly, Lax). `ApplicationController` checks CSRF
  (`X-CSRF-Token`, from `GET /auth/csrf`) on every request signed in by the
  cookie; Bearer and anonymous requests skip it. Tests keep forgery
  protection on (`ApplicationController.allow_forgery_protection` is true in
  test): a new anonymous POST that signs someone in has to check it too.
- **The JWT is signed with `Rails.application.secret_key_base`** (or
  `DEVISE_JWT_SECRET_KEY`), not `credentials.secret_key_base`, which is nil without
  `master.key` and yields tokens that all fail with a bare 401.
- **The socket authenticates on the same JWT** (`?token=`), decoded by
  `Warden::JWTAuth::UserDecoder` in `ApplicationCable::Connection`, so the
  logout denylist applies to it; without a token, on the session cookie
  (warden runs on the handshake).
- **Every Avo resource needs a controller** in `app/controllers/avo/`, or its
  page is a NameError; `spec/requests/avo_spec.rb` opens them all.
- **Avo needs Propshaft + Cookies + Session + Flash + Rack::MethodOverride**
  middleware; check `/avo` loads after touching them. Without MethodOverride
  its edit and delete forms (POST + `_method`) silently fail — they did until
  20 October 2026. Avo fails closed (`AdminCredentials`): `admin` /
  `admin` only in dev and test.
- **The glicko2 gem works on Glicko-2's internal scale.** Go through
  `Glicko2::Rating.from_glicko_rating` / `#to_glicko_rating`; passing 1500 and
  350 to `Rating.new` ran every rating 173× off until 13 October 2026.
- **Gone users resolve to nobody.** `User.find_for_jwt_authentication` returns
  only `User.active`, and `hidden_user_ids` includes suspended and deleted
  users. A new way for one player to reach another checks
  `Conversation.allowed_between?`, which already says no to both.
- **`RatingRecalculator` takes a row lock** and refuses a match whose
  `rating_outcome` has left `pending`; a racing confirm or a retried job used
  to count a match twice.
- **Uploads are checked with Marcel before they become a blob**, and `User`
  re-validates for Avo (`PHOTO_CONTENT_TYPES`, `PHOTO_MAX_BYTES`).
- **Production storage has no silent fallback.** `ACTIVE_STORAGE_SERVICE`
  is `local` (the `duel-storage` volume) or `s3` (`S3_*`, PS Cloud); anything
  else raises at boot. Never a CDN abroad for photos. The old
  `ALLOW_LOCAL_STORAGE=1` still means local.
- **The webhook trusts only `X-Telegram-Bot-Api-Secret-Token`** (an HMAC of
  `secret_key_base`, registered by `bin/rails telegram:set_webhook`, which the
  entrypoint runs on boot). The poll answers a wrong secret exactly like an
  unknown token.
- **`GET /i/:token` is a page and an API call.** `Constraints::PageRequest`
  routes it to `PagesController` unless it came through `/api` or asks for
  JSON first. A new public page on a path the API also has needs the same
  constraint.
- **The site's pages share paths with the API** (`/faq`, `/players/12`,
  `/logout`). `Constraints::SitePage` gives a path to the site only when the
  raw Accept header leads with `text/html` or Turbo's stream type and the
  request did not come through `/api` (`ApiPrefix`, every environment). So a
  site route goes **above** the API's route on the same path in
  `config/routes.rb`, and a request spec for a page sends
  `SiteHelpers::HTML` (`open_page`); a spec without an Accept header is an
  API call. The site signs in only by the session cookie
  (`SiteController#current_player` reads `warden.user`, never a strategy, so
  a Bearer token is not a site session).
- **A site page calls the same model or service as the API's action**, never
  a copy of its checks: move a rule out of an API controller into the model
  first (`User#declare_level!`, `Faq`, `Changelog`, `Leaderboard`,
  `PlayerCard`, `Challenge.issue`, `Ladder#set_away`, `OpenGameFeed`, `OpenGame#answer`, `Challenge#accept_by!` and the rest, `Match.report`
  and the rest, `Conversation.open_by`, `#post_by`, `User#block!`, `Report.file`,
  `Notification#href`, `User#follow_court`, `Conversation.open_support_for`). A refusal the API answers with 403 or 422 is `ActionRefused`. A site form answers
  with a redirect back (`SiteController#back_with`) and the model's message.
- **Old addresses**: the app's web build's `/app/...` (`AppRedirectsController::TABLE`)
  and the old `web/` client's `/leaderboard`, `/signup`, `/welcome` (in
  `config/routes.rb`) redirect for good (301) to the site's page, the query
  kept; a path the site answers itself must not be in either, or it
  redirects to itself.
- **Public pages use only token colours** (`app/assets/tailwind/application.css`
  resets Tailwind's palette); `tokens.css` there is generated — edit
  `design/tokens.json` and run `node scripts/build-tokens.mjs`.
- **`phone`, `secret` and `code` are filtered from logs**
  (`config/initializers/filter_parameter_logging.rb`); keep it that way.
- **`Message` broadcasts on `after_create_commit`** without `is_mine`; each
  client derives it from `sender_id`.

## Dev environment

- Drawing the shared match card needs libvips and a DejaVu font. CI installs
  both; without them only `MatchCard#png` and its spec fail, the app still
  boots: `ruby-vips` is in the Gemfile with `require: false` and SvgRaster
  requires it when drawing. Do not drop the `require: false`.

- ActiveJob and Action Cable are `:async` in development, i.e. in-process:
  auto-confirm fires only while the server runs, and a broadcast from
  `rails runner` never reaches a connected client. Production uses Solid
  Queue inside Puma (`config/queue.yml`, `SOLID_QUEUE_IN_PUMA`), recurring
  tasks in `config/recurring.yml` (the hourly sweep is one), Solid Cable for
  the socket and Solid Cache for Rack::Attack — all in the main database, no
  Redis.
- Tunnel hostnames for a phone on WSL2 are allowed in
  `config/environments/development.rb`.

## The contract (OpenAPI)

- An endpoint the app calls gets a spec in `spec/openapi/` (rswag): its
  parameters and a strict response schema (`spec/swagger_helper.rb` holds the
  shared ones). Then `bin/openapi` rewrites `swagger/openapi.yaml`, and
  `cd mobile && npm run openapi` the app's types; commit both. CI fails when
  either is stale. Behaviour stays in `spec/requests/`.

## The site's words

- What the app says too comes from `mobile/lib/i18n.ts`: run `node
  scripts/build-i18n.mjs` after changing it and commit `app.*.yml` (CI
  checks). In a view, `t("app.board.you")` for the app's `t("board.you")`.
  Plurals are the app's (`config/locales/plurals.rb`). Only words the app has
  no screen text for go in `site.*.yml`, in ru, kk and en.

## Tests

- `bundle exec rubocop && bundle exec rspec`; CI also runs brakeman,
  bundler-audit and `rails zeitwerk:check`.
- `spec/support/api_helpers.rb` signs in over the real `/auth/telegram` and
  `/auth/telegram/poll` (the bot's confirmation through
  `TelegramLogin#confirm_with!`), then drops the cookie jar, or Devise's session would let the
  first user signed in win over later `Authorization` headers.
- Two request specs assert a *constant* query count (leaderboard, inbox), as
  does the open-postings feed. A list endpoint gets one too.

## Releases

- A change a player would notice gets an entry in `config/changelog.yml`
  ("What's new") in ru / kk / en, in plain words, with the next id.
