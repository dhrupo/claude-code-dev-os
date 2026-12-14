#!/bin/bash
# wrapup: one page per 🔴 task, called by step-back before reflect.
cd "$(dirname "$0")/.." || exit 2
. tests/lib.sh
W=$(cat skills/wrapup/SKILL.md 2>/dev/null)
SB=$(cat skills/step-back/SKILL.md 2>/dev/null)
assert_contains "wrapup skill ships" "$(test -s skills/wrapup/SKILL.md && echo yes)" "yes"
assert_contains "wrapup is named wrapup" "$(sed -n 's/^name: //p' skills/wrapup/SKILL.md 2>/dev/null)" "wrapup"
assert_contains "wrapup writes the page in the plan folder (🔴)" "$W" "<plan folder>/wrapup.md"
assert_contains "🟡 gets no page" "$W" "🟡: no page"
assert_contains "wrapup blocks nothing" "$W" "It blocks nothing"
for s in "## Why" "## What changed" "## Before / After" "## Decisions, left out, not proven"; do
  assert_contains "wrapup page has section $s" "$W" "$s"
done
assert_contains "wrapup shows only saved evidence" "$W" "Show only what \`evidence/\` already holds"
assert_contains "wrapup chat keeps Status then Not proven" "$W" "\`Status:\`, then \`Not proven:\`"
assert_contains "step-back calls wrapup on 🔴 only" "$SB" "Then run \`wrapup\` (🔴 only)"
assert_contains "step-back runs reflect after wrapup" "$(printf '%s\n' "$SB" | sed -n '/Then run `wrapup`/,$p')" "Then run \`reflect\`"
assert_contains "step-back hands off to one 5b + step 10 stop" "$SB" "the 5b hand test and the step 10 preview go out as one STOP"
assert_contains "step-back checks the kept-safe tests ran" "$SB" "must be in the build-check covering run or the step 9 rerun"
assert_contains "step-back summary lists Not proven" "$SB" "**Not proven:**"
summary
