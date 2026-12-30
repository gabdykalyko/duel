#!/usr/bin/env node
// The rules behind the app's two forms that lost what a player meant to send:
// a match result and a date (mobile/lib/matchDraft.ts, mobile/lib/when.ts).
//
//   node scripts/check-forms.mjs
import assert from "node:assert/strict"
import { matchDraft, scoreText } from "../mobile/lib/matchDraft.ts"
import { chosenWhen, defaultWhen } from "../mobile/lib/when.ts"

assert.equal(scoreText("604"), "60")
assert.equal(scoreText("6."), "6")
assert.deepEqual(matchDraft(null, [["6", "4"]]), { problem: "matches.pick_winner" })
assert.deepEqual(matchDraft(1, [["", ""]]), { problem: "matches.invalid_score" })
assert.deepEqual(matchDraft(1, [["6", ""]]), { problem: "matches.invalid_score" })
assert.deepEqual(matchDraft(1, [["6", "0"], ["", ""]]), { winner_id: 1, sets: [[6, 0]] })

const offered = defaultWhen(new Date(2026, 11, 31, 10, 30))
assert.deepEqual([offered.getFullYear(), offered.getMonth(), offered.getDate(), offered.getHours(), offered.getMinutes()], [2027, 0, 1, 19, 0])
// "Done" without touching the wheel keeps what was on screen.
assert.equal(chosenWhen(null, offered), offered)
const picked = new Date(2027, 0, 5, 8, 0)
assert.equal(chosenWhen(picked, offered), picked)
console.log("forms: the result and the date keep what is meant")
