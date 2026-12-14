#!/bin/bash
. "$(dirname "$0")/dedupe.sh"
# PreToolUse(Skill) + UserPromptExpansion (typed /skill): one line per skill use, read by learn.sh and meditate.
STATE="${DEV_OS_STATE:-$HOME/.claude/state}"
umask 077
EV=$(cat)
{ read -r SKILL; read -r CWD; } < <(jq -r '(if .tool_name == "Skill" then .tool_input.skill elif .hook_event_name == "UserPromptExpansion" then (.command_name // "" | ltrimstr("/")) else "" end // ""), (.cwd // ".")' <<<"$EV" 2>/dev/null)
[ -n "$SKILL" ] || exit 0
mkdir -p "$STATE" 2>/dev/null
# The repo + branch key must match the one pr-review-gate.py computes.
{ read -r REPO; read -r BRANCH; } < <(git -C "$CWD" rev-parse --show-toplevel --abbrev-ref HEAD 2>/dev/null)
jq -c --arg skill "$SKILL" --arg repo "$REPO" --arg branch "$BRANCH" '{time:(now*1000|floor), skill:$skill, cwd:.cwd, sid:.session_id, repo:$repo, branch:$branch}' <<<"$EV" 2>/dev/null >> "$STATE/skill-usage.jsonl"
exit 0
