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
- Shared form pieces: `src/components/WhenPicker.tsx` with `src/lib/when.ts`.
- Done: `npm run lint && npm run build`, and the page opened in a browser at
  phone width (390px) as well as desktop.
