# api — Duel's Rails backend

Rails 8.1. Serves the JSON API for the Expo app in `mobile/` (iOS, Android
and its web build under `/app`), the public pages (`PublicController`: the
landing, a player's card, shared cards, the documents) and the Avo admin at
`/avo`.

## Running it

```bash
bundle install
bin/rails db:setup                       # Postgres 16 on port 5433
bin/rails server -p 3030 -b 127.0.0.1
```

Port 5432 is usually taken by something else on the dev machine, so the
cluster runs on **5433** and `config/database.yml` says so. Either use the
system cluster or `docker compose up -d` from the repo root — never both,
they want the same port. Reaching the container needs `DATABASE_HOST=127.0.0.1`,
because it only speaks TCP while `database.yml` defaults to the Unix socket.

## Tests

```bash
bundle exec rspec                        # 350 examples
bundle exec rubocop
bundle exec brakeman
bin/rails zeitwerk:check
```

Two request specs pin a *constant* query count, so the leaderboard and the
inbox cannot slide back into an N+1. `spec/support/api_helpers.rb` signs in
over the real `/auth/telegram` and `/auth/telegram/poll` (the bot's
confirmation written straight to the row) and then drops the cookie jar — Devise's session
middleware would otherwise let the first user signed in win over every later
`Authorization` header.

## The shape of it

| Concern | Where |
| --- | --- |
| Routes | `config/routes.rb` |
| Rating maths | `app/services/rating_recalculator.rb` (Glicko-2) |
| Signing in (Telegram bot) | `app/controllers/telegram_logins_controller.rb`, `app/models/telegram_login.rb`, `app/services/telegram_update.rb`, `app/services/telegram_bot.rb`, `app/controllers/telegram_webhook_controller.rb` |
| Privacy | `app/serializers/public_user_serializer.rb` |
| Safety | `app/models/block.rb`, `app/models/report.rb` |
| Admin | `app/avo/resources/`, `app/controllers/avo/` |
| Background work | `app/jobs/` — `:async` in dev, Solid Queue inside Puma in production (`config/queue.yml`, `config/recurring.yml`) |

Serializers are **alba**, not jsonapi-serializer. Responses wrap entities:
`{ user: … }`, `{ challenges: […] }`.

## Environment

Nothing is required in development — without a bot, signing in goes through a
stand-in page (`/dev/telegram/<token>`), storage is the local disk, and Avo
takes `admin` / `admin`.

| Variable | What it does |
| --- | --- |
| `DATABASE_HOST` | Set to `127.0.0.1` for the Docker Postgres |
| `DEVISE_JWT_SECRET_KEY` | JWT signing key (the old `DEVISE_JWT_SECRET` is still read); falls back to `secret_key_base` |
| `AVO_USERNAME` / `AVO_PASSWORD` | Avo basic auth. Unset outside dev locks Avo |
| `TELEGRAM_BOT_TOKEN` | The bot everybody signs in through; without it, development uses the stand-in page and production has no way in |
| `ACTIVE_STORAGE_SERVICE` | `local` (a disk that persists) or `s3` with `S3_ENDPOINT`, `S3_BUCKET`, `S3_REGION`, `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY`. Production refuses to boot without it |
| `SOLID_QUEUE_IN_PUMA` | Runs the jobs inside Puma, in production |
| `APP_HOST` | Host used to build photo URLs |

More in [../docs/development.md](../docs/development.md) and
[../docs/decisions.md](../docs/decisions.md).
