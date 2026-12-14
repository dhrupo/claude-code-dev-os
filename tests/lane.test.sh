#!/bin/bash
# lane: one task = one worktree with a frozen base; other lanes' claimed files are blocked.
cd "$(dirname "$0")" || exit 2
. ./lib.sh
LANE=$PWD/../bin/lane; GUARD=$PWD/../hooks/lane-guard.sh

WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
export DEV_OS_LANES="$WORK/lanes"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
SRC="$WORK/proj"; mkdir -p "$SRC/src"
git -C "$SRC" init -q; git -C "$SRC" symbolic-ref HEAD refs/heads/main
echo one > "$SRC/src/a.txt"; echo one > "$SRC/src/b.txt"; echo one > "$SRC/src/free.txt"
git -C "$SRC" add -A; git -C "$SRC" commit -qm start
START=$(git -C "$SRC" rev-parse HEAD)

echo "# new"
OUT=$("$LANE" new alpha "$SRC" 2>&1)
A="$DEV_OS_LANES/alpha/proj"; ABASE="$DEV_OS_LANES/alpha/base/proj"
assert_contains "new makes the lane worktree" "$(test -f "$A/src/a.txt" && echo yes)" "yes"
assert_contains "new puts the worktree on lane/alpha" "$(git -C "$A" branch --show-current)" "lane/alpha"
echo two >> "$SRC/src/a.txt"; git -C "$SRC" commit -qam later
assert_contains "base worktree sits at the start commit" "$(git -C "$ABASE" rev-parse HEAD)" "$START"
assert_contains "base does not follow later commits" "$(cat "$ABASE/src/a.txt")" "one"
assert_contains "new refuses a duplicate id" "$("$LANE" new alpha "$SRC" 2>&1)" "already exists"
"$LANE" new beta "$SRC" --base "$START" --branch feat/beta >/dev/null 2>&1
B="$DEV_OS_LANES/beta/proj"
assert_contains "--branch names the branch" "$(git -C "$B" branch --show-current)" "feat/beta"

git -C "$SRC" branch keep-me "$START"
"$LANE" new gamma "$SRC" --branch keep-me >/dev/null 2>&1
assert_contains "new with an existing branch keeps that branch" "$(git -C "$SRC" rev-parse -q --verify refs/heads/keep-me)" "$START"
assert_contains "new with an existing branch leaves no lane" "$(test -e "$DEV_OS_LANES/gamma" || echo none)" "none"
perl -e 'alarm 5; exec @ARGV' "$LANE" new delta "$SRC" --base >/dev/null 2>&1
assert_contains "new with --base and no value stops" "[$?]" "[2]"

echo "# list"
LIST=$("$LANE" list)
assert_contains "list shows alpha" "$LIST" "alpha"
assert_contains "list shows beta" "$LIST" "beta"
assert_contains "list shows active status" "$LIST" "active"

echo "# lane-guard"
printf 'src/a.txt\n' > "$WORK/scope-alpha.txt"
echo "$WORK/scope-alpha.txt" > "$(git -C "$A" rev-parse --absolute-git-dir)/dev-os-scope"
edit() { printf '{"tool_name":"Edit","tool_input":{"file_path":"%s"},"cwd":"%s"}' "$1" "$2" | "$GUARD" 2>&1; echo "rc=$?"; }
assert_contains "blocks a file another lane claims" "$(edit "$B/src/a.txt" "$B")" "rc=2"
assert_contains "block names the owning lane" "$(edit "$B/src/a.txt" "$B")" "alpha"
assert_contains "blocks it from the main checkout too" "$(edit "$SRC/src/a.txt" "$SRC")" "rc=2"
assert_contains "allows the owning lane's own file" "$(edit "$A/src/a.txt" "$A")" "rc=0"
assert_contains "allows an unclaimed file" "$(edit "$B/src/free.txt" "$B")" "rc=0"
assert_contains "blocks an edit in a frozen base" "$(edit "$ABASE/src/b.txt" "$ABASE")" "rc=2"
"$LANE" done alpha >/dev/null 2>&1
assert_contains "done frees the claim" "$(edit "$B/src/a.txt" "$B")" "rc=0"
assert_contains "list shows done" "$("$LANE" list)" "done"

echo "# rm"
echo dirty >> "$B/src/b.txt"
OUT=$("$LANE" rm beta --yes 2>&1); RC=$?
assert_contains "rm refuses a tracked edit" "$OUT" "uncommitted"
assert_contains "refusal exits non-zero and keeps the worktree" "[$RC $(test -d "$B" && echo kept)]" "[5 kept]"
git -C "$B" checkout -q -- src/b.txt
echo work > "$B/src/new.txt"; git -C "$B" add -A; git -C "$B" commit -qm work
OUT=$("$LANE" rm beta --yes 2>&1)
assert_contains "rm refuses an unmerged, unpushed branch" "$OUT" "not merged"
echo dirty >> "$B/src/b.txt"
assert_contains "rm --force still refuses a dirty worktree" "$("$LANE" rm beta --yes --force 2>&1)" "uncommitted"
git -C "$B" checkout -q -- src/b.txt
git -C "$SRC" merge -q --no-edit feat/beta
OUT=$("$LANE" rm beta --yes 2>&1)
assert_contains "rm works once merged" "$OUT" "removed"
assert_contains "rm deletes the lane folder" "$(test -d "$DEV_OS_LANES/beta" || echo gone)" "gone"
assert_contains "rm deletes the merged branch" "[$(git -C "$SRC" branch --list feat/beta)]" "[]"
"$LANE" new zeta "$SRC" >/dev/null 2>&1; Z="$DEV_OS_LANES/zeta/proj"
echo z > "$Z/src/z.txt"; git -C "$Z" add -A; git -C "$Z" commit -qm unpushed; git -C "$Z" checkout -q --detach "$START"
OUT=$("$LANE" rm zeta --yes 2>&1)
assert_contains "rm refuses when the worktree left its branch" "$OUT" "refusing"
assert_contains "a detached worktree is told to check out its branch" "$OUT" "check out lane/zeta"
assert_not_contains "a detached worktree is not told to use --force" "$OUT" "--force"
assert_contains "the unpushed lane commit survives" "$(git -C "$SRC" log -1 --format=%s lane/zeta 2>&1)" "unpushed"
git -C "$Z" checkout -q lane/zeta; "$LANE" rm zeta --force --yes >/dev/null 2>&1
"$LANE" new eps "$SRC" >/dev/null 2>&1; E="$DEV_OS_LANES/eps/proj"
echo sq > "$E/src/sq.txt"; git -C "$E" add -A; git -C "$E" commit -qm squashed
assert_contains "rm --force removes a squash-merged lane" "$("$LANE" rm eps --force --yes 2>&1)" "removed"
"$LANE" new gone "$SRC" >/dev/null 2>&1; rm -rf "$DEV_OS_LANES/gone/proj"
assert_contains "a lane whose folder is gone is pointed at --force" "$("$LANE" rm gone --yes 2>&1)" "use --force"
"$LANE" rm gone --force --yes >/dev/null 2>&1; git -C "$SRC" worktree prune
assert_contains "rm works on a clean lane with no commits" "$("$LANE" rm alpha --yes 2>&1)" "removed"

echo "# kit rules"
assert_contains "bin/lane has no Docker, WordPress or WP" "[$(grep -niE 'docker|wordpress|\bwp\b' ../bin/lane)]" "[]"
assert_contains "guard registered in the example settings" "$(jq -r '.hooks.PreToolUse[]?.hooks[]?.command' ../settings.example.json)" "lane-guard.sh"
assert_contains "guard registered in the plugin hooks" "$(jq -r '.hooks.PreToolUse[]?.hooks[]?.command' ../hooks/hooks.json)" "lane-guard.sh"
assert_contains "builder agent ships" "$(head -3 ../agents/builder.md)" "name: builder"
assert_contains "lane skill ships" "$(head -3 ../skills/lane/SKILL.md)" "name: lane"

summary
