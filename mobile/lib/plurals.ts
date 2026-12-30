// Which plural form a count takes, for i18next on a phone.
//
// Hermes has no Intl.PluralRules, and without it i18next asks every language
// for "_other": Russian has one / few / many, so an iPhone showed the raw key
// and then the English text (scripts/check-plurals.mjs holds the forms). Three
// languages are small enough to write out, the rules being CLDR's for whole
// numbers (api/config/initializers/i18n_plurals.rb has the site's).

export type PluralCategory = "one" | "few" | "many" | "other"

export function pluralCategory(lng: string, count: number): PluralCategory {
  const n = Math.abs(count)
  if (lng.startsWith("ru")) {
    if (!Number.isInteger(n)) return "other"
    const tens = n % 100
    const unit = n % 10
    if (unit === 1 && tens !== 11) return "one"
    if (unit >= 2 && unit <= 4 && (tens < 12 || tens > 14)) return "few"
    return "many"
  }
  return n === 1 ? "one" : "other"
}

const categories = (lng: string): PluralCategory[] => (lng.startsWith("ru") ? ["one", "few", "many", "other"] : ["one", "other"])

// The part of Intl.PluralRules that i18next uses. Put in place of the real one
// wherever there is one too, so a phone and a simulator count the same way.
class PluralRules {
  private lng: string

  constructor(lng: string) {
    this.lng = lng
  }

  select(count: number) {
    return pluralCategory(this.lng, count)
  }

  resolvedOptions() {
    return { pluralCategories: categories(this.lng) }
  }
}

export function installPluralRules() {
  const scope = globalThis as unknown as { Intl?: Record<string, unknown> }
  scope.Intl = scope.Intl ?? {}
  scope.Intl.PluralRules = PluralRules
}
