---
name: plan
description: Use after grilling, when a 🔴 change needs a written plan, before any code. Writes a one-page plan, a task list and scope.txt, then runs plan-check, whose one stop asks "Build it?". Not for 🟢 questions or 🟡 one-file fixes.
---

# Plan

## Where
`~/Documents/plans/<project>/<id>/` — `<id>` is a short kebab slug (`add-csv-export`). Never inside the code repo.

## Files
Copy `${CLAUDE_SKILL_DIR}/template/` into the plan folder, then fill it in:
1. `proposal.md` — one page, plain words, keep its four headings.
2. `tasks.md` — checkboxes, one commit-sized slice each, failing test named first. Copy into it every
   `Claude decides: <point>` line from the chat so far.
3. `scope.txt` — every repo-relative file or glob this change may touch, tests included, one per line.
   A plan that changes a stated behaviour (a default, a limit, a rule) greps the docs and rules for the old claim;
   each hit goes in `scope.txt`.
4. `evidence/` — empty; later steps save test runs and screenshots here.

## Activate the scope for the hooks
If the pointer file already names another plan whose files are uncommitted in this tree, another session works there:
do not overwrite it. Plan in a git worktree instead.
```bash
echo ~/Documents/plans/<project>/<id>/scope.txt > "$(git rev-parse --absolute-git-dir)/dev-os-scope"
```
Clear it when the PR is opened: `rm -f "$(git rev-parse --absolute-git-dir)/dev-os-scope"`. In a lane worktree, keep it until the PR merges: it is the lane's claim, and `lane done` frees it.

## Diagram
For 3 or more parts (a part is a file, layer, repo or hook; tests don't count) or a changed flow, add ONE Mermaid
diagram under "What we'll change", drawn before → after, nodes named as the code names them.
Pick the chart for the job: `sequenceDiagram` for who calls whom, `stateDiagram-v2` for status changes, `flowchart LR`
for steps and decisions. Keep it to at most 8 boxes with labels of 5 words or fewer.
Mark the change with `A:::new`, `B:::removed`, `C:::changed` (flowchart and state diagrams only).

## Rules
- A speed fix names its change only after a profile of the slow path (top frames saved in `evidence/`); a guessed
  hot spot is a hypothesis to test, not the plan's fix.
- "How we'll know it works" lists numbered acceptance criteria (AC1, AC2 …), each tied to its failing test or evidence
  file. A removal's "nothing remains" criterion uses `git grep --untracked`, word-bounded on `-` and `_`, from the first draft.
- A manual check (hand test) is a runbook for the user saved in `evidence/`, not a step the agent can tick; say so.
- No changelog line in a fix plan unless the user asks: release notes are written at release time.

## Then
Run `plan-check` at once. Its one stop sends `proposal.md` (and the repro link) and asks "Build it?". Do not write
code until the user says yes.
