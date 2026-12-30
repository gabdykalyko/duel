#!/usr/bin/env node
// The app's plural forms, as a phone picks them: every plural key in ru and kk
// at 1, 2, 5, 21 and 90. Hermes has no Intl.PluralRules, so the app brings its
// own (mobile/lib/plurals.ts); Node has the real one to hold it against.
// Needs mobile/node_modules (i18next).
//
//   node scripts/check-plurals.mjs
import assert from "node:assert/strict"
import fs from "node:fs"
import path from "node:path"
import { createRequire } from "node:module"
import { fileURLToPath } from "node:url"
import { installPluralRules, pluralCategory } from "../mobile/lib/plurals.ts"

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..")

for (const lng of ["ru", "kk", "en"]) {
  const real = new Intl.PluralRules(lng)
  for (let n = 0; n <= 1000; n++) assert.equal(pluralCategory(lng, n), real.select(n), `${lng} ${n}`)
}

// From here on, a phone.
installPluralRules()
const i18n = createRequire(path.join(root, "mobile/package.json"))("i18next")
const src = fs.readFileSync(path.join(root, "mobile/lib/i18n.ts"), "utf8")
const resources = new Function(`return (${src.match(/^const resources = (\{[\s\S]*?^\})/m)[1]})`)()
await i18n.init({ resources, lng: "ru", fallbackLng: "ru", interpolation: { escapeValue: false } })

const flatten = (obj, prefix = "") =>
  Object.entries(obj).flatMap(([k, v]) => (v && typeof v === "object" ? flatten(v, `${prefix}${k}.`) : [`${prefix}${k}`]))

const FORMS = { ru: { 1: "one", 2: "few", 5: "many", 21: "one", 90: "many" }, kk: { 1: "one", 2: "other", 5: "other", 21: "other", 90: "other" } }
let checked = 0
for (const [lng, forms] of Object.entries(FORMS)) {
  const flat = new Set(flatten(resources[lng].translation))
  const bases = new Set([...flat].filter((k) => /_(one|few|many|other)$/.test(k)).map((k) => k.replace(/_[a-z]+$/, "")))
  for (const key of bases) {
    for (const [count, form] of Object.entries(forms)) {
      assert.ok(flat.has(`${key}_${form}`), `${lng}: ${key}_${form} is missing`)
      const phrase = key.split(".").reduce((node, part, i, parts) => node?.[i === parts.length - 1 ? `${part}_${form}` : part], resources[lng].translation)
      const got = i18n.t(key, { lng, count: Number(count), interpolation: { skipOnVariables: true } })
      // Only the count is given, so the other placeholders stay as written.
      assert.equal(got, phrase.replaceAll("{{count}}", count), `${lng}: ${key} at ${count}`)
      assert.notEqual(got, key)
      checked++
    }
  }
}

const hint = (count) => i18n.t("rating.calibrating_hint_self", { lng: "ru", count }).split("ещё ")[1]
assert.deepEqual([1, 2, 5, 21, 90].map(hint), [
  "1 подтверждённый матч",
  "2 подтверждённых матча",
  "5 подтверждённых матчей",
  "21 подтверждённый матч",
  "90 подтверждённых матчей",
])
console.log(`plurals: ${checked} phrases in ru and kk take the right form`)
