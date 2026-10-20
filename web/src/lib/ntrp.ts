import type { TFunction } from "i18next"
import type { Level } from "../api"

// "NTRP 3.0" while the player is calibrating and the level is what they named.
// A calibrated rating is itself on the NTRP scale ("3.62"), so it needs no
// label beside it: null.
export function ntrpText(t: TFunction, level: Level, provisional: boolean) {
  return provisional ? t("levels.ntrp", { level }) : null
}

// The rating as players see it: on the NTRP scale with two decimals ("3.60").
export function fmtRating(score: number | null | undefined) {
  return score == null ? "—" : score.toFixed(2)
}

// A change on that scale: "+0.04", "−0.08" (a real minus), "±0.00".
export function fmtDelta(delta: number) {
  const abs = Math.abs(delta).toFixed(2)
  return delta > 0 ? `+${abs}` : delta < 0 ? `−${abs}` : `±${abs}`
}
