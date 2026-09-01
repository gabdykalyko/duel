# api — Duel's Rails backend

Rails 8.1 in API-only mode. Serves every client: the React app in `web/`,
the Expo app in `mobile/`, and the Avo admin at `/avo`.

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
over the real `/otp/verify` and then drops the cookie jar — Devise's session
middleware would otherwise let the first user signed in win over every later
`Authorization` header.

## The shape of it

| Concern | Where |
| --- | --- |
| Routes | `config/routes.rb` |
| Rating maths | `app/services/rating_recalculator.rb` (Glicko-2) |
| Signing in | `app/controllers/otp_controller.rb`, `app/services/otp_delivery.rb` |
| Privacy | `app/serializers/public_user_serializer.rb` |
| Safety | `app/models/block.rb`, `app/models/report.rb` |
| Admin | `app/avo/resources/`, `app/controllers/avo/` |
| Background work | `app/jobs/` — `:async` in dev, Sidekiq in production |

Serializers are **alba**, not jsonapi-serializer. Responses wrap entities:
`{ user: … }`, `{ challenges: […] }`.

## Environment

Nothing is required in development — codes print to the log, storage is the
local disk, and Avo takes `admin` / `admin`.

| Variable | What it does |
| --- | --- |
| `DATABASE_HOST` | Set to `127.0.0.1` for the Docker Postgres |
| `DEVISE_JWT_SECRET` | JWT signing key; falls back to `secret_key_base` |
| `AVO_USERNAME` / `AVO_PASSWORD` | Avo basic auth. Unset outside dev locks Avo |
| `TELEGRAM_GATEWAY_TOKEN` | Sends real one-time codes instead of logging them |
| `CLOUDINARY_*` | File storage. Production refuses to boot without it |
| `ALLOW_LOCAL_STORAGE` | Escape hatch for a production host whose disk persists |
| `REDIS_URL` | Sidekiq, in production |
| `APP_HOST` | Host used to build photo URLs |

More in [../docs/development.md](../docs/development.md) and
[../docs/decisions.md](../docs/decisions.md).
