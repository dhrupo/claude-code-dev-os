#!/bin/bash
# bin/relay-loop and bin/claude-relay: a handoff starts the next session by itself.
. "$(dirname "$0")/lib.sh"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export DEV_OS_STATE="$T/state" DEV_OS_RELAY_TTY=ttytest DEV_OS_RELAY_WAIT=0 DEV_OS_RELAY_END_DELAY=0
mkdir -p "$T/fakebin" "$T/work" "$T/state"
HANDOFF="$T/work/handoff.html"; echo "<p>next</p>" > "$HANDOFF"
LOG="$T/claude.log"
NOTE="$DEV_OS_STATE/relay-ttytest"

# First run asks relay-loop to end it; later runs just log and exit.
cat > "$T/fakebin/claude" <<EOF
#!/bin/bash
echo "\$PWD|\$DEV_OS_RELAY_LOOP|\$*" >> "$LOG"
if [ -n "\$FAKE_GONE" ] && [ ! -f "$T/ran" ]; then
  touch "$T/ran"; printf '%s\\n%s\\n' "\$FAKE_GONE" "$T/work" > "$NOTE"
fi
if [ ! -f "$T/ran" ] && [ -n "\$FAKE_HANDOFF" ]; then
  touch "$T/ran"
  CLAUDE_PID=\$\$ "$ROOT/bin/relay-loop" "\$FAKE_HANDOFF" >/dev/null
  sleep 5 & wait
fi
EOF
chmod +x "$T/fakebin/claude"
export PATH="$T/fakebin:$PATH"

[ -x "$ROOT/bin/relay-loop" ] && ok "relay-loop is executable" || bad "relay-loop is executable"
[ -x "$ROOT/bin/claude-relay" ] && ok "claude-relay is executable" || bad "claude-relay is executable"

sleep 30 & FAKE=$!
out=$(cd "$T/work" && CLAUDE_PID=$FAKE "$ROOT/bin/relay-loop" "$T/nope.html" 2>&1); rc=$?
[ "$rc" -ne 0 ] && ok "missing handoff: non-zero exit" || bad "missing handoff: non-zero exit"
assert_contains "missing handoff: says so" "$out" "handoff file not found"
[ ! -f "$NOTE" ] && ok "missing handoff: no note" || bad "missing handoff: no note"
kill -0 $FAKE 2>/dev/null && ok "missing handoff: session left alone" || bad "missing handoff: session left alone"

out=$(cd "$T/work" && DEV_OS_RELAY_LOOP= CLAUDE_PID=$FAKE "$ROOT/bin/relay-loop" "$HANDOFF" 2>&1); rc=$?
[ "$rc" -ne 0 ] && [ ! -f "$NOTE" ] && kill -0 $FAKE 2>/dev/null && ok "outside the loop: nothing written, nothing ended" || bad "outside the loop: nothing written, nothing ended"

out=$(cd "$T/work" && DEV_OS_RELAY_LOOP=1 CLAUDE_PID=$FAKE "$ROOT/bin/relay-loop" "$HANDOFF" 2>&1); rc=$?
[ "$rc" -eq 0 ] && ok "relay-loop exits 0" || bad "relay-loop exits 0 ($rc)"
assert_contains "note holds the handoff path" "$(sed -n 1p "$NOTE" 2>/dev/null)" "$(cd "$T/work" && pwd -P)/handoff.html"
[ -d "$(sed -n 2p "$NOTE" 2>/dev/null)" ] && ok "note holds a folder" || bad "note holds a folder"
for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 $FAKE 2>/dev/null || break; sleep 0.3; done
kill -0 $FAKE 2>/dev/null && { bad "relay-loop signals CLAUDE_PID"; kill $FAKE; } || ok "relay-loop signals CLAUDE_PID"
wait $FAKE 2>/dev/null

echo "<p>md</p>" > "$T/work/handoff.md"
rm -f "$NOTE"; sleep 30 & FAKE=$!
(cd "$T/work" && DEV_OS_RELAY_LOOP=1 CLAUDE_PID=$FAKE "$ROOT/bin/relay-loop" "$T/work/handoff.md" >/dev/null 2>&1)
assert_contains "accepts a .md handoff" "$(cat "$NOTE" 2>/dev/null)" "handoff.md"
kill $FAKE 2>/dev/null; wait $FAKE 2>/dev/null

# claude-relay: no note -> plain claude once, then exit
rm -f "$NOTE" "$LOG"
out=$("$ROOT/bin/claude-relay" --foo 2>&1); rc=$?
[ "$rc" -eq 0 ] && ok "no note: exits" || bad "no note: exits ($rc)"
[ "$(wc -l < "$LOG" | tr -d ' ')" = 1 ] && ok "no note: claude started once" || bad "no note: claude started once"
assert_contains "starts plain claude with the given args" "$(cat "$LOG")" "|1|--foo"
assert_not_contains "no permission-skip flag" "$(cat "$LOG")" "dangerously"

# claude-relay: note -> next session in the note's folder
mkdir -p "$T/repo"; rm -f "$LOG" "$T/ran"
out=$(cd "$T/work" && FAKE_HANDOFF="$HANDOFF" DEV_OS_RELAY_LOOP= "$ROOT/bin/claude-relay" 2>&1); rc=$?
[ "$(wc -l < "$LOG" | tr -d ' ')" = 2 ] && ok "note: claude restarted once, not replayed" || bad "note: claude restarted once, not replayed ($(cat "$LOG"))"
assert_contains "restart prompt names the handoff" "$(sed -n 2p "$LOG")" "Read $(cd "$T/work" && pwd -P)/handoff.html and do its Next list."
assert_contains "restart runs in the note's folder" "$(sed -n 2p "$LOG")" "$(cd "$T/work" && pwd -P)|"
assert_contains "tells what it will start" "$out" "next session from"
[ ! -f "$NOTE" ] && ok "note is consumed" || bad "note is consumed"

rm -f "$LOG" "$T/ran"
(cd "$T/work" && FAKE_HANDOFF="$HANDOFF" DEV_OS_RELAY_LOOP= DEV_OS_RELAY_WAIT=0 "$ROOT/bin/claude-relay" --model opus -c --resume abc -p >/dev/null 2>&1)
assert_contains "relayed session keeps the launch flags" "$(sed -n 2p "$LOG")" "|1|--model opus Read "
assert_not_contains "relayed session drops --resume and its id" "$(sed -n 2p "$LOG")" "abc"
assert_not_contains "relayed session drops -c and -p" "$(sed -n 2p "$LOG" | tr ' ' '\n' | grep -xE -- '-c|-p')" "-"

rm -f "$LOG" "$T/ran"
(cd "$T/work" && FAKE_HANDOFF="$HANDOFF" DEV_OS_RELAY_LOOP= "$ROOT/bin/claude-relay" --session-id 1111 --model opus --session-id=abc2 --from-pr 5 --from-pr=6 >/dev/null 2>&1)
assert_contains "relayed session keeps flags next to --session-id" "$(sed -n 2p "$LOG")" "|1|--model opus Read "
assert_not_contains "relayed session drops --session-id and its id" "$(sed -n 2p "$LOG")" "session-id"
assert_not_contains "relayed session drops --from-pr and its number" "$(sed -n 2p "$LOG")" "from-pr"

# relay-loop takes the folder from the start command, not from a quoted runbook line after it
mkdir -p "$T/good" "$T/evil"
printf '<pre><code>cd %s &amp;&amp; claude-relay</code></pre>\n<p>Runbook: <code>cd %s &amp;&amp; npm test</code></p>\n' "$T/good" "$T/evil" > "$T/work/start.html"
rm -f "$NOTE"; sleep 30 & FAKE=$!
(cd "$T/work" && DEV_OS_RELAY_LOOP=1 CLAUDE_PID=$FAKE "$ROOT/bin/relay-loop" "$T/work/start.html" >/dev/null 2>&1)
assert_contains "note folder is the start command's folder" "$(sed -n 2p "$NOTE" 2>/dev/null)" "$(cd "$T/good" && pwd -P)"
kill $FAKE 2>/dev/null; wait $FAKE 2>/dev/null
printf '<pre><code>cd %s &amp;&amp; DEV_OS_X=1 claude-relay</code></pre>\n' "$T/good" > "$T/work/start-env.html"
rm -f "$NOTE"; sleep 30 & FAKE=$!
(cd "$T/work" && DEV_OS_RELAY_LOOP=1 CLAUDE_PID=$FAKE "$ROOT/bin/relay-loop" "$T/work/start-env.html" >/dev/null 2>&1)
assert_contains "note folder survives an env prefix before claude" "$(sed -n 2p "$NOTE" 2>/dev/null)" "$(cd "$T/good" && pwd -P)"
kill $FAKE 2>/dev/null; wait $FAKE 2>/dev/null
printf '<pre><code>cd %s &amp;&amp; claude-relay</code></pre>\n<p>Check: <code>cd %s &amp;&amp; bash /x/claude-kit/tests/run.sh</code></p>\n' "$T/good" "$T/evil" > "$T/work/start-path.html"
rm -f "$NOTE"; sleep 30 & FAKE=$!
(cd "$T/work" && DEV_OS_RELAY_LOOP=1 CLAUDE_PID=$FAKE "$ROOT/bin/relay-loop" "$T/work/start-path.html" >/dev/null 2>&1)
assert_contains "a later line with claude in a path is not the start command" "$(sed -n 2p "$NOTE" 2>/dev/null)" "$(cd "$T/good" && pwd -P)"
kill $FAKE 2>/dev/null; wait $FAKE 2>/dev/null

# relay_note <html>: run relay-loop on that handoff with HOME=$T; prints its output, leaves the note.
relay_note() {
  printf '%s\n' "$1" > "$T/work/folder.html"; rm -f "$NOTE"; sleep 30 & FAKE=$!
  (cd "$T/work" && HOME=$T DEV_OS_RELAY_LOOP=1 CLAUDE_PID=$FAKE "$ROOT/bin/relay-loop" "$T/work/folder.html" 2>&1)
  kill $FAKE 2>/dev/null; wait $FAKE 2>/dev/null
}
relay_note "<pre><code>cd $T/good &amp;&amp; claude-relay</code></pre><p>Quoted: <code>cd $T/evil &amp;&amp; claude-relay --model x</code></p>" >/dev/null
assert_contains "the first start command wins" "$(sed -n 2p "$NOTE" 2>/dev/null)" "$(cd "$T/good" && pwd -P)"
relay_note "<p>Fix: key on the \"Start command:\" line. Quoted: <code>cd $T/evil &amp;&amp; claude-relay</code></p>
<p><strong>Start command:</strong> <code>cd $T/good &amp;&amp; clauded-work 'Read it'</code></p>" >/dev/null
assert_contains "the Start command line beats a quoted start command above it" "$(sed -n 2p "$NOTE" 2>/dev/null)" "$(cd "$T/good" && pwd -P)"
relay_note "<pre><code>cd ~/good &amp;&amp; claude-relay</code></pre>" >/dev/null
assert_contains "cd ~/dir resolves under HOME" "$(sed -n 2p "$NOTE" 2>/dev/null)" "$(cd "$T/good" && pwd -P)"
relay_note "<pre><code>cd \"\$HOME/good\" &amp;&amp; claude-relay</code></pre>" >/dev/null
assert_contains "cd \"\$HOME/dir\" resolves under HOME" "$(sed -n 2p "$NOTE" 2>/dev/null)" "$(cd "$T/good" && pwd -P)"
[ "$(grep -c '/"$HOME"}' "$ROOT/bin/relay-loop")" = 1 ] && ok "the HOME replacement is quoted (bash 5.2 patsub)" || bad "the HOME replacement is quoted (bash 5.2 patsub)"
out=$(relay_note "<pre><code>cd $T/missing &amp;&amp; claude-relay</code></pre>")
assert_contains "a missing start folder is named" "$out" "$T/missing"

# a note whose handoff vanished stops the loop
rm -f "$LOG" "$T/ran"
out=$(FAKE_GONE="$T/gone.html" "$ROOT/bin/claude-relay" 2>&1); rc=$?
[ "$rc" -ne 0 ] && ok "gone handoff: stops" || bad "gone handoff: stops"
[ "$(wc -l < "$LOG" | tr -d ' ')" = 1 ] && ok "gone handoff: no second session" || bad "gone handoff: no second session"

QDIR="$T/it's; touch $T/pwned #"; mkdir -p "$QDIR"; echo "<p>q</p>" > "$QDIR/handoff.html"
printf '%s\n%s\n' "$QDIR/handoff.html" "$QDIR" > "$NOTE"
STOPPED=$(set -m; DEV_OS_RELAY_WAIT=3 bash -c 'relay=$1; shift; . "$relay"' _ <(sed '/^rm -f "\$NOTE"$/d; /^DEV_OS_RELAY_LOOP=1 claude "\$@"; code=\$?$/d' "$ROOT/bin/claude-relay") --model opus -c > "$T/stopped.out" 2>&1 & for _ in $(seq 50); do grep -q "Ctrl+C within" "$T/stopped.out" && break; sleep 0.2; done; sleep 0.2; kill -INT %1; wait %1; cat "$T/stopped.out")
BYHAND=${STOPPED#*Start it by hand: }
(cd "$T" && PATH="$T/fakebin:$PATH" bash -c "$BYHAND") >/dev/null 2>&1
assert_contains "stopped: the by-hand command is offered" "$STOPPED" "Start it by hand: "
assert_contains "stopped: the by-hand command keeps the launch flags" "$STOPPED" "claude --model opus "
assert_contains "stopped: a quote in the folder runs nothing extra" "[$(test -e "$T/pwned" && echo ran)]" "[]"
assert_contains "stopped: the by-hand command enters the folder" "$(tail -1 "$LOG")" "$QDIR|"
assert_contains "stopped: the by-hand session gets the launch flags" "$(tail -1 "$LOG")" "|--model opus Read "
assert_not_contains "stopped: the by-hand command drops -c" "$BYHAND" " -c "
[ "$(grep -c 'next_args=()' "$ROOT/bin/claude-relay")" = 1 ] && ok "claude-relay parses the launch args once" || bad "claude-relay parses the launch args once"

flag="--dangerously-skip-""permissions"
hits=$(cd "$ROOT" && git grep -n -- "$flag" 2>/dev/null || true)
[ -z "$hits" ] && ok "repo never uses the permission-skip flag" || bad "repo uses the permission-skip flag: $hits"

summary
