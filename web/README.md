# web — Duel's React client

Vite + React 19 + TypeScript + Tailwind v4, talking to the Rails API in
`../api`.

## Running it

```bash
npm install
npm run dev        # http://localhost:5180, strict port
```

Port 3000 is usually taken on the dev machine, so this one is pinned to
**5180** with `strictPort` — the API's CORS list assumes that origin. Requests
go to `/api`, which `vite.config.ts` proxies to `http://127.0.0.1:3030` and
strips the prefix from, so development needs no CORS at all.

## Checks

```bash
npm run build      # tsc -b && vite build
npm run lint
```

`verbatimModuleSyntax` is on, so **every type-only import needs the `type`
keyword** — miss it and Vite fails at runtime rather than at typecheck.

## The shape of it

| Concern | Where |
| --- | --- |
| API client and every response type | `src/api.ts` |
| Auth context, JWT in localStorage | `src/auth.tsx` |
| Translations, ru / kk / en in one file | `src/i18n.ts` |
| Screens | `src/pages/` |
| The kit | `src/components/ui.tsx` (app's own) and `src/components/ui/` (shadcn) |
| Routes | `src/App.tsx` — a manual table, small enough to read |

Colours live in Tailwind tokens on the shadcn palette; the brand sits in
`--primary`. Reach for a token, not a hex.
