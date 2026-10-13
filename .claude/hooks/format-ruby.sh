#!/usr/bin/env bash
# PostToolUse hook for Edit|Write: autocorrect an edited Ruby file under api/
# and hand back whatever rubocop could not fix, so the agent sees it in the
# same turn instead of in CI. Anything that is not api/**/*.rb exits at once.
#
# Safe corrections only (-a, not -A): an unsafe cop may change what the code
# does, and an edit nobody asked for is easy to miss inside an agent's turn.
set -u

file=$(jq -r '.tool_input.file_path // empty' 2>/dev/null)
root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}"

[[ -n "$file" && -n "$root" && "$file" == "$root/api/"*.rb && -f "$file" ]] || exit 0

cd "$root/api" || exit 0
output=$(bundle exec rubocop -a --force-exclusion --format simple "$file" 2>&1)
status=$?

# rubocop exits 1 for offenses it left behind, but so does Bundler when the
# bundle is broken. Only a run that got as far as its "N file inspected"
# summary is the agent's edit to fix; anything else is the environment — say
# so once and let the turn go on.
if [[ $status -eq 0 ]]; then
  exit 0
elif [[ $status -eq 1 ]] && grep -q 'files\? inspected' <<<"$output"; then
  echo "rubocop left offenses in ${file#"$root/"}:" >&2
  echo "$output" | grep -E '^[CWEF]:|^[^ ].*:[0-9]+:[0-9]+:' >&2 || echo "$output" >&2
  exit 2
else
  echo "format-ruby hook: rubocop did not run (exit $status), skipping: $(head -n 1 <<<"$output")" >&2
  exit 0
fi
