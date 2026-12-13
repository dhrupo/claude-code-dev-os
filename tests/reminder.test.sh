#!/bin/bash
# Reminder: one short paragraph injected on every prompt.
cd "$(dirname "$0")" || exit 2
. ./lib.sh
HOOK=../hooks/reminder.sh

OUT=$(printf '{"prompt":"fix the export","cwd":"/tmp"}' | "$HOOK" 2>&1)
assert_contains "points at the rulebook" "$OUT" "CLAUDE.md"
assert_contains "asks for the lane"      "$OUT" "lane"
assert_contains "asks before push"       "$OUT" "Ask before push"
assert_contains "stays one paragraph"    "$(printf '%s' "$OUT" | wc -l | tr -d ' ')" "0"
assert_contains "under 400 bytes"        "$([ "$(printf '%s' "$OUT" | wc -c)" -lt 400 ] && echo yes)" "yes"
assert_contains "settings registers it"  "$(jq -r '.hooks.UserPromptSubmit[]?.hooks[]?.command' ../settings.example.json 2>/dev/null)" "reminder.sh"

export DEV_OS_STATE=$(mktemp -d); trap 'rm -rf "$DEV_OS_STATE"' EXIT
prompt() { jq -nc --arg p "$1" '{prompt:$p,cwd:"/tmp",session_id:"s1"}' | "$HOOK" 2>&1; }

echo "# a PR link asks for validation and a reflect, and is logged for learn.sh"
OUT=$(prompt "review is in https://github.com/acme/widgets/pull/42#pullrequestreview-9")
assert_contains "PR link hint"           "$OUT" "PR link: validate every finding"
assert_contains "PR link logged"         "$(cat "$DEV_OS_STATE/learn-s1.jsonl")" '"pr-review"'
assert_contains "log names the PR"       "$(cat "$DEV_OS_STATE/learn-s1.jsonl")" "acme/widgets/pull/42"
assert_not_contains "no link, no hint"   "$(prompt "fix the export")" "PR link"

echo "# a background notification is never read as a correction or a PR review"
OUT=$(prompt $'no, the job failed\n<task-notification>https://github.com/acme/widgets/pull/43</task-notification>')
assert_not_contains "notification: no PR hint"   "$OUT" "PR link"
assert_not_contains "notification: no correction" "$OUT" "Correction spotted"

summary
