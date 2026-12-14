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

echo "# only a review that came in is logged; other PR links keep the hint"
rm -f "$DEV_OS_STATE/learn-s1.jsonl"
for p in "please review https://github.com/acme/widgets/pull/50" "https://github.com/acme/widgets/pull/51/files" "https://github.com/acme/widgets/pull/52#issuecomment-1 fixed?"; do
  assert_contains "hint still shown: $p" "$(prompt "$p")" "PR link: validate every finding"
done
assert_contains "no row for a PR link that is not a review" "$(cat "$DEV_OS_STATE/learn-s1.jsonl" 2>/dev/null || echo none)" "none"
prompt "review is in https://github.com/acme/widgets/pull/53" >/dev/null
assert_contains "review is in without an anchor is logged" "$(cat "$DEV_OS_STATE/learn-s1.jsonl")" "acme/widgets/pull/53"
prompt "see https://github.com/acme/widgets/pull/54#pullrequestreview-7" >/dev/null
assert_contains "a review anchor is logged" "$(cat "$DEV_OS_STATE/learn-s1.jsonl")" "acme/widgets/pull/54"
for p in "reviews are in https://github.com/acme/widgets/pull/55" "https://github.com/acme/widgets/pull/56#discussion_r998 fix this" "Review's in https://github.com/acme/widgets/pull/57"; do
  prompt "$p" >/dev/null
  assert_contains "a review that came in is logged: $p" "$(cat "$DEV_OS_STATE/learn-s1.jsonl")" "$(grep -oE 'acme/widgets/pull/[0-9]+' <<<"$p")"
done

rm -f "$DEV_OS_STATE/learn-s1.jsonl"
prompt "the review is incomplete, see https://github.com/acme/widgets/pull/58" >/dev/null
assert_contains "review is incomplete is not a review that came in" "$(cat "$DEV_OS_STATE/learn-s1.jsonl" 2>/dev/null || echo none)" "none"
echo "# a background notification is never read as a correction or a PR review"
OUT=$(prompt $'no, the job failed\n<task-notification>https://github.com/acme/widgets/pull/43</task-notification>')
assert_not_contains "notification: no PR hint"   "$OUT" "PR link"
assert_not_contains "notification: no correction" "$OUT" "Correction spotted"

summary
