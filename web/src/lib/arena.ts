import type { Arena } from "../api"

// "сб, 18 октября, 10:00–14:00" in the current language.
export function arenaWhen(a: Pick<Arena, "starts_at" | "ends_at">, lang: string | undefined) {
  const from = new Date(a.starts_at)
  const day = from.toLocaleDateString(lang, { weekday: "short", day: "numeric", month: "long" })
  const time = (d: Date) => d.toLocaleTimeString(lang, { hour: "2-digit", minute: "2-digit" })
  return `${day}, ${time(from)}–${time(new Date(a.ends_at))}`
}
