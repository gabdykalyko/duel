# Duel — project context for coding agents

A monorepo: Rails (the API and the whole website) + one Expo app for sports
ratings, peer challenges, and chat. Tennis-first, multi-sport-ready.
Targeted at the Almaty / Kazakhstan tennis community. UI in ru / kk / en.

```
api/      Rails 8.1 — the API and the site (Turbo, Tailwind); Postgres 16 on 5433, Devise + devise-jwt, alba,
          Avo, glicko2; Solid Queue inside Puma, Solid Cable, Solid Cache
mobile/   Expo SDK 58 + React Native 0.88 + expo-router (dev: localhost:8081);
          iOS and Android only; the website is Rails (ADR 0002 in hokage-ops)
docs/     decisions.md (why), surfaces.md (what is on the site, what in the app),
          roadmap.md (what next), deployment.md, development.md
```

**Per-project rules live in `.claude/rules/{api,mobile}.md`** and load when
you touch that directory. Another agent reading this file through `AGENTS.md`
should open the one for the project it works on.

## Rules every client has to keep

The API enforces each of these; a client only renders its answers and errors.
Reasons and rejected alternatives are in `docs/decisions.md`.

- **A Telegram is the account**, the same way in as `dentistry` and
  `mybudget`: "Войти через Telegram", a confirmation in the Duel bot, and the
  client that started it (and holds its secret) gets the JWT from
  `POST /auth/telegram/poll`, once. No passwords, no codes. The phone is an
  optional profile field.
- **The phone is shared through one door**: only `GET /players/:id`, only when
  `User#shares_phone_with?` (toggle on, a challenge accepted or a match played,
  no block). Everything else that shows a user goes through
  `PublicUserSerializer`. Privacy is opt-out; the phone is opt-in.
- **Glicko-2**, not Elo. A match across a gap of more than 400 is recorded and
  moves no rating; `rating_outcome` (`pending` / `applied` / `skipped_gap`)
  lets a client say so. A rating is recalculated at most once per match.
- **Answering is accepting**: one message until answered. **A block** refuses
  and closes conversations that already exist. **A report** is silent and
  separate from a block.
- **A response to an open posting is a challenge** with `open_game_id`;
  accepting one fills the posting and declines the rest.
- **A match carries `challenge_id` and `reporter_id`**; never pair a match to a
  challenge by its two players.
- **Chat is a WebSocket with the poll kept as a fallback.** Tunnels and proxies
  eat WebSockets; don't delete the poll.
- **The site and the app share the core** (ADR 0002 in `hokage-ops`): a
  feature in the "both" rows of `docs/surfaces.md` changes on both sides in
  one PR, or the PR links the task for the other side.

## Boundaries

- **Always**: put a rule in the API, never only in a client; reuse
  `PublicUserSerializer` for anything that shows a user; add a spec with a
  behaviour change; record a choice with a rejected alternative in
  `docs/decisions.md`.
- **Ask first**: a schema change on a table with data in it, a new gem or npm
  package, anything in auth or token handling, deleting files, changing the
  bundle id.
- **Never**: commit secrets or `.env`; weaken the sign-in's secret, single-use
  claim or webhook check, or the one-door phone sharing, to make a screen
  easier; drop the chat poll or the overdue sweep.

## Verification

Done means the checks CI runs pass locally for every project you touched:

- `cd api && bundle exec rubocop && bundle exec rspec`
- `cd mobile && npx tsc --noEmit && npm run lint`
- `node scripts/check-i18n.mjs` for a bundle you changed (see the rules files)

A screen change is run, not just compiled: a page of the site in the browser
at 390 and 1280 px (ru and kk), the app in Expo (simulator or Expo Go), and
the report says what was looked at. If a
platform could not be checked, say which and why, rather than implying it
was.

An edited Ruby file under `api/` is autocorrected by a hook
(`.claude/hooks/format-ruby.sh`); what rubocop cannot fix comes back to you in
the same turn. Another hook (`guard-edits.sh`) refuses edits to `schema.rb`, a
committed migration, keys and `.env`. Two skills carry the routine:
`add-endpoint` (the checklist across the API and the app) and `verify-screen`
(running the apps and looking at a screen in a headless browser).

## Running things

Full setup in `docs/development.md`. Port 5432 and 3000 are taken on the dev
machine, hence Postgres on 5433. The loop: API and public pages `cd api &&
bin/rails server -p 3030 -b 127.0.0.1`, the app `cd mobile && npx expo start`
(Expo Go or a simulator). Avo is at `localhost:3030/avo`, `admin` /
`admin` in dev.

Deploy: `DEPLOY.md` (Coolify on the `hokage` server, next to `dentistry`).
The phone app's builds and the store release checklist are in
`docs/deployment.md`.
