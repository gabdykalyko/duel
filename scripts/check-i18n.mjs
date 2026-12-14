#!/usr/bin/env node
// Two checks on a client's translation bundle, run by CI for the app (mobile/):
//   1. ru, kk and en carry the same keys, so no language falls back silently;
//   2. every literal key the code asks for exists, because a `defaultValue`
//      hides a missing one — mobile shipped fifteen buttons in English that way.
// Keys built at runtime (t(`levels.${x}`)) are checked only by their prefix.
//
//   node scripts/check-i18n.mjs <bundle.ts> <source dir>...
import fs from "node:fs"
import path from "node:path"

const [bundle, ...dirs] = process.argv.slice(2)
if (!bundle || dirs.length === 0) {
  console.error("usage: check-i18n.mjs <bundle.ts> <source dir>...")
  process.exit(64)
}

const src = fs.readFileSync(bundle, "utf8")
const literal = src.match(/^const resources = (\{[\s\S]*?^\})/m)
if (!literal) {
  console.error(`${bundle}: no \`const resources = { ... }\` block`)
  process.exit(1)
}
const resources = new Function(`return (${literal[1]})`)()

const flatten = (obj, prefix = "") =>
  Object.entries(obj).flatMap(([k, v]) =>
    v && typeof v === "object" && !Array.isArray(v) ? flatten(v, `${prefix}${k}.`) : [`${prefix}${k}`],
  )

const langs = Object.keys(resources)
const keys = Object.fromEntries(langs.map((l) => [l, new Set(flatten(resources[l].translation))]))
const all = new Set(langs.flatMap((l) => [...keys[l]]))
// i18next plural forms differ by language (ru has _few and _many, en does not).
const base = (k) => k.replace(/_(zero|one|two|few|many|other)$/, "")
const has = (l, k) => keys[l].has(k) || [...keys[l]].some((x) => base(x) === k)

const problems = []
for (const k of all) {
  const missing = langs.filter((l) => !has(l, base(k)))
  if (missing.length) problems.push(`${k}: missing in ${missing.join(", ")}`)
}

const files = []
const walk = (d) => {
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const p = path.join(d, e.name)
    if (e.isDirectory()) {
      if (e.name !== "node_modules" && !e.name.startsWith(".")) walk(p)
    } else if (/\.tsx?$/.test(e.name) && path.resolve(p) !== path.resolve(bundle)) files.push(p)
  }
}
dirs.forEach(walk)

const known = (k) => langs.every((l) => has(l, k) || [...keys[l]].some((x) => x.startsWith(`${k}.`)))
for (const f of files) {
  const text = fs.readFileSync(f, "utf8")
  for (const m of text.matchAll(/\bt\(\s*["'`]([a-z][\w]*(?:\.[\w]+)+)["'`]/g)) {
    if (!known(m[1])) problems.push(`${f}: t("${m[1]}") has no translation`)
  }
  for (const m of text.matchAll(/\bt\(\s*`([a-z][\w]*(?:\.[\w]+)*)[._]\$\{/g)) {
    const prefix = m[1]
    if (!langs.every((l) => [...keys[l]].some((x) => x.startsWith(prefix)))) {
      problems.push(`${f}: t(\`${prefix}…\`) matches no key`)
    }
  }
}

if (problems.length) {
  console.error([...new Set(problems)].sort().join("\n"))
  console.error(`\n${problems.length} translation problem(s) in ${bundle}`)
  process.exit(1)
}
console.log(`${bundle}: ${all.size} keys in ${langs.join(", ")}, ${files.length} files checked`)
