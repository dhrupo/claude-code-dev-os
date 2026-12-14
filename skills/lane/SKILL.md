---
name: lane
description: 'Several tasks in one repo at once, each in its own lane (git worktree + frozen base; other lanes'' claimed files blocked). Use for "work on these in parallel", boss mode (one session, a builder agent per lane, one PR each), or a [parallel] slice.'
---

# Lane: one task, one worktree

Command: `lane` (on PATH from the plugin; copy install: `~/.claude/bin/lane`). Run it with no arguments for usage. Lanes live in `$DEV_OS_LANES` (default `~/.dev-os/lanes`), one folder per lane: `<id>/<repo>` is the worktree, `<id>/base/<repo>` is the frozen base.

## When
- Two or more tasks in the same repo at the same time, in separate windows or as agents in one window.
- A `[parallel]` slice from the plan's `tasks.md`. A slice with its own PR gets its own lane; slices of one PR share a lane.
- A before-vs-now check: run the "before" in the frozen base, the "now" in the worktree.

## Flow
1. `lane new <id> <repo> [--base <ref>] [--branch <name>]` makes the worktree on branch `lane/<id>` and a detached base worktree at the start commit. Show the printed paths to the user as they are.
2. Work from inside the worktree. Write the plan's `scope.txt` and activate its pointer there (the plan skill does this): that scope is the lane's **claim**.
3. Never edit the frozen base. The guard blocks it.
4. When the PR is open, keep the lane active until the PR merges or the user says "close and clear": review fixes touch the same files, so the claim must hold.
5. `lane done <id>` frees the claim (the guard ignores done lanes). `lane rm <id>` deletes both worktrees and the branch. It refuses uncommitted changes (tracked or untracked) and a branch that is neither merged nor fully pushed. After a squash merge (the PR shows merged, the remote branch is gone), use `lane rm <id> --force`; it still refuses uncommitted changes.
6. `lane list` shows every lane, its status, branch and claim.

## Boss mode: several PRs from one session
The user names 2 or more tasks in one session. You are the boss: you plan, check and talk to the user. `builder` agents do the code, one per lane. Only the boss asks the user anything.

| Stage | Owner | Waits on |
|---|---|---|
| 1. Grill round, one question at a time | boss | the user's answers |
| 2. `lane new` per task | boss | — |
| 3. One plan folder and `scope.txt` per task (one path per line), pointer activated inside the worktree, plan check each, all shown together, then "Build it?" | boss, then the user | one approval starts the build |
| 4. Build | builders | the envelope; all at once |
| 5. Re-run each builder's test, climb the ladder on a fail | boss | each builder's report |
| 6. Build check, then the review loop per lane; every fix goes to a builder | boss and builders | a green re-run |
| 7. Hand-test list: one runbook and PR preview per PR, in one message | boss, then the user | the user's "ship" per PR |
| 8. Per PR: the push and PR prompts, back to back | boss, then the user | the "ship" |

Two tasks whose scopes overlap share one lane, or run one after the other.

**Start the builders in ONE message** (one Agent call each, `subagent_type: "builder"`) so they run at the same time. Each brief is the envelope and nothing else from this chat:
- the goal in one sentence, and the lane worktree path (absolute);
- the files it may change (the lane's `scope.txt` lines) and the rules that must hold (the plan's "what won't change");
- the test command that proves the goal, run from the lane path;
- one line: "The boss saves every run in `evidence/`; don't write there or ask about it".

**On each report**, the boss re-runs the test command itself in that lane. A builder's "pass" is a claim, not proof. Save the re-run in the plan's `evidence/`, then run the stop check on the lane repo: it is the run that catches a Bash edit (`sed -i`, `rm`), which no hook sees. Send the same builder (SendMessage) only the problems you have not already ruled on. An accepted unplanned file goes into `scope.txt`. Status `blocked` or an open question goes to the user; never guess it away.

**The ladder** (a re-run fails, or the status is `partial` or `failed`):
1. A new builder with the same brief, `effort: "high"`, and the failing output added at the end.
2. Then the same brief with `model: "opus"` and `effort: "high"`.
3. Then stop. Tell the user what each try did and the last failing lines. No 4th try.

**The boss never edits lane files**, review fixes included. Send every fix to a builder. Keep the boss's own working folder outside the lanes; every lane command and review brief names the lane path. Before each step 6 review and before opening a lane's PR, the boss runs `cd <lane path>` in Bash: the PR gate counts reviews by the repo and branch of the session folder. A `cd` outside the session's working folders does not last, so first run `/add-dir <lanes root>` (`~/.dev-os/lanes` by default).

## Rules the guard enforces (`hooks/lane-guard.sh`)
- An edit to a file another active lane claims is **blocked**, from any lane or from the main checkout. Stop and hand it over, or wait for `lane done`.
- An edit inside a lane's frozen base is blocked.
- The guard sees only Edit/Write/MultiEdit/NotebookEdit. Change lane files with those, never a Bash heredoc, `sed -i` or script: they skip the guard.
