---
paths:
  - "web/**"
---

# Web rules (React 19 + Vite, `web/`)

- `verbatimModuleSyntax: true`: a type-only import is `import type`, or Vite
  fails at runtime, not at build.
- API client `src/api.ts`, auth context `src/auth.tsx`, socket `src/cable.ts`,
  translations `src/i18n.ts`. The dev server is on **5180** (strictPort).
- Every string goes through `t()` with a key present in ru, kk and en;
  `node ../scripts/check-i18n.mjs src/i18n.ts src` is what CI runs. Dates and
  "5 min ago" come from `Intl` in the current language, not hand-built.
- Colours, radii and type sizes come from `design/tokens.json`; edit it and
  run `node scripts/build-tokens.mjs` (writes `src/tokens.css` and the app's
  `lib/tokens.ts`; CI runs it with `--check`). Never a raw hex or a Tailwind
  palette colour (`green-600`, `amber-500`) in a component.
- Light and dark follow the system (`dark:` is `prefers-color-scheme`).
  `--primary` is signal orange with dark ink on it; orange *text* (links) is
  `text-hot-text`. Wins are `text-win`, losses `text-loss`; red is for errors
  and dangerous confirmations only. Icons are lucide-react, never emoji.
- Unbounded (`.num`, `.heading`) for numbers and short headings only; all
  other text is Inter. A player's face is `components/Avatar.tsx`.
- At ≤640px the bottom tab bar replaces the footer: keep `main`'s bottom
  padding, and check the page at 390px for horizontal scroll, in kk too.
- Shared form pieces: `src/components/WhenPicker.tsx` with `src/lib/when.ts`.
- Done: `npm run lint && npm run build`, and the page opened in a browser at
  phone width (390px) as well as desktop.
