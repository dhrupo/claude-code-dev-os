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
for s in "## Why" "## What changed" "## Before / After" "## Hand test" "## Decisions, left out, not proven"; do
  assert_contains "wrapup page has section $s" "$W" "$s"
done
assert_contains "wrapup hand test comes before the decisions" "$(printf '%s\n' "$W" | sed -n '/^4\. `## Hand test`/,$p')" "5. \`## Decisions, left out, not proven\`"
assert_contains "wrapup hand test names where the code is" "$W" "git rev-parse --show-toplevel"
assert_contains "wrapup hand test copies the runbook steps" "$W" "copy them from the runbook in \`evidence/\`"
assert_contains "wrapup steps fall back to the 1b message and are never invented" "$W" "with no runbook, from the 1b message; never invent them"
assert_contains "wrapup app link falls back to the 1b message and is never invented" "$W" "else from the 1b message; never invent them"
assert_contains "wrapup-pr<n> uses the plan's PR number, not GitHub's" "$W" "\`<n>\` is the number in \`tasks.md\`'s \`## PR n:\` heading, not the GitHub PR number"
assert_contains "wrapup writes one page per PR on a multi-PR plan" "$W" "<plan folder>/wrapup-pr<n>.md"
assert_contains "wrapup page opens by itself on macOS" "$W" "open \"<plan folder>/wrapup.md\""
assert_contains "wrapup page opens by itself on Linux" "$W" "xdg-open"
assert_contains "wrapup shows only saved evidence" "$W" "Show only what \`evidence/\` already holds"
assert_contains "wrapup chat keeps Status then Not proven" "$W" "\`Status:\`, then \`Not proven:\`"
assert_contains "step-back calls wrapup on 🔴 only" "$SB" "Then run \`wrapup\` (🔴 only)"
assert_contains "step-back runs reflect after wrapup" "$(printf '%s\n' "$SB" | sed -n '/Then run `wrapup`/,$p')" "Then run \`reflect\`"
assert_contains "step-back hands off to one 5b + step 10 stop" "$SB" "the 5b hand test and the step 10 preview go out as one STOP"
assert_contains "step-back checks the kept-safe tests ran" "$SB" "must be in the build-check covering run or the step 9 rerun"
assert_contains "step-back summary lists Not proven" "$SB" "**Not proven:**"
assert_contains "step-back diffs against origin base after fetch" "$SB" "\`<base>\` is \`origin/<base>\` after \`git fetch\`"
assert_contains "wrapup lists files against origin base after fetch" "$W" "git diff origin/<base>...HEAD --stat"
assert_contains "step-back uses the local base in a repo with no remote" "$SB" "No remote: the local \`<base>\`."
assert_contains "wrapup uses the local base in a repo with no remote" "$W" "(no remote: the local \`<base>\`)"
assert_contains "wrapup chat report links the page just written" "$W" "the path to the page just written"
assert_contains "step-back reruns a guard older than the last edit" "$SB" "is stale: rerun it"
assert_contains "step-back checks a moved check's inputs" "$SB" "A check moved to another step: list each input it reads"
summary
