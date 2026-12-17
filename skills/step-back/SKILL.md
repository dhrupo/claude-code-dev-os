---
name: step-back
description: Use after the step 6 review loop (and the deep review, when it runs), before opening a PR. Re-read the whole diff cold, as if a stranger wrote it, then give a plain-words summary.
---

# Step Back

1. `git diff <base>...HEAD` — read the ENTIRE diff top to bottom as if a stranger wrote it.
   Work not committed yet: `git diff $(git merge-base <base> HEAD)`. A plain `git diff <base>` also shows what landed on the base after you branched.
   `<base>` is `origin/<base>` after `git fetch`: a stale local base shows already-merged commits as yours. No remote: the local `<base>`.
2. Ask honestly: **would I approve this?** Anything surprising, half-finished, or wider than the plan?
3. Confirm step 6 ran as CLAUDE.md defines it: `ponytail-review` (if installed), `/simplify`, `/code-review` with its valid findings fixed, tests re-run after. Round 2 is the last: its fixes get covering tests, not a 3rd review, and go under `Not proven:` with their commit. A review or its re-run missing → run it now.
   `pr-review-gate.sh` blocks `gh pr create` (or `gh pr new`) until the three reviews ran; it never checks fixed findings or re-run tests: this step does.
4. Re-check the plan's "What won't change" against the real diff. Each test it names as a guard ("kept safe by …") must be in the build-check covering run or the step 9 rerun; a missing one runs now. A guard run older than the last edit to a file it covers (step 6 fixes too: compare the run file's mtime with each changed file's) is stale: rerun it.
5. If something is off, say so and go back to build. Don't rationalise it away.
6. A rule copied into the rulebook and a skill gets each edit in every copy (`grep -rn "<key phrase>" CLAUDE.md skills/`). A changed step number or loop: grep every skill for that step so they agree. A check moved to another step: list each input it reads (the diff, HEAD, a draft PR body) and confirm each exists at the new spot; a saved result reused at a later step names the HEAD and inputs it ran on.

## Then summarise in plain words
- A real-life comparison first, then what it does for the user ("a refunded order used to still send the receipt; now it doesn't").
- What changed, with `file:line`.
- What you deliberately did NOT do, and why.
- **Decisions I made for you:** each `Claude decides` line and any other silent choice, with `file:line`.
- **Not proven:** what the green checks do not cover, with the commit of the last covering run.

Then run `wrapup` (🔴 only): the summary above goes on its page; chat keeps the rulebook's final-report shape (result line, `Status:`, `Not proven:`).

Then run `reflect` (what did this task teach us?). Only after this is clean: the 5b hand test and the step 10 preview go out as one STOP; the user's "ship" starts step 10.
