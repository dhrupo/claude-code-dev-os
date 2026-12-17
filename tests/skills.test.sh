#!/bin/bash
# Twin skills: the generic Dev OS changes since 2.3.0, one assert per ported behaviour.
cd "$(dirname "$0")/.." || exit 2
. tests/lib.sh
BC=$(cat skills/build-check/SKILL.md)
PL=$(cat skills/plan/SKILL.md)
PT=$(cat skills/plan/template/proposal.md skills/plan/template/tasks.md)
PC=$(cat skills/plan-check/SKILL.md)
PMR=$(cat skills/pre-merge-review/SKILL.md)
PPR=$(cat skills/post-pr-review/SKILL.md)
RF=$(cat skills/reflect/SKILL.md)
MD=$(cat skills/meditate/SKILL.md)
RL=$(cat agents/review-lens.md)

# build-check
assert_contains "build-check owns the one covering run" "$BC" "the one covering run"
assert_contains "build-check runs changed tests twice" "$BC" "changed tests run twice"
assert_contains "build-check never runs the whole suite" "$BC" "never the whole suite"
assert_contains "build-check reads each check as PASS/FAIL/NOT_RUN/BLOCKED/N/A" "$BC" "PASS / FAIL / NOT_RUN / BLOCKED / N/A"
assert_contains "build-check ends with one Status line" "$BC" "Status: COMPLETE / BLOCKED / FAILED / NEEDS_HUMAN_REVIEW"
assert_contains "build-check says the hand test runs after step 9" "$BC" "the hand test (5b) runs after step 9"
assert_contains "build-check greps the tests for a changed literal's old value" "$BC" "grep the repo's tests for the OLD literal"
assert_contains "build-check proves a must-not-contain check with a mutant" "$BC" "A \"must not contain\" check is never red on its own"
assert_contains "build-check compares counts exactly" "$BC" "Counts and empty values compare exactly"
assert_contains "build-check makes fakes answer by their inputs" "$BC" "Fakes must answer by their inputs"
assert_contains "build-check walks the missing cases" "$BC" "Missing-case walk"
assert_contains "build-check greps for removed symbols" "$BC" "Removed symbol"
assert_contains "build-check names the plan promises kept" "$BC" "Plan promises kept"
assert_contains "build-check scans for debug leftovers" "$BC" "Debug leftovers"
assert_contains "build-check limits function size" "$BC" "over 40 lines"
assert_contains "build-check rebases onto a moved base before saving evidence" "$BC" "rebase onto it first"
assert_contains "build-check calls proof stale after a later edit" "$BC" "makes that proof stale"
assert_contains "build-check saves runs with their exit code, no pipe" "$BC" "echo \"exit=\$?\""
assert_contains "build-check needs the tool's own result line" "$BC" "tool's own result line"
assert_contains "build-check checks every named spec ran" "$BC" "every named file shows up in the result"
assert_contains "build-check walks lessons.md" "$BC" "Lessons walked"
assert_contains "build-check keeps mechanical greps for demoted lessons" "$BC" "Mechanical greps"
assert_contains "build-check seeds a non-default value before a kept-unchanged assert" "$BC" "seed a non-default value first"
assert_contains "build-check widens the run to keyboard Tab walks" "$BC" "A new focusable control on a shared screen"
TAB_RE=$(printf '%s\n' "$BC" | sed -n 's/.*grep -rlE "\([^"]*\)" "<e2e dir>".*/\1/p')
E2E=$(mktemp -d); trap 'rm -rf "$E2E"' EXIT; mkdir -p "$E2E/sub"
printf "await page.keyboard.press('Tab');\n" > "$E2E/keyboard.spec.ts"
printf 'await page.keyboard.press("Shift+Tab");\n' > "$E2E/sub/shift.spec.ts"
printf "await field.press('Tab');\n" > "$E2E/locator.spec.ts"
printf "await page.keyboard.press('Tab', { delay: 50 });\n" > "$E2E/delay.spec.ts"
printf "await page.press('#email', 'Tab');\n" > "$E2E/selector.spec.ts"
printf "await page.keyboard.press('Control+Shift+Tab');\n" > "$E2E/chord.spec.ts"
printf "await page.keyboard.press('Enter'); // open the Tabs panel\n" > "$E2E/enter.spec.ts"
printf "await page.press('#tabs', 'Tabulate');\n" > "$E2E/word.spec.ts"
printf "await page.press('li:nth-child(2) input', 'Tab');\n" > "$E2E/paren.spec.ts"
TAB_HITS=$(cd "$E2E" && grep -rlE "${TAB_RE:-no grep found}" . | sort | tr '\n' ' ')
assert_contains "build-check Tab-walk grep finds every press form, quoted dir, recursive" "$TAB_HITS" \
  "./chord.spec.ts ./delay.spec.ts ./keyboard.spec.ts ./locator.spec.ts ./paren.spec.ts ./selector.spec.ts ./sub/shift.spec.ts "
assert_not_contains "build-check Tab-walk grep skips Enter with Tabs in a comment" "$TAB_HITS" "enter.spec.ts"
assert_not_contains "build-check Tab-walk grep skips Tab-prefixed words" "$TAB_HITS" "word.spec.ts"
assert_contains "build-check walks mid-workflow items at keep rules" "$BC" "an item mid-workflow with no value yet"
assert_contains "build-check: a background run is not a stop" "$BC" "a long background run is not a stop"
assert_contains "build-check: a widened LIMITed query before a per-row filter" "$BC" "widens which rows a LIMITed query returns"

# plan
assert_contains "plan copies Claude decides lines into tasks.md" "$PL" "Claude decides: <point>"
assert_contains "plan greps for the old claim when a stated behaviour changes" "$PL" "greps the docs and rules for the old claim"
assert_contains "plan never overwrites another session's scope pointer" "$PL" "another session works there"
assert_contains "plan keeps the mermaid diagram small" "$PL" "at most 8 boxes"
assert_contains "plan numbers acceptance criteria" "$PL" "AC1, AC2"
assert_contains "plan's removal AC greps untracked files too" "$PL" "git grep --untracked"
assert_contains "plan profiles a speed fix first" "$PL" "profile of the slow path"
assert_contains "plan leaves the changelog line to release time" "$PL" "release notes are written at release time"
assert_contains "plan runs plan-check at once and asks Build it?" "$PL" "Build it?"
assert_not_contains "plan no longer stops for approval on its own" "$PL" "Do not write code until the user approves"
assert_contains "plan template tasks hold the Claude decides lines" "$PT" "Claude decides"
assert_contains "plan template proposal numbers acceptance criteria" "$PT" "AC1"

# plan-check
assert_contains "plan-check asks Build it? at one stop" "$PC" "Build it?"
assert_contains "plan-check sends the repro link with the plan" "$PC" "repro link"
assert_contains "plan-check wants each browser slice's own E2E red first" "$PC" "its own E2E test red first"
assert_contains "plan-check wants a test per operand of a changed condition" "$PC" "per operand"
assert_contains "plan-check requires a reachable starting state" "$PC" "starting state must be reachable"
assert_contains "plan-check greps tests for a reversed decision" "$PC" "reverses an earlier decision"
assert_contains "plan-check names the bad state a narrowed guard stopped" "$PC" "narrows or removes a guard"
assert_contains "plan-check bans granting by parsing free-form output" "$PC" "free-form output"
assert_contains "plan-check counts Claude decides as an answer" "$PC" "Claude decides"
assert_contains "plan-check checks a dependency's released code" "$PC" "released code"
assert_contains "plan-check wants a state table for re-run rules" "$PC" "state table"
assert_contains "plan-check splits a big plan into PRs now" "$PC" "PR n: <topic>"

# pre-merge-review
assert_contains "pre-merge-review runs light at 300 non-test lines or fewer" "$PMR" "300 or fewer non-test lines"
assert_contains "pre-merge-review forces full on auth, payment or validation" "$PMR" "always runs full"
assert_contains "pre-merge-review keeps the security line in light mode" "$PMR" "Security (both modes)"
assert_contains "pre-merge-review proves a security finding before it blocks" "$PMR" "provisional until proven"
assert_contains "pre-merge-review matches priors on file and headline" "$PMR" "(file, line, headline)"
assert_contains "pre-merge-review marks a cleared prior" "$PMR" "[cleared]"
assert_contains "pre-merge-review archives the old report" "$PMR" "<short-sha>"
assert_contains "pre-merge-review writes re-run history" "$PMR" "Re-run history"
assert_contains "pre-merge-review slugs the branch name" "$PMR" "<branch-slug>"
assert_contains "pre-merge-review warns the live lines need a git cwd" "$PMR" "git -C <repo>"
assert_contains "pre-merge-review fix loop has the same 2-round cap" "$PMR" "the same 2-round cap"
assert_contains "pre-merge-review fix loop numbers on" "$PMR" "numbered on from the last round"

# post-pr-review
assert_contains "post-pr-review reads the floor from the project's own files" "$PPR" "a mismatch between them is a finding"
assert_contains "post-pr-review checks version skew both ways" "$PPR" "version skew"

# reflect
assert_contains "reflect checks a tool fact by running it" "$RF" "checked in this repo first"
assert_contains "reflect asks first if a grep or hook can catch it" "$RF" "can a grep or hook catch this"
assert_contains "reflect tags each lesson with its check" "$RF" "check lives in:"
assert_contains "reflect tags a judgement lesson" "$RF" "judgement:"
assert_contains "reflect replays the check on the reviewed code" "$RF" "Replay proof"
assert_contains "reflect keeps the lessons.md 60-line budget" "$RF" "over its 60-line budget"
assert_contains "reflect warns before lessons.md hits its budget" "$RF" "over 50 lines (\`wc -l\`)"
assert_contains "reflect adds its files to an active scope first" "$RF" "append each file you will change"
assert_contains "reflect commits by path and never amends" "$RF" "Never \`--amend\`"

# meditate
assert_contains "meditate keeps a demoted lesson" "$MD" "Never delete it for being demoted"
assert_contains "meditate asks before any edit" "$MD" "ASK before applying any deletion, merge or edit"
assert_contains "meditate checks tool release notes when files disagree" "$MD" "release notes"
assert_contains "meditate keeps contrast words on a trim" "$MD" "limiting word"
assert_contains "meditate greps the owning skill before a rename" "$MD" "grep the owning skill"

# review-lens
assert_contains "review-lens never changes a checkout" "$RL" "Never change a worktree's checkout"
assert_contains "review-lens reads other commits with git show" "$RL" "git show <sha>:<path>"

summary
