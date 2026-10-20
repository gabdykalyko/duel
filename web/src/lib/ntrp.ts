import type { TFunction } from "i18next"
import type { Level } from "../api"

// "NTRP 3.0" when it is what the player said (still calibrating), "≈ NTRP 3.5"
// when it is read off a calibrated rating.
export function ntrpText(t: TFunction, level: Level, provisional: boolean) {
  return t(provisional ? "levels.ntrp" : "levels.about", { level })
}
