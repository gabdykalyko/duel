// Where the Rails API lives (STANDARDS §8: EXPO_PUBLIC_API_URL in every
// project). The phone builds set it in eas.json. Without it, localhost:3030 —
// the API in development, for a simulator on the same machine.
export const API_BASE = process.env.EXPO_PUBLIC_API_URL || "http://localhost:3030"

/** The site the API belongs to — where the public pages live (a player's card
 *  at /i/<token>): the API's address without its "/api". */
export function siteUrl(): string {
  return API_BASE.replace(/\/api\/?$/, "")
}
