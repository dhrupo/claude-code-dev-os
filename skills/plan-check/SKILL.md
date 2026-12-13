---
name: plan-check
description: Use right after the plan is written and before any code. Gates the PLAN, not the code. If a check fails, fix the plan. When every check passes it is the one stop before the build.
---

# Plan Check

1. **Tests named.** The plan names the exact failing test(s) to write first. No named test = fail.
   - Each browser-visible slice names its own E2E test red first; one "E2E slice" at the end fails (E2E written after
     the code was never seen red). A shared change the client renders is browser-visible: grep the E2E specs that drive it.
   - Count branches: a rule with N conditions needs N named tests, plus what happens after a cap or stop. A changed
     boolean condition names the test that goes red when each operand is dropped, per operand (`a || (b && !c)` = 3 tests).
   - Each named test's starting state must be reachable under the rules: name the guard or fixture that produces it,
     or drop the test. A state the rules forbid is a dead branch, not a test.
   - An edge the plan accepts ("keep it as is", a known limit) still names a test of what each consumer does on it.
     An edge that loses records is not acceptable as a note: plan the complete read or a visible incomplete state.
2. **Must-not-change listed.** "What won't change" names the behaviour at risk and how the diff avoids it. Grep the
   callers if unsure.
   - A plan that reverses an earlier decision also greps the tests for the old behaviour (removed names, old literals)
     and lists each test it will rewrite; a test found mid-build that pins the old decision is a plan miss.
   - A plan that switches a reader from live state to a stored copy (memory, cache, snapshot) lists every way the live
     fact changes and names a test that drives the real event and shows the copy follows.
   - A plan that narrows or removes a guard names the bad state it stopped (`git log -S` the guard, read its commit)
     and the test of who recovers.
   - A plan that removes a function or prop puts every caller in `scope.txt`.
3. **Smallest change.** No new dependency, no new public API, no new class for a bug fix, fewest files. A plan that
   grants something (a proof, an approval, a pass) by parsing another tool's free-form output fails: use an explicit
   signal, and let parsing only refuse. Size it too: estimate the non-test lines and count the topics; over ~300 or
   more than one topic means `tasks.md` groups its slices under `## PR n: <topic>` now, not at PR time.
4. **No open questions.** Every question from grilling is answered or explicitly deferred in writing. A
   `Claude decides: <point>` line counts as an answer, but never for a new product's place or name. If one remains,
   STOP and ask. Every spec-vs-code mismatch has a decision.
5. **Claims checked.** Every claim about the code or another repo (a file exists, a path is ignored, a number) was
   checked with a command; the output is in `evidence/`.
   - A fix that relies on how a dependency behaves is checked in that dependency's released code at its oldest supported
     and newest version, never only the local checkout, which may hold unreleased changes.
   - A plan that reads a stored flag or field finds the version that added it: rows saved before it and companions
     older than it each need a decision and a test.
   - A number the plan derives from a formula is recomputed from it; a layout decision on a shared surface is checked
     with real sizes at the smallest and largest counts.
5b. **State table for re-run rules.** A plan with a re-run, merge or match rule (prior results vs new ones) writes its
   full state table first: each prior state × each new outcome, plus first run, ties and a missing key. Each cell
   names its test. Without the table, the review loop finds one cell per round.
5c. **Writes per role.** A planned action a lower-privileged user may take names where its write lands and who it
   affects; a shared write needs the gate of everyone it affects.
6. **Diagram matches tasks.** Each node of the "after" half of the diagram maps to a task in `tasks.md`. A plan with
   3 or more parts or a changed flow and no diagram: add one. A diagram on a smaller plan: cut it.
7. **Lessons applied.** Read `lessons.md`; any lesson that fits this change appears in the plan's tests or "What won't change".

## Output
One line per check, pass/fail, kid-simple. If every check passes, say so, send the plan and the repro link, then ask
"Build it?" and wait. This is the one stop before the build (repro, plan and check together): approval starts it.
If any check fails, say which, fix the plan, and re-run this check.
