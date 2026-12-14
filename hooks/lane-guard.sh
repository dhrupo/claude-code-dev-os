#!/bin/bash
. "$(dirname "$0")/dedupe.sh"
# PreToolUse: block an edit to a file another active lane claims in its scope.txt, or to a lane's frozen base.
PY="$(dirname "$0")/lane-guard.py"
[ -f "$PY" ] || { echo '{"systemMessage":"dev-os: lane-guard.py missing, copy hooks/*.py"}'; exit 0; }
exec python3 -I "$PY"
