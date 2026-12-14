#!/bin/bash
# Stop check: with an active plan, send Claude back once for unplanned or untested changes.
cd "$(dirname "$0")" || exit 2
. ./lib.sh
HOOK=../hooks/stop-check.sh

WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
export DEV_OS_STATE="$WORK/state"
REPO="$WORK/repo"; PLAN="$WORK/plans/fix-export"
mkdir -p "$REPO/src" "$REPO/tests" "$PLAN"
git -C "$REPO" init -q
echo a > "$REPO/src/Export.php"; echo a > "$REPO/README.md"
git -C "$REPO" add -A; git -C "$REPO" -c user.email=t@t -c user.name=t commit -qm init
printf 'src/*.php\ntests/*\n' > "$PLAN/scope.txt"
GITDIR=$(git -C "$REPO" rev-parse --absolute-git-dir)
echo "$PLAN/scope.txt" > "$GITDIR/dev-os-scope"

stop() { printf '{"session_id":"s1","cwd":"%s","stop_hook_active":%s}' "${2:-$REPO}" "${1:-false}" | "$HOOK" 2>&1; }

echo "# clean tree is silent"
assert_contains "no changes silent" "[$(stop)]" "[]"

echo "# source changed without a test"
echo b > "$REPO/src/Export.php"
OUT=$(stop)
assert_contains "blocks once"           "$OUT" '"decision": "block"'
assert_contains "names missing test"    "$OUT" "NO TEST CHANGED"
assert_contains "names the plan"        "$OUT" "fix-export"
assert_contains "same set not repeated" "[$(stop)]" "[]"

echo "# unplanned file (e.g. a Bash edit) is a new problem -> fires again"
echo b > "$REPO/README.md"
OUT=$(stop)
assert_contains "flags unplanned file" "$OUT" "README.md"
assert_contains "labels it unplanned"  "$OUT" "UNPLANNED"

echo "# planned source + test -> silent"
git -C "$REPO" checkout -q README.md
echo t > "$REPO/tests/ExportTest.php"
assert_contains "source+test in scope silent" "[$(stop)]" "[]"

echo "# a weakened test fires (removed assert, new skip)"
printf 'assert(1);\nassert(2);\n' > "$REPO/tests/ExportTest.php"; git -C "$REPO" add -A; git -C "$REPO" -c user.email=t@t -c user.name=t commit -qm t
printf 'assert(1);\n' > "$REPO/tests/ExportTest.php"; echo d > "$REPO/src/Export.php"
OUT=$(stop); assert_contains "removed assert flagged" "$OUT" "TEST WEAKENED"
rm -f "$GITDIR/dev-os-scope.warned"
printf 'assert(1);\nassert(2);\ntest.skip("x");\n' > "$REPO/tests/ExportTest.php"
OUT=$(stop); assert_contains "new skip flagged" "$OUT" "TEST WEAKENED"
assert_contains "guard catch logged for reflect" "$(cat "$DEV_OS_STATE"/learn-*.jsonl 2>/dev/null)" '"guard"'
assert_contains "guard ledger is private (600)" "$(ls -l "$DEV_OS_STATE"/learn-s1.jsonl | cut -c1-10)" "-rw-------"
rm -f "$GITDIR/dev-os-scope.warned"
printf 'assert(1);\nassert(2);\nassert result == 3\n' > "$REPO/tests/ExportTest.php"; git -C "$REPO" add -A; git -C "$REPO" -c user.email=t@t -c user.name=t commit -qm t2
printf 'assert(1);\nassert(2);\n' > "$REPO/tests/ExportTest.php"
OUT=$(stop); assert_contains "removed bare assert flagged" "$OUT" "TEST WEAKENED"
git -C "$REPO" checkout -q tests/ExportTest.php src/Export.php
rm -f "$GITDIR/dev-os-scope.warned"; echo e > "$REPO/src/Export.php"; mkdir -p "$REPO/tests/unit"
mv "$REPO/tests/ExportTest.php" "$REPO/tests/unit/ExportTest.php"
assert_not_contains "a moved test is not a deleted test" "$(stop)" "TEST WEAKENED"
mv "$REPO/tests/unit/ExportTest.php" "$REPO/tests/ExportTest.php"; rmdir "$REPO/tests/unit"
git -C "$REPO" checkout -q tests/ExportTest.php src/Export.php

echo "# a skip behind a condition is a gate, a bare skip is named"
echo e > "$REPO/src/Export.php"; printf 'assert(1);\nassert(2);\nassert result == 3\ntest.skip(!hasPro, "needs pro");\n' > "$REPO/tests/ExportTest.php"
assert_not_contains "conditional skip is not weakened" "$(stop)" "TEST WEAKENED"
rm -f "$GITDIR/dev-os-scope.warned"
printf 'assert(1);\nassert(2);\nassert result == 3\ntest.skip("flaky");\n' > "$REPO/tests/ExportTest.php"
assert_contains "bare skip names its line" "$(stop)" 'new skip: test.skip('
for line in 'it.skip(name, () => {});' 'describe.skip(suiteName, fn);' 'test.skip(title, fn);'; do
  rm -f "$GITDIR/dev-os-scope.warned"
  printf 'assert(1);\nassert(2);\nassert result == 3\n%s\n' "$line" > "$REPO/tests/ExportTest.php"
  assert_contains "a skip with a variable title is named: $line" "$(stop)" "new skip: $line"
done
rm -f "$GITDIR/dev-os-scope.warned"
printf 'assert(1);\nassert(2);\nassert result == 3\ntest.skip(browserName === '"'webkit'"', '"'not supported'"');\n' > "$REPO/tests/ExportTest.php"
assert_not_contains "a comparison with a reason string is a gate" "$(stop)" "TEST WEAKENED"
rm -f "$GITDIR/dev-os-scope.warned"
printf 'assert(1);\nassert(2);\nassert result == 3\ntest.skip(({ browserName, isMobile }) => isMobile, '"'no touch'"');\n' > "$REPO/tests/ExportTest.php"
assert_not_contains "a condition with a comma and a reason string is a gate" "$(stop)" "TEST WEAKENED"
rm -f "$GITDIR/dev-os-scope.warned"
printf 'assert(1);\nassert(2);\nassert result == 3\ntest.skip(title, async () => { expect(a, '"'msg'"') });\n' > "$REPO/tests/ExportTest.php"
assert_contains "a skipped one-line test with a quoted string inside is weakened" "$(stop)" "TEST WEAKENED"
git -C "$REPO" checkout -q tests/ExportTest.php src/Export.php
rm -f "$GITDIR/dev-os-scope.warned"

echo "# loop + context guards"
echo c > "$REPO/notes.txt"
assert_contains "stop_hook_active silent" "[$(stop true)]" "[]"
rm "$GITDIR/dev-os-scope"
assert_contains "no active plan silent" "[$(stop)]" "[]"
assert_contains "outside a repo silent" "[$(stop false "$WORK")]" "[]"

echo "# final report: Status line and NOT_RUN checks (plan or not)"
reply() {
  jq -nc --arg t "$1" '{message:{role:"assistant",content:[{type:"text",text:$t}]}}' > "$WORK/transcript.jsonl"
  printf '{"session_id":"s1","cwd":"%s","stop_hook_active":%s,"transcript_path":"%s"}' "$REPO" "${2:-false}" "$WORK/transcript.jsonl" | "$HOOK" 2>&1
}
assert_contains "COMPLETE beside NOT_RUN is sent back" "$(reply $'Unit: PASS\nE2E: NOT_RUN\nStatus: COMPLETE\nNot proven: E2E')" "Status: COMPLETE while a check is NOT_RUN"
assert_contains "it names the NOT_RUN line" "$(reply $'E2E: NOT_RUN\nStatus: COMPLETE')" "E2E: NOT_RUN"
assert_contains "markdown bold does not hide it" "$(reply $'**E2E:** NOT_RUN\n**Status:** COMPLETE')" '"decision": "block"'
assert_not_contains "a tally of 0 NOT_RUN is fine" "$(reply $'Checks: 4 PASS, 0 NOT_RUN\nStatus: COMPLETE\nNot proven: load')" "NOT_RUN"
assert_not_contains "the check-word legend is fine" "$(reply $'Each check reads PASS / FAIL / NOT_RUN / BLOCKED.\nStatus: COMPLETE\nNot proven: load')" "NOT_RUN"
assert_not_contains "BLOCKED beside NOT_RUN is honest" "$(reply $'E2E: NOT_RUN\nStatus: BLOCKED\nNot proven: E2E')" "NOT_RUN"
assert_contains "a report without a Status line is sent back" "$(reply $'Done.\nNot proven: load test')" "Status:"
assert_not_contains "a report with a Status line passes" "$(reply $'Done.\nStatus: COMPLETE\nNot proven: load test')" "Status:"
assert_contains "a numbered or quoted Status line counts" "$(reply $'> 3. Status: COMPLETE\nE2E: NOT_RUN')" "Status: COMPLETE while a check is NOT_RUN"
LONG=$(printf -- '-%.0s' $(seq 60))x
SECONDS=0; OUT=$(reply "$LONG"$'\nE2E: NOT_RUN\nStatus: COMPLETE')
assert_contains "a long dash line parses fast and still blocks (took ${SECONDS}s)" "$([ "$SECONDS" -lt 3 ] && echo fast) $OUT" "fast"
assert_contains "a long dash line still blocks" "$OUT" '"decision": "block"'
assert_contains "a plain answer is silent" "[$(reply 'The bug is in Export.php line 4.')]" "[]"
assert_contains "stop_hook_active stays silent" "[$(reply $'E2E: NOT_RUN\nStatus: COMPLETE' true)]" "[]"
echo b > "$REPO/README.md"
echo "$PLAN/scope.txt" > "$GITDIR/dev-os-scope"
OUT=$(reply $'E2E: NOT_RUN\nStatus: COMPLETE')
assert_contains "the reply reason joins the plan reasons" "$OUT" "UNPLANNED"
assert_contains "and the NOT_RUN reason" "$OUT" "NOT_RUN"
git -C "$REPO" checkout -q README.md
rm -f "$GITDIR/dev-os-scope" "$GITDIR/dev-os-scope.warned"

echo "# registered in the example settings"
assert_contains "settings registers it" "$(jq -r '.hooks.Stop[]?.hooks[]?.command' ../settings.example.json 2>/dev/null)" "stop-check.sh"

summary
