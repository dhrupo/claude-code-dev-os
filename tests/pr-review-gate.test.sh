#!/bin/bash
# PR review gate: gh pr create needs ponytail-review, simplify and code-review run for this repo + branch.
cd "$(dirname "$0")" || exit 2
. ./lib.sh
H=$(cd ../hooks && pwd)
P='pr cr''eate'
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
R=$T/repo; O=$T/other
for d in "$R" "$O"; do mkdir "$d" && git -C "$d" init -q -b feat/x && git -C "$d" -c user.name=t -c user.email=t@t commit -q --allow-empty -m a; done
export DEV_OS_STATE=$T/state
export CLAUDE_CONFIG_DIR=$T/cfg; mkdir -p "$T/cfg/skills/ponytail-review"; echo x > "$T/cfg/skills/ponytail-review/SKILL.md"

skill() { printf '{"tool_name":"Skill","session_id":"S","cwd":"%s","tool_input":{"skill":"%s"}}' "${2:-$R}" "$1" | "$H/skill-log.sh"; }
send()  { printf '{"hook_event_name":"%s","tool_name":"Bash","session_id":"S","cwd":"%s","tool_input":{"command":%s},"tool_response":"%s"}' "$1" "${CWD:-$R}" "$(jq -Rn --arg c "$2" '$c')" "${3-}" | perl -e "alarm ${ALARM:-0}; exec @ARGV" "$H/pr-review-gate.sh" 2>"$T/err"; echo $?; }
run()   { send PreToolUse "$1"; }
gate()  { run "gh $P --base main"; }
opened() { send PostToolUse "gh $P" "https://github.com/a/b/pull/7" >/dev/null; }
expect() { [ "$2" = "$3" ] && ok "$1" || bad "$1 (exit $2, want $3)"; }
reviews() { skill ponytail-review "$@"; skill simplify "$@"; skill code-review "$@"; }

echo "# skill-log records repo and branch"
skill tdd
assert_contains "log line holds the repo top-level" "$(tail -1 "$DEV_OS_STATE/skill-usage.jsonl")" "\"repo\":\"$(git -C "$R" rev-parse --show-toplevel)\""
assert_contains "log line holds the branch" "$(tail -1 "$DEV_OS_STATE/skill-usage.jsonl")" '"branch":"feat/x"'

echo "# each missing review blocks"
expect "blocks when nothing ran" "$(gate)" 2
expect "an unparsable command with a pr news word is not blocked" "$(run "gh pr list --search 'pr news")" 0
expect "an unparsable PR command split over lines is blocked" "$(run "gh \\
  $P --title \"it's")" 2
skill simplify; skill code-review
expect "blocks without ponytail-review" "$(gate)" 2
assert_contains "names ponytail-review" "$(cat "$T/err")" "ponytail-review"
skill ponytail-review; rm "$DEV_OS_STATE/skill-usage.jsonl"; skill ponytail-review; skill code-review
expect "blocks without simplify" "$(gate)" 2
assert_contains "names simplify" "$(cat "$T/err")" "/simplify"
rm "$DEV_OS_STATE/skill-usage.jsonl"; skill ponytail-review; skill simplify
expect "blocks without code-review" "$(gate)" 2
assert_contains "names code-review" "$(cat "$T/err")" "/code-review"
assert_not_contains "code-review is named without an effort level" "$(cat "$T/err")" "medium"
skill code-review
expect "passes with all three" "$(gate)" 0

echo "# ponytail-review is required only when it is installed"
rm "$DEV_OS_STATE/skill-usage.jsonl"; skill simplify; skill code-review
expect "no ponytail-review skill: simplify + code-review pass" "$(CLAUDE_CONFIG_DIR=$T/bare gate)" 0
mkdir -p "$T/plug/plugins/cache/m/ponytail/1.0/skills/ponytail-review"; echo x > "$T/plug/plugins/cache/m/ponytail/1.0/skills/ponytail-review/SKILL.md"
expect "ponytail-review from a plugin is still required" "$(CLAUDE_CONFIG_DIR=$T/plug gate)" 2
skill ponytail:ponytail-review
expect "a plugin-named ponytail-review counts" "$(CLAUDE_CONFIG_DIR=$T/plug gate)" 0

echo "# wrappers are still caught"
rm "$DEV_OS_STATE/skill-usage.jsonl"
expect "env FOO=1 wrapper" "$(run "env FOO=1 gh $P")" 2
expect "bash -c wrapper" "$(run "bash -c \"gh $P\"")" 2
expect "cd x && wrapper" "$(run "cd x && gh $P")" 2
expect "gh pr view is not blocked" "$(run "gh pr view 7")" 0
expect "git push is not blocked" "$(run "git push origin feat/x")" 0
expect "the words in a body are not a PR" "$(run "echo gh $P")" 0
expect "a heredoc body is not a PR" "$(run $'cat <<EOF > body.md\ngh '"$P"$'\nEOF')" 0
expect "a pipe after a heredoc marker is caught" "$(run $'cat <<EOF | gh '"$P"$' --body-file -\nbody\nEOF')" 2
expect "a shift in arithmetic is not a heredoc" "$(run $'x=$((1<<2))\ngh '"$P")" 2
expect "a here-string is not a heredoc" "$(run "cat <<< x; gh $P")" 2
expect "wrapper flags are skipped (nice -n 5)" "$(run "nice -n 5 gh $P")" 2
expect "a shift between names is not a heredoc" "$(run $'x=$((a<<b))\ngh '"$P")" 2
expect "<< inside quotes is not a heredoc" "$(run $'echo "a<<y"\ngh '"$P")" 2
expect "a dashed heredoc word ends its body" "$(run $'cat <<END-X\nbody\nEND-X\ngh '"$P")" 2
expect "a heredoc fed to bash is caught" "$(run $'bash <<EOF\ngh '"$P"$'\nEOF')" 2
expect "a heredoc piped to sh is caught" "$(run $'cat <<EOF | sh\ngh '"$P"$'\nEOF')" 2
expect "sudo -u me wrapper" "$(run "sudo -u me gh $P")" 2
expect "env -u FOO wrapper" "$(run "env -u FOO gh $P")" 2
expect "timeout 5s wrapper" "$(run "timeout 5s gh $P")" 2
expect "command -v is a lookup, not a PR" "$(run "command -v gh $P")" 0
expect "backticks are caught" "$(run "\`gh $P\`")" 2
N='pr n''ew'
expect "the pr new alias is caught" "$(run "gh $N --base main")" 2
expect "the pr new alias behind a wrapper is caught" "$(run "env A=1 gh $N")" 2
expect "if ...; then is caught" "$(run "if git push; then gh $P; fi")" 2
expect "if as the command is caught" "$(run "if gh $P; then echo ok; fi")" 2
expect "else is caught" "$(run "if false; then :; else gh $P; fi")" 2
expect "elif is caught" "$(run "if false; then :; elif gh $P; then :; fi")" 2
expect "do is caught" "$(run "for i in 1; do gh $P; done")" 2
expect "while is caught" "$(run "while gh $P; do break; done")" 2
expect "until is caught" "$(run "until gh $P; do :; done")" 2
expect "! is caught" "$(run "! gh $P")" 2
expect "{ is caught" "$(run "{ gh $P; }")" 2
expect "time is caught" "$(run "time gh $P")" 2
expect "coproc is caught" "$(run "coproc gh $P")" 2
expect "a function body is caught" "$(run "function f { gh $P; }; f")" 2
expect "a redirect before gh is caught" "$(run ">x gh $P")" 2
expect "an fd redirect before gh is caught" "$(run "2>/dev/null gh $P")" 2
expect "an input redirect before gh is caught" "$(run "</dev/null gh $P")" 2
expect "an assignment then a redirect is caught" "$(run "FOO=1 >x gh $P")" 2
expect "a redirect glued to && is caught" "$(run "true&&>x gh $P")" 2
expect "a redirect between gh and pr is caught" "$(run "gh >x $P")" 2
expect "a redirect target named gh is not a PR" "$(run ">gh $P")" 0
expect "a process substitution is still its own command" "$(run "diff <(gh $P) x")" 2
assert_contains "example settings ask before pr new" "$(jq -r '.permissions.ask[]' ../settings.example.json)" "Bash(gh $N:*)"
reviews
expect "cd ~/repo targets that repo" "$(CWD=$O HOME=$T run "cd ~/repo && gh $P")" 0
expect "cd x; targets that repo" "$(CWD=$O run "cd $R; gh $P")" 0
expect "a cd after another command targets that repo" "$(CWD=$T run "git status && cd $R && gh $P")" 0
expect "a cd after the PR command is not its folder" "$(run "gh $P && cd $T && true")" 0
echo "# no repo resolves: fail closed (reviews are logged for the repo)"
expect "a non-repo folder blocks" "$(CWD=$T run "gh $P --fill")" 2
assert_contains "says to cd into the repo" "$(cat "$T/err")" "cd into the repo"
expect "a non-repo folder with --repo blocks" "$(CWD=$T run "gh $P --repo o/r --head lane/a --fill")" 2
assert_contains "--repo with no checkout gets its own message" "$(cat "$T/err")" "no local checkout"
expect "a non-repo folder with -R blocks" "$(CWD=$T run "gh $P -R o/r --fill")" 2
assert_contains "-R with no checkout gets its own message" "$(cat "$T/err")" "no local checkout"
expect "another tool's -R in a non-repo folder blocks" "$(CWD=$T run "ls -R && gh $P --fill")" 2
assert_contains "another tool's -R gets the cd message" "$(cat "$T/err")" "cd into the repo"
expect "a -R after the PR command blocks" "$(CWD=$T run "gh $P --fill; ls -R .")" 2
assert_contains "a -R after the PR command gets the cd message" "$(cat "$T/err")" "cd into the repo"
expect "gh -R before pr blocks" "$(CWD=$T run "gh -R o/r $P --fill")" 2
assert_contains "gh -R before pr gets its own message" "$(cat "$T/err")" "no local checkout"
expect "a later cd into a non-repo folder blocks" "$(run "git status && cd $T && gh $P")" 2
S="$T/my-gh tool"; mkdir "$S" && git -C "$S" init -q -b feat/x && git -C "$S" -c user.name=t -c user.email=t@t commit -q --allow-empty -m a; reviews "$S"
expect "a quoted cd path with gh and a space targets that repo" "$(CWD=$T run "cd \"$S\" && gh $P")" 0
expect "a gh word in an earlier command keeps the cd" "$(CWD=$T run "echo gh rocks; cd $R && gh $P")" 0
expect "a cd on its own line targets that repo" "$(CWD=$T run "cd $R
gh $P")" 0
expect "a cd in a subshell targets that repo" "$(CWD=$T run "(cd $R && gh $P)")" 0
expect "cd x || exit targets that repo" "$(CWD=$T run "cd $R || exit 1; gh $P")" 0
expect "a cd after leading spaces targets that repo" "$(CWD=$T run "  cd $R && gh $P")" 0
expect "a cd in a { } group targets that repo" "$(CWD=$T run "{ cd $R; gh $P; }")" 0
expect "if cd x; then targets that repo" "$(CWD=$T run "if cd $R; then gh $P; fi")" 0
expect "a cd inside the PR body is not its folder" "$(CWD=$T run "cd $R && gh $P --body \"Steps:
cd $T && gh pr new\"")" 0
expect "a cd inside a closed subshell is not gh's folder" "$(run "(cd $T && ls) && gh $P")" 0
expect "a closed subshell's cd into a reviewed repo does not pass an unreviewed one" "$(CWD=$O run "(cd $R && git log -1); gh $P")" 2
expect "pushd x && targets that repo" "$(CWD=$T run "pushd $R && gh $P")" 0
expect "cd x 2>/dev/null && targets that repo" "$(CWD=$T run "cd $R 2>/dev/null && gh $P")" 0
expect "a long > run after cd is checked within 5 s" "$(ALARM=5 run "cd $T $(printf '>%.0s' $(seq 40)) y | gh $P")" 0
expect "a long >a1 run after cd is checked within 5 s" "$(ALARM=5 run "cd $T $(printf '>a1%.0s' $(seq 30)) y | gh $P")" 0
expect "pushd then popd is back in the unreviewed repo" "$(CWD=$O run "pushd $R && popd && gh $P")" 2
expect "a cd inside a quoted commit message is not gh's folder" "$(CWD=$O run "git commit -m \"x; cd $R && y\" && gh $P")" 2
expect "a case pattern ) after cd keeps the cd" "$(CWD=$T run "cd $R && case x in x) gh $P;; esac")" 0
expect "a ) in a heredoc body after cd keeps the cd" "$(CWD=$T run "cd $R && cat <<EOF
)
EOF
gh $P")" 0
expect "relative cds chain from the folder before them" "$(CWD=$O run "cd $T && cd repo && gh $P")" 0
expect "cd x > /dev/null && targets that repo" "$(CWD=$T run "cd $R > /dev/null && gh $P")" 0
expect "cd x &>/dev/null && targets that repo" "$(CWD=$T run "cd $R &>/dev/null && gh $P")" 0
expect "cd -- x && targets that repo" "$(CWD=$R run "cd -- $O && gh $P")" 2
expect "an apostrophe in a heredoc body does not hide a later cd" "$(CWD=$R run "git commit -F- <<EOF
Don't ship yet
EOF
cd $O && gh $P --body 'x'")" 2
expect "a cd inside a heredoc body is not gh's folder" "$(CWD=$O run "cat > /dev/null <<EOF
cd $R && make
EOF
gh $P")" 2
expect "a case ) before a closed subshell does not keep its cd" "$(CWD=$O run "case x in a) ;; esac; (cd $R && git log -1); gh $P")" 2
expect "a cd that cannot be resolved keeps the folder before it" "$(CWD=$R run "cd $O && cd \"\$SUB\" && gh $P")" 2
rm "$DEV_OS_STATE/skill-usage.jsonl"

echo "# other repo or branch does not count"
reviews "$O"
expect "reviews logged for another repo" "$(gate)" 2
git -C "$R" switch -q -c feat/y; reviews; git -C "$R" switch -q feat/x
expect "reviews logged for another branch" "$(gate)" 2

echo "# a new PR restarts the window"
reviews
expect "reviewed branch passes" "$(gate)" 0
opened
expect "next PR needs its own round" "$(gate)" 2
reviews
expect "next PR passes once reviewed" "$(gate)" 0

summary
