---
name: wrapup
description: Use at the end of every 🔴 task, called by step-back before reflect. Writes one wrap-up page (why, what changed, before/after, what was left out) the user can read at a glance. Blocks nothing.
---

# Wrapup — one page at the end of a task

The chat summary scrolls away. This page stays next to the plan and shows the change at a glance.
It is a page only. It blocks nothing: no commit, PR or stop waits for it.

## Where
- 🔴: `<plan folder>/wrapup.md`, next to `proposal.md` and `tasks.md`.
- 🟡: no page; step-back's summary goes straight into the chat final report.

## Write the page
Start with `# Wrap-up — <id>` and one sentence on what the user gets now. Then these four sections, in this order:

1. `## Why`: 2-3 plain lines, was → now, with a real example, from the plan's "What's wrong / what we're adding".
2. `## What changed`: one table row per changed file: the `file:line`, then one line on what it does now.
   Take the file list from `git diff <base>...HEAD --stat`, plus `git status` for work not committed yet.
3. `## Before / After`: the before and after from `evidence/`.
   - Screenshots: each pair side by side, before (relay 1b) left, after (build-check) right. A new screen has only an after shot.
   - No screen (CLI, library): the red run above the green run, as code blocks.
   - Neither exists: one line, "no visual change".
   Show only what `evidence/` already holds. build-check saves the proof; this skill makes none.
4. `## Decisions, left out, not proven`: from step-back's summary: each `Claude decides` line with its `file:line`,
   what was deliberately not done and why, and the `Not proven:` list.

End the page with one line: the next action (usually the 5b "ship?" stop).

## Then in chat
The rulebook's final-report shape stays; the page holds the long version:
- the result line: what the user gets now;
- the commands run, with their counts and failing lines (full output in `evidence/`);
- the files that changed, by name;
- the path to `wrapup.md`;
- `Status:`, then `Not proven:`. When the 5b stop follows in the same turn, its question is the last block.
