#!/usr/bin/env node
// design/tokens.json is the one source of Duel's colours, type, radii and
// spacing. This writes it out for each client:
//   web/src/tokens.css                CSS custom properties, light and dark by the system setting
//   api/app/assets/tailwind/tokens.css the same, for the public pages Rails renders
//   mobile/lib/tokens.ts              a typed object for StyleSheet, light and dark
// The Docker build copies each project on its own, so the outputs are
// committed; CI runs `--check` to fail when one is out of date.
//
//   node scripts/build-tokens.mjs [--check]
import fs from "node:fs"
import path from "node:path"
import { fileURLToPath } from "node:url"

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..")
const tokens = JSON.parse(fs.readFileSync(path.join(root, "design/tokens.json"), "utf8"))
const check = process.argv.includes("--check")

const kebab = (s) => s.replace(/([a-z0-9])([A-Z])/g, "$1-$2").toLowerCase()
const banner = "Generated from design/tokens.json by scripts/build-tokens.mjs — do not edit."

// Every colour exists in both themes, or one of them silently falls back.
const { light, dark } = tokens.color
const missing = [
  ...Object.keys(light).filter((k) => !(k in dark)).map((k) => `dark.${k}`),
  ...Object.keys(dark).filter((k) => !(k in light)).map((k) => `light.${k}`),
]
if (missing.length) {
  console.error(`design/tokens.json: missing ${missing.join(", ")}`)
  process.exit(1)
}

const colorVars = (theme, indent) =>
  Object.entries(theme).map(([k, v]) => `${indent}--duel-${kebab(k)}: ${v};`).join("\n")

const css = `/* ${banner} */
:root {
${colorVars(light, "  ")}
${Object.entries(tokens.radius).map(([k, v]) => `  --duel-radius-${k}: ${v}px;`).join("\n")}
${Object.entries(tokens.space).map(([k, v]) => `  --duel-space-${k}: ${v}px;`).join("\n")}
${Object.entries(tokens.type).map(([k, v]) => `  --duel-text-${kebab(k)}: ${v}px;`).join("\n")}
  color-scheme: light;
}

@media (prefers-color-scheme: dark) {
  :root {
${colorVars(dark, "    ")}
    color-scheme: dark;
  }
}
`

const ts = `// ${banner}
export const palette = ${JSON.stringify({ light, dark }, null, 2)} as const

export type Palette = { [K in keyof typeof palette.light]: string }

export const radius = ${JSON.stringify(tokens.radius, null, 2)} as const

export const space = ${JSON.stringify(tokens.space, null, 2)} as const

export const typeScale = ${JSON.stringify(tokens.type, null, 2)} as const
`

const outputs = [
  [path.join(root, "web/src/tokens.css"), css],
  [path.join(root, "api/app/assets/tailwind/tokens.css"), css],
  [path.join(root, "mobile/lib/tokens.ts"), ts],
]

let stale = 0
for (const [file, body] of outputs) {
  const rel = path.relative(root, file)
  const current = fs.existsSync(file) ? fs.readFileSync(file, "utf8") : null
  if (current === body) continue
  if (check) {
    console.error(`${rel} is out of date: run node scripts/build-tokens.mjs`)
    stale++
  } else {
    fs.writeFileSync(file, body)
    console.log(`wrote ${rel}`)
  }
}
process.exit(stale ? 1 : 0)
