---
name: meditate
description: Use only when the user asks (or lessons.md passes its size budget). Audits CLAUDE.md, lessons.md and skills for stale, duplicate, contradicting or verbose rules and proposes cuts.
---

# Meditate — tidy what we have learned

Keep the pages you still use, merge the repeats, throw out what no longer applies.

1. Read `~/.claude/CLAUDE.md`, `~/.claude/lessons.md`, the skill descriptions, and `~/.claude/state/skill-usage.jsonl`
   (with 30+ days of log, a skill never used is a candidate to retire: slash-command use may not be logged, so ask
   about each one; never delete).
2. Spawn 2 agents in parallel: A audits rules + lessons, B audits skills. Each flags:
   - **stale** — names a file, function or flag that no longer exists (verify by grep),
   - **duplicate** — the same rule in 2+ places (keep one owner, point to it elsewhere),
   - **contradicting** — two rules disagree,
   - **verbose** — can be said in half the words,
   - **demotable** — a lesson that a test, grep or hook could check instead. List the grep in the step 4 table.
     Keep the lesson with its Check text, and name the `build-check` mechanical grep in that text.
     Never delete it for being demoted: `build-check` and `pre-merge-review` walk only `lessons.md`. A lesson and its grep are not duplicates.
   Before flagging, grep `~/.claude/tests/` for the text: a test that pins it means it is on purpose.
3. Fewer than 3 findings → say "nothing worth tidying" and stop.
4. Show one table: item → finding → proposed change → evidence.
5. ASK before applying any deletion, merge or edit. Apply only what is approved, commit, and re-run the tests.

## Gotchas
- Two files disagree on a tool version: check the tool's own release notes before picking one. Upstream text is often the right copy.
- A word trim on a rule keeps every `not X` contrast, limiting word (`only`, `just`, `unsaved`) and named anti-pattern.
  Check: diff old vs new; a removed word that says what the rule forbids or limits stays.
- Changing a file name or format (`.md` → `.html`): grep the owning skill for every use first: archive names,
  headings it parses, wrappers that restate it.
