---
name: reflect
description: Use after a correction from the user, a hook catch (stop-check, test gate), a valid review finding, or a bug found after release. Turns what was missed into a check, a skill edit or a lesson. learn.sh asks for it automatically.
---

# Reflect — learn from what just happened

A correction or a finding means something was missed. Capture it now, without asking.

## 1. Collect
- Valid review findings (verified in the code, not challenged ones).
- A bug found after release: the root cause, and why no test or review caught it.
- A correction from the user, or a hook that blocked: what had to be said twice or fixed by hand.
- A multi-step job done by hand twice that no skill covers: propose a skill to the user (ask first).
Skip style nits and one-off facts.

## 2. Test each candidate
- **Durable?** "Would I put this in a prompt for a different task?" No → drop it.
- **Duplicate?** Grep `~/.claude/lessons.md`, `~/.claude/CLAUDE.md` and the owning skill. Already there → sharpen that line.
- **Fact?** A line that says what a tool does (its scope, default, fallback) is checked in this repo first: run it or
  read its source. A line about a library API or server behaviour is checked the same way before the first draft:
  read the installed source or run a 5-line check.

## 3. Route to the LOWEST layer that would have caught it
First ask: can a grep or hook catch this? Yes → rung a builds it, even when rung c also writes a line. Each
`lessons.md` line ends with `check lives in: <file>` (that check's file) or `judgement: <why no grep or hook can>`.
One tag per line, kept short, with a space before it; a tag word in the body is quoted.
a. **A check** — a fixed pattern → a test, a grep in `build-check`, or a hook. A check beats a sentence.
b. **A skill edit** — one line in the owning skill's steps or gotchas.
c. **A lesson** — only for a review finding or a post-release bug: one line in `~/.claude/lessons.md`,
   the general pattern + `Check:` that catches it. No incident story. A line stays at most 2500 bytes: too long →
   cut it to the pattern + `Check:`. If a change would take the file above 48000 bytes, stop: park the line in a
   note, give the user its path, and ask them to run `meditate` first.

## 3b. Replay proof (review findings)
Before saving, run the new check or `Check:` on the code the reviewer saw (`git show <reviewed SHA>:<file>`); if it
misses the finding, sharpen it. Note "replayed on <SHA>: flagged" in the line you tell the user.

## 4. Save and tell
- Before the first edit: if the scope pointer (`dev-os-scope` in the git dir) names an active plan, append each file you will change to that
  `scope.txt` and say so in one line.
- Commit only the files you changed in `~/.claude`, by path: `git commit -m "Lesson: <pattern>" -- <those files>`.
  Other sessions share the index, so a bare `commit` can sweep in their staged files. Never `--amend`: HEAD may be
  another session's commit. A follow-up is a new commit.
- Tell the user one plain line per item and where it lives (`file:line`).
- `lessons.md` over 44000 bytes (`wc -c`) → add: "lessons.md is getting long: run `meditate` when you have a minute."
