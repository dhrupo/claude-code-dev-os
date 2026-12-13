#!/bin/bash
. "$(dirname "$0")/dedupe.sh"
# PreToolUse(Bash): block `gh pr create` (or its `new` alias) until ponytail-review (if installed), simplify and code-review ran for this repo + branch.
# PostToolUse(Bash): log an opened PR, which starts the next review window.
PY="$(dirname "$0")/pr-review-gate.py"
[ -f "$PY" ] || { echo '{"systemMessage":"dev-os: pr-review-gate.py missing, copy hooks/*.py"}'; exit 0; }
# Runs on every Bash call: start python only when the command could open a PR.
INPUT=$(cat)
[[ $INPUT == *create* || ( $INPUT == *gh* && $INPUT == *new* ) ]] || exit 0
exec python3 -I "$PY" <<<"$INPUT"
