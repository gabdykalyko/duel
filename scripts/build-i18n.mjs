#!/usr/bin/env node
// The app's strings for the site. mobile/lib/i18n.ts is the one source of the
// words a player sees in both clients (STANDARDS §8: a text on the site and in
// the app goes by the same key); this writes them out as Rails locale files,
// api/config/locales/app.{ru,kk,en}.yml, under the `app.` namespace, so a page
// says t("app.board.you") where a screen says t("board.you").
//
// - "{{name}}" becomes "%{name}";
// - i18next plurals (key_one, key_few, key_many, key_other) become one Rails
//   key with one/few/many/other (config/initializers/i18n_plurals.rb has the
//   rules); a missing "other" takes "many", then "one".
//
//   node scripts/build-i18n.mjs          write the files
//   node scripts/build-i18n.mjs --check  fail if they differ from what is committed (CI)
import fs from "node:fs"
import path from "node:path"
import { fileURLToPath } from "node:url"

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..")
const bundle = path.join(root, "mobile/lib/i18n.ts")
const outDir = path.join(root, "api/config/locales")
const check = process.argv.includes("--check")

const src = fs.readFileSync(bundle, "utf8")
const literal = src.match(/^const resources = (\{[\s\S]*?^\})/m)
if (!literal) {
  console.error(`${bundle}: no \`const resources = { ... }\` block`)
  process.exit(1)
}
const resources = new Function(`return (${literal[1]})`)()

const PLURAL = /^(.*)_(zero|one|two|few|many|other)$/

const convertString = (s) => s.replace(/\{\{\s*([\w.]+)\s*\}\}/g, "%{$1}")

function convert(value) {
  if (typeof value === "string") return convertString(value)
  if (Array.isArray(value)) return value.map(convert)
  if (value && typeof value === "object") {
    const out = {}
    const plurals = {}
    for (const [key, v] of Object.entries(value)) {
      const m = typeof v === "string" && key.match(PLURAL)
      if (m) (plurals[m[1]] ??= {})[m[2]] = convertString(v)
      else out[key] = convert(v)
    }
    for (const [key, forms] of Object.entries(plurals)) {
      if (key in out) throw new Error(`${key} is both a plural and a plain key`)
      forms.other ??= forms.many ?? forms.one
      out[key] = forms
    }
    return out
  }
  return value
}

// YAML by hand: every scalar double-quoted (JSON strings are valid YAML), so
// nothing in a translation is ever read as a number, a boolean or a comment.
function yaml(value, indent) {
  const pad = "  ".repeat(indent)
  if (Array.isArray(value)) {
    return value.map((item) => {
      if (item && typeof item === "object") {
        const body = yaml(item, indent + 1).replace(/^\s+/, "")
        return `${pad}- ${body}`
      }
      return `${pad}- ${JSON.stringify(item)}\n`
    }).join("")
  }
  return Object.entries(value).map(([key, v]) => {
    const k = /^[A-Za-z_][\w]*$/.test(key) ? key : JSON.stringify(key)
    if (v && typeof v === "object") {
      if (Array.isArray(v) && v.length === 0) return `${pad}${k}: []\n`
      return `${pad}${k}:\n${yaml(v, indent + 1)}`
    }
    return `${pad}${k}: ${JSON.stringify(v)}\n`
  }).join("")
}

const HEADER = "# Generated from mobile/lib/i18n.ts by scripts/build-i18n.mjs — do not edit.\n"
let stale = false
for (const [lang, { translation }] of Object.entries(resources)) {
  const file = path.join(outDir, `app.${lang}.yml`)
  const text = HEADER + yaml({ [lang]: { app: convert(translation) } }, 0)
  const current = fs.existsSync(file) ? fs.readFileSync(file, "utf8") : null
  if (current === text) continue
  if (check) {
    console.error(`${path.relative(root, file)} is out of date: run node scripts/build-i18n.mjs`)
    stale = true
  } else {
    fs.writeFileSync(file, text)
    console.log(`wrote ${path.relative(root, file)}`)
  }
}
if (stale) process.exit(1)
