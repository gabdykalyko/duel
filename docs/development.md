# Development guide

## Prerequisites

- **Ruby 3.3** (via [mise](https://mise.jdx.dev/))
- **Node 22** (`.nvmrc`; 22.13 or newer, which the next Expo SDK needs) + npm 10
- **Postgres 16**
- **Redis** (optional in dev — needed by Sidekiq in prod)
- **git**, **gh** CLI authenticated

This repo was set up on WSL2 Ubuntu. macOS / Linux work the same;
Windows native is not tested.

## First-time setup (Linux / WSL2)

```bash
# 1. mise (Ruby version manager)
curl https://mise.run | sh
echo 'eval "$(~/.local/bin/mise activate bash)"' >> ~/.bashrc
source ~/.bashrc

# 2. System packages
sudo apt update && sudo apt install -y \
  postgresql postgresql-contrib redis-server libpq-dev \
  libyaml-dev libssl-dev libreadline-dev zlib1g-dev build-essential

# 3. Ruby
mise use --global ruby@3.3
gem install rails bundler

# 4. Postgres user matching your OS user
sudo -u postgres createuser -s "$(whoami)"
```

## Ports

| Service                       | Port  | Notes                                    |
| ----------------------------- | ----- | ---------------------------------------- |
| Rails API                     | 3030  | bind 127.0.0.1                           |
| Postgres 16 cluster           | 5433  | port 5432 is assumed taken by Docker     |
| Redis                         | 6379  | default                                  |
| Web (Vite)                    | 5180  | strictPort: true                         |
| Mobile (Expo Metro)           | 8081  | falls back to 8082+ if taken             |
| Avo admin                     | 3030  | `/avo` (HTTP basic auth)                 |

## Running the stack

Three terminals:

```bash
# 1. API
cd api
bundle install
bin/rails db:setup        # only first time / on schema changes
bin/rails server -p 3030 -b 127.0.0.1

# 2. Web
cd web
npm install
npm run dev               # http://localhost:5180

# 3. Mobile
cd mobile
npm install
npx expo start            # press w for web target, scan QR for Expo Go
```

## Adding a new sport

```bash
# 1. Edit api/db/seeds.rb to append the sport
# 2. Run seeds
cd api && bin/rails db:seed

# 3. Backfill ratings for existing users (signup hook covers new users)
bin/rails runner '
  s = Sport.find_by!(slug: "padel")
  User.find_each { |u| u.ratings.find_or_create_by!(sport: s) }
'
```

## Common operations

### Postgres without sudo

The machine's own cluster needs `sudo pg_ctlcluster 16 main start` and stops
with the machine. `compose.yaml` in the repository root runs one in Docker
instead:

```bash
docker compose up -d
cd api && bin/rails db:setup
```

It binds the same port, 5433, so use one or the other — never both. The role
inside the container is named after your operating-system user and
authentication is off, which is what `api/config/database.yml` expects when it
names no username.

One difference: a container speaks TCP, not the Unix socket libpq reaches by
default. Set `DATABASE_HOST=127.0.0.1` — `api/.env` is read by dotenv in
development and test and is gitignored, so one line there covers every command:

```bash
echo 'DATABASE_HOST=127.0.0.1' > api/.env
```

Data lives in a named volume and survives `docker compose down`.

### Signing in locally

Signing in is "Войти через Telegram" and a confirmation in the bot
(docs/decisions.md, "One sign-in for every project"). Without
`TELEGRAM_BOT_TOKEN`, development needs no Telegram at all: the button opens a
page on the API (`/dev/telegram/<token>`, development only) that stands in for
the bot. Pick an existing player or type a Telegram user (a new one becomes a
new account) and press Confirm; the site or the app that started it signs in
by itself, through the same code the bot's buttons run.

To try the real bot, create a test bot in @BotFather, put its token in
`api/.env` as `TELEGRAM_BOT_TOKEN`, give the API a public HTTPS address (a
tunnel) and point the bot at it:

```bash
APP_HOST=<tunnel host> bin/rails telegram:set_webhook
```

The stand-in page then refuses (404), and t.me links lead to the bot.

### Run the test suite

```bash
cd api && bundle exec rspec
```

Needs the Postgres cluster up (`sudo pg_ctlcluster 16 main start`) and
nothing else — jobs run on the `:test` adapter and Redis is not involved.

### Reset rating data for a clean test
```bash
bin/rails runner '
  Match.destroy_all
  Rating.update_all(mu: 1500.0, rd: 350.0, volatility: 0.06, matches_played: 0)
  Challenge.where.not(status: :cancelled).destroy_all
  puts "reset"
'
```

### Manually trigger auto-confirm for a match
```bash
bin/rails runner 'MatchAutoConfirmJob.perform_now(<match_id>)'
```

### Inspect / fix data
- Browser: `http://localhost:3030/avo` (defaults `admin` / `admin`)
- Terminal: `bin/rails console`

## Phone testing via Expo Go (WSL2)

Phone needs to reach **both** Metro (8081) and the Rails API (3030).
Use cloudflared to tunnel the API; Expo's `--tunnel` flag handles
Metro.

```bash
# Terminal A — tunnel the Rails API
~/.local/bin/cloudflared tunnel --url http://localhost:3030
# copy the https://*.trycloudflare.com URL

# Terminal B — Expo with the API URL baked in
cd mobile
EXPO_PUBLIC_API_BASE=https://<that-url>.trycloudflare.com \
  npx expo start --tunnel
```

Then scan the QR with Expo Go on the phone.

`api/config/environments/development.rb` already whitelists
`*.trycloudflare.com`, `*.ngrok-free.app`, `*.ngrok.app`, and
`*.exp.direct` for Rails host authorization.

## Common errors

### `pg_connection: connection failed` from Rails
Postgres user mismatch. Confirm role exists:
```bash
psql -p 5433 postgres -c "SELECT rolname FROM pg_roles WHERE rolname='$(whoami)'"
```
If empty, run the createuser step from prerequisites.

### `verbatimModuleSyntax: requested module does not provide an export named X` (web)
A type was imported as a value. Change `import { X }` to
`import type { X }`. Web's `tsconfig.app.json` has
`verbatimModuleSyntax: true`.

### `text file busy` when chmod'ing a binary
Another process has it open. Wait for downloads to finish.

### Rails server won't bind to 3030
Check the pid file: `cat ~/duel/api/tmp/pids/server.pid`. Kill that
PID, remove the pid file, retry.

### Avo `/avo` returns 500
Likely missing middleware. Verify
`api/config/application.rb` keeps Cookies + CookieStore + Flash
between the `api_only = true` line and the closing `end`.

### Expo "remote gone away" on tunnel
Ngrok / Cloudflare service hiccup. Retry. If persistent, run
cloudflared yourself (per phone testing section above).
