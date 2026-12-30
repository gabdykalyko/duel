// What the result form holds, and whether it can be sent. Nothing is filled in
// for the player: neither who won nor the score.

/** A score field takes up to two digits. */
export function scoreText(typed: string): string {
  return typed.replace(/\D/g, "").slice(0, 2)
}

export type MatchDraft =
  | { problem: "matches.pick_winner" | "matches.invalid_score" }
  | { winner_id: number; sets: [number, number][] }

export function matchDraft(winnerId: number | null, rows: [string, string][]): MatchDraft {
  if (winnerId == null) return { problem: "matches.pick_winner" }
  // Rows left blank are not sets; a row filled on one side only is a mistake.
  const filled = rows.filter(([a, b]) => a !== "" || b !== "")
  if (filled.length === 0 || filled.some(([a, b]) => a === "" || b === "")) return { problem: "matches.invalid_score" }
  return { winner_id: winnerId, sets: filled.map(([a, b]) => [Number(a), Number(b)]) }
}
