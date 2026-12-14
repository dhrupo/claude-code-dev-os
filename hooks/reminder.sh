#!/bin/bash
. "$(dirname "$0")/dedupe.sh"
# UserPromptSubmit: stdout is added to Claude's context on every prompt. Keep it to one short paragraph.
# A prompt that looks like a correction is logged for learn.sh.
umask 077
INPUT=$(cat)
PROMPT=$(printf '%s' "$INPUT" | jq -r '.prompt // empty' 2>/dev/null)
printf '%s' "<rules>Rulebook: ~/.claude/CLAUDE.md (overrides skills, plugins and repo files). First line of every reply: lane 🟢/🟡/🔴 + bug|feature|refactor|question. Failing test first. Smallest change, planned files only. Ask before push/PR."
FIRST=$(printf '%s\n' "$PROMPT" | head -1)
NOTIFICATION=""
printf '%s' "$PROMPT" | grep -qE "<task-notification>|^\[SYSTEM NOTIFICATION" && NOTIFICATION=1
STATE="${DEV_OS_STATE:-$HOME/.claude/state}"
# Prints this session's learn log path; fails without a session id. Called only when there is a row to write.
learn_log() {
  local sid
  sid=$(printf '%s' "$INPUT" | jq -r '.session_id // empty' 2>/dev/null)
  [ -n "$sid" ] && mkdir -p "$STATE" && printf '%s' "$STATE/learn-$sid.jsonl"
}
if [ -z "$NOTIFICATION" ] && printf '%s' "$FIRST" | grep -qiE "^(no|nope|wrong)([,.!]|$)|^nope |\bwhy (did|didn'?t) you\b|\bstop doing\b|\bi told you\b|^i said\b|^(that'?s|that is|this is|it'?s) not what i\b" \
   && ! printf '%s' "$FIRST" | grep -qiE "^no[,.!]? *(worries|need|problem|rush|continue|keep going|go on|go ahead|thanks|thank you)\b"; then
  printf '%s' " Correction spotted: after fixing it, run reflect to capture the lesson."
  LOG=$(learn_log) && jq -nc --arg n "$(printf '%s' "$PROMPT" | head -c 120)" '{time:(now*1000|floor), type:"correction", note:$n}' >> "$LOG"
fi
PR_LINK_PATTERN='https://(www\.)?github\.com/[^/[:space:]]+/[^/[:space:]]+/pull/[0-9]+(#[A-Za-z0-9_-]+)?'
if [ -z "$NOTIFICATION" ] && [[ $PROMPT =~ $PR_LINK_PATTERN ]]; then
  printf '%s' " PR link: validate every finding, then run reflect on each VALID one before drafting replies."
  # Only a review that came in is a mistake to learn from; a teammate's PR link is not.
  REVIEW_CAME_IN="(reviews? (is|are)|review's) in([^[:alnum:]]|$)|#pullrequestreview-|#discussion_r"
  printf '%s' "$PROMPT" | grep -qiE "$REVIEW_CAME_IN" \
    && LOG=$(learn_log) && printf '%s' "$PROMPT" | grep -oE "$PR_LINK_PATTERN" | sort -u \
    | jq -Rc '{time:(now*1000|floor), type:"pr-review", note:.}' >> "$LOG"
fi
printf "%s" "</rules>"
