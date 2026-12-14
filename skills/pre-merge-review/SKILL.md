---
name: pre-merge-review
description: Deep review of YOUR branch before the PR (relay step 7) — review-lens agents sized by diff, one verifier per finding, one saved report. Light or full by diff size. Someone else's PR → post-pr-review.
---

# Pre-merge Review

Run at relay step 7, after the step 6 review loop; this reads the whole branch.

Two modes:
- **Full (default)** — every step below.
- **Light** — the Skeptic lens plus the Security line (step 2) and its verifier. Use it for a diff of
  300 or fewer non-test lines that is not a serious case (payment, auth, security, data loss), or any small diff
  where the full fan-out is overkill. A diff that touches auth, payment or validation always runs full: print
  `Mode: full (forced: auth/payment/validation)` and run it.

The live branch lines (`git diff`, `git log` against the base) run in the session's cwd. Started from a plan
folder that is not a git repo, they fail: run them by hand with `git -C <repo>`.

1. **Size the diff.** `git diff --stat <base>...HEAD`. Count changed lines, tests excluded.
2. **Spawn lenses in one message** (`review-lens` agent, read-only): Skeptic always; + Architect at 50+ lines;
   + Minimalist at 200+. **Security (both modes):** a diff touching auth, payments, data deletion or secrets → also a
   security lens: who can reach the changed code, untrusted input reaching a query, shell or page, secrets in logs or
   the diff. Its severity is provisional until proven by running the exploit: a security finding blocks the merge
   only once reproduced; disproven → Dismissed.
   Brief each with the plan's `proposal.md`, the base, and "What won't change".
3. **One verifier per finding** (`review-lens` agent as verifier). It starts from "false positive" and flips only with
   a reproduced failure or a full code path. Unverified findings never reach the report as facts.
4. **Sort:** Act on (verified, in scope) · Consider (verified, out of scope or a trade-off) · Dismissed (with why).
   An empty Act-on list is a valid result.
5. **Save** one report to the plan's `evidence/PRE-MERGE-REVIEW.md`: lenses run, each finding with `file:line`,
   scenario, verdict and fix. With no plan folder, save to `<repo-root>/.review/<branch-slug>.md`, where
   `<branch-slug>` is the branch name with each `/` turned into `--` (`detached` on a detached HEAD).

## Re-running
If a report already exists at the output path, every finding in it, open or cleared, is a prior.
1. Re-run the lenses. Match each new finding to a prior on `(file, line, headline)` (the line only when both have
   one); each prior matches at most once.
   - **Match:** keep its id, still open.
   - **Prior with no match now:** keep it, mark `[cleared]`.
   - **No prior:** add it, numbered after the highest id.
2. Archive the old report next to it as `PRE-MERGE-REVIEW-<short-sha>.md` (`<branch-slug>-<short-sha>.md` with no
   plan; `git rev-parse --short HEAD`), then write the new one.
3. End it with a Re-run history table: the earlier rows, plus one for this run with sha, time and counts (new, still
   open, reopened, cleared now, still cleared).

Act-on findings go back to build (relay step 8): failing test first, then `build-check` and the review loop (step 6): its own loop on the fix's diff, with the same 2-round cap; round files are numbered on from the last round.
