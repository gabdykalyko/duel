#!/usr/bin/env bash
# PostToolUse hook for Edit|Write: autocorrect an edited Ruby file under api/
# and hand back whatever rubocop could not fix, so the agent sees it in the
# same turn instead of in CI. Anything that is not api/**/*.rb exits at once.
set -u

file=$(jq -r '.tool_input.file_path // empty' 2>/dev/null)
root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}"

[[ -n "$file" && -n "$root" && "$file" == "$root/api/"*.rb && -f "$file" ]] || exit 0

cd "$root/api" || exit 0
if ! output=$(bundle exec rubocop -A --force-exclusion --format simple "$file" 2>&1); then
  echo "rubocop left offenses in ${file#"$root/"}:" >&2
  echo "$output" | grep -E '^[CWEF]:|^[^ ].*:[0-9]+:[0-9]+:' >&2 || echo "$output" >&2
  exit 2
fi
exit 0
