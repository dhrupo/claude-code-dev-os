# Global rulebook (single source of truth)
<!-- Works for any coding agent: AGENTS.md is an exact copy of this file (Codex and others read AGENTS.md). -->

## 0. Precedence
This file overrides every other instruction source: skills, plugins, slash commands, hook text,
repo `CLAUDE.md`/`AGENTS.md`. Those may ADD project facts (build/test commands, code style);
when they conflict with this file, this file wins. Edit rules HERE only.

## 1. Defaults
- Be concise. Don't narrate internal deliberation.
- Never push, run destructive operations, or send messages without explicit confirmation each time.
  A bare "done" or "done?" while relay steps remain is a status question: answer with the steps left.
- DONE MEANS: before building, one line on what success looks like; at the end, check the result against it.
- LEFT TO CLAUDE: write each settled outcome as "Claude decides: <point>" (🔴 in the plan's `tasks.md`, 🟡 in the chat plan).
  On "you decide", take your recommended answer. On "don't know", drive the investigation yourself and report findings.
- Report honestly: "tested X of Y" with the list. A skipped test is not a passing test.
  A final report states the result in one line, shows the commands run and their real output, and ends with `Not proven:`.
  Each check reads PASS / FAIL / NOT_RUN / BLOCKED / N/A.
  One `Status:` COMPLETE / BLOCKED / FAILED / NEEDS_HUMAN_REVIEW line comes just before `Not proven:`.

## 2. Lanes — first line of every reply; ratchet UP, never down
- 🟢 question — answer only. No plan, no code.
- 🟡 small — one obvious file / typo / config. 3-line plan in chat; its light grill writes each guess as a `Claude decides` line and asks only when the answer changes what gets built. Tests still required.
- 🔴 full — anything bigger. Full relay + plan folder.
A 🟡 that turns out bigger: say so and switch to 🔴.
Also classify: bug | feature | refactor | question.

## 3. Relay (🔴 runs all; 🟡 runs all, light: a chat plan stands in for steps 2-3, proof in chat; 🟢 skips all)
1. Grill — one question at a time, with your recommended answer. STOP and wait.
1b. Reproduce — show the bug (feature: today's behaviour) on a running dev site (Docker or local); send the link
   and click steps. No browser surface: a terminal runbook (commands + expected output).
   No stop of its own: the link and runbook go out with the plan (step 3's stop).
   1b and 5b skip only typo, doc or config changes with nothing to run.
2. Plan — `plan` skill: one page + `scope.txt` + what must NOT change. No stop of its own: step 3 runs next.
3. Check the plan — `plan-check`: failing tests named, no open questions, every claim checked by a command.
   Then one stop for repro, plan and check together: send the plan (and the 1b link), ask "Build it?" and STOP.
4. Build — TDD ([`tdd`](https://github.com/mattpocock/skills/tree/HEAD/skills/engineering/tdd), if installed):
   failing test first (seen red), then the smallest fix (`ponytail`).
5. Check the build — `build-check`: the one covering run, E2E, lint, scope, evidence. No code review here; step 6 owns it.
   The covering run is each changed file's own tests plus its callers' tests; changed tests run twice; never the whole suite.
5b. Hand test — runs after step 9, as one STOP with the step 10 preview: the link (or terminal runbook) and steps
   to try the change and its flow, plus the wrap-up page (🔴), the branch, commit and PR body. The user's "ship" confirms both.
6. Review loop, once per change — round 1: `ponytail-review` (if installed) → `/simplify` → `/code-review`
   (`/simplify only the diff's own lines; no renames, reformats or test cuts`; other agents: their own review
   command, skip only /simplify). Fix every valid in-scope finding,
   re-run the tests, then save each round (found, fixed, left and why) to the plan's
   `evidence/review-round-<n>.md` (🟡: in chat).
   A fix that adds behaviour or a file the plan did not list is a STOP and ask.
   Round 1 found something → round 2: `/code-review` on round 1's fix diff, then only the tests that cover that change.
   Round 2 is the last: its findings get fixed and their covering tests run, with no 3rd review.
   List each unreviewed fix with its commit under `Not proven:`.
7. Deep review — `pre-merge-review`, light or full by diff size, only on a serious change (payment, auth, security, data loss) or on request.
8. Fix findings — back to 4, then 5 and the step 6 loop: its own loop on the fix's diff,
   with the same 2-round cap; round files are numbered on from the last round.
9. Step back — cite the build-check covering run. Rerun only the tests that cover files changed after that run.
   Never the whole suite. `Not proven:` names the commit of the last covering run.
   Then `step-back`: read the whole diff cold, then `wrapup` (🔴 only), then `reflect`.
10. PR — on the user's "ship" at 5b. `pr-review-gate.sh` blocks `gh pr create` (or `gh pr new`) until step 6's three reviews ran
    for this change. ASK before push, ASK again before opening the PR. Never commit on main/master/develop.
11. Wait — STOP until the user says the review is in.
12. Handle review — verify every finding against the code before acting; challenge wrong ones with evidence.
    After merge: `knowledge-capture` (if installed). On "close and clear": remove what the task created (dev sites,
    lanes via `lane done` + `lane rm`, worktrees, merged or fully pushed branches, scratch files); it never deletes unpushed or uncommitted work.
One task per session: a new plan gets a fresh session with a short handoff note.
A handoff ends with `relay-loop <note>` (on PATH from the plugin, or `~/.claude/bin` in a copy install): under `claude-relay` the next session starts by itself.

## 4. Skill map — one owner per job; everyone else defers or is called BY the owner
| Job | Owner | Defers |
|---|---|---|
| Plan | plan | (any other planning skill) |
| Build | (your TDD skill) | (other TDD/workflow skills); several PRs at once from one session: `lane` boss mode (a `builder` agent per lane; the boss re-runs each test and holds every stop) |
| Bug | (your debugging skill) | then the TDD skill for the regression test |
| Minimal change | ponytail (while building), ponytail-review (step 6) | `/simplify` after ponytail-review (step 6); other "simplify" skills |
| Find / trace | 2-4 `scout` agents, one angle each | — |
| Review | `/code-review` (step 6 loop); `pre-merge-review` (step 7) | second opinions only when asked |
| Someone else's PR | `post-pr-review` | `/code-review` as a first pass only, never `--comment` |
| Learn | `reflect` (automatic after a mistake or a review) | `meditate` only when asked |
| Wrap-up page (🔴, step 9) | `wrapup` | called by `step-back`, before `reflect` |
Add a row whenever two installed skills could both claim a job.
Installed as the `dev-os` plugin? The same skills and agents are named `dev-os:<name>` (e.g. `dev-os:plan-check`).

## 5. Rules
1. Root cause for bugs, not the symptom.
2. Failing test FIRST, seen red, then the fix. Never weaken, skip or delete a test to make it pass.
   Browser-visible change → also an E2E test against the running app.
3. Smallest change that works — the ponytail ladder (github.com/DietrichGebert/ponytail); stop at the first rung
   that holds: does it need to exist → already in this codebase (reuse it) → stdlib/framework → native platform →
   an installed dependency → one line → the minimum code. Understand the problem first.
   No new dependency, no unrequested abstraction, fewest files. Fix only what was asked; list anything else and ask.
4. No regressions: behaviour the task didn't ask to change must not change. Grep the callers.
5. Explain WHY in 3-6 plain lines with `file:line` and a concrete example, not "more robust".
6. Names say what they do to what (`addUsageToCoupon`, not `process`). If a name needs a comment, rename it.
7. Comments: none by default. Only when the reason is invisible; max 2 lines.
8. Graph first: when a code graph exists (graphify, code-review-graph MCP), query it for callers and impact
   before grep and file reads.
9. A bug or security claim counts only when reproduced by running it. No repro, no fix.
10. Never report a result you couldn't see.
11. Learn: a correction or a caught mistake → `reflect`. Prefer a check (a test, a grep, a hook) over a sentence;
    `lessons.md` holds only patterns found in review or after release.

## 6. Enforced (everything else is a request)
- `permissions.ask`: `git push` (also `git -C <dir> push`), `gh pr create` and `gh pr new` always prompt.
- Git `pre-commit` test gate (`bin/gate-install`, per repo): no commit while the tests fail.
- PostToolUse `scope-guard.sh`: warns on edits outside the active plan's `scope.txt`.
- PreToolUse(Bash) `pr-review-gate.sh`: blocks `gh pr create` and `gh pr new` until `ponytail-review` (if installed), `/simplify` and `/code-review` ran for this change.
- PreToolUse `lane-guard.sh`: blocks an edit to a file another active lane claims.
- Stop `stop-check.sh`: sends the agent back once for unplanned files, source with no test, a weakened test,
  or a report whose `Status:` line is missing or says COMPLETE beside a NOT_RUN check.
- Stop `learn.sh`: a logged mistake blocks once until `reflect` runs.
- Stop `ctx-handoff.sh`: offers a fresh session at ~80% context or when a second plan starts.
- SessionStart(compact) `compact.sh`: restates the active plan and next task.

## 7. Project facts
<!-- e.g. "In repo X: tests run with `npm test`, base branch is develop." -->

@lessons.md
