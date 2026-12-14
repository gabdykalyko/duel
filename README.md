# Duel

Player ratings, peer challenges, and chat for sports in Kazakhstan.
Tennis-first, multi-sport-ready. UI in Russian / Kazakh / English.

## What's in here

```
api/      Rails 8.1 API + Postgres + Avo admin
web/      React + Vite client
mobile/   Expo (React Native) app — runs on iOS, Android, web
docs/     Setup, design decisions, roadmap
```

## Stack

| Layer    | Tech                                                  |
| -------- | ----------------------------------------------------- |
| API      | Rails 8.1, Postgres 16 (Solid Queue/Cable/Cache), Devise + JWT, Avo |
| Web      | React 19, Vite, TypeScript, Tailwind v4               |
| Mobile   | Expo SDK 58, React Native 0.88, expo-router           |
| Ratings  | Glicko-2 via the `glicko2` gem + custom +400 gap cap  |
| i18n     | ru (default) · kk · en                                |

## Quick start

```bash
# 1. Install Ruby 3.3, Node 22, Postgres 16 (see docs/development.md)

# 2. API → http://localhost:3030
cd api
bundle install
bin/rails db:setup
bin/rails server -p 3030 -b 127.0.0.1

# 3. Web → http://localhost:5180
cd web
npm install
npm run dev

# 4. Mobile → http://localhost:8081 (web target) or scan QR with Expo Go
cd mobile
npm install
npx expo start
```

## More docs

- [docs/development.md](docs/development.md) — full setup, ports, common
  workflows, phone testing
- [docs/decisions.md](docs/decisions.md) — design log: why Glicko-2, why
  message-first, why monorepo, etc.
- [docs/deployment.md](docs/deployment.md) — the move to one PS Cloud server
  with Coolify, plus the original Render, Vercel and EAS blueprints
- [docs/roadmap.md](docs/roadmap.md) — what's done, what's next, what's
  parked
- [docs/audit-2026-08-30.md](docs/audit-2026-08-30.md) — comprehensive
  product, UX, architecture, reliability, and security audit
- [CLAUDE.md](CLAUDE.md) — project context for coding agents
  (`AGENTS.md` is a symlink to it)
