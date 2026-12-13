#!/bin/bash
. "$(dirname "$0")/dedupe.sh"
# PreToolUse(Skill) + UserPromptExpansion (typed /skill): one line per skill use, read by learn.sh and meditate.
STATE="${DEV_OS_STATE:-$HOME/.claude/state}"
umask 077
mkdir -p "$STATE" 2>/dev/null
EV=$(cat)
CWD=$(jq -r '.cwd // "."' <<<"$EV" 2>/dev/null)
REPO=$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null)
BRANCH=$(git -C "$CWD" branch --show-current 2>/dev/null)
jq -c --arg repo "$REPO" --arg branch "$BRANCH" '(if .tool_name == "Skill" then .tool_input.skill elif .hook_event_name == "UserPromptExpansion" then (.command_name // "" | ltrimstr("/")) else empty end) as $s
  | select($s != "") | {time:(now*1000|floor), skill:$s, cwd:.cwd, sid:.session_id, repo:$repo, branch:$branch}' <<<"$EV" 2>/dev/null >> "$STATE/skill-usage.jsonl"
exit 0
