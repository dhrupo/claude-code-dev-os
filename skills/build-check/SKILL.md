---
name: build-check
description: Use after building a slice and before the step 6 review loop (the 5b hand test runs after step 9). Gates the CODE against the plan and saves proof to the plan's evidence folder.
---

# Build Check

Run the real commands. Never report a result you couldn't see.

1. **Tests green.** This is the one covering run: each changed file's own tests plus its callers' tests, and any spec the
   plan's "What won't change" names as a guard. The rule: changed tests run twice; never the whole suite. The new test was seen
   failing before the fix. Step 6 and step 9 re-run only the tests that cover the files they changed; step 9 cites this run.
   A changed literal (class name, copy text, key) → grep the repo's tests for the OLD literal first: tests that read
   source text pin it, and an E2E-only slice misses that until step 9.
   Repo-wide sweep tests (they walk every file, route or hook: i18n extractors, import rules) run once, here, by name.
   Find them in the repo's own test list and by grepping the tests for directory walks; list what you found in `evidence/`.
1b. **Test quality.** For this slice's tests:
   - **A "must not contain" check is never red on its own.** It passes on correct text. Prove each new one with a
     mutant: add the forbidden text, see red, revert. A literal `\n` in `grep -F` never matches one-line input.
   - **Counts and empty values compare exactly.** A substring match passes 10 for 1, and an empty `URL=` inside
     `URL=x`: wrap both sides (`"[$n]"` vs `"[1]"`) or use an equality assert.
   - **A check passes on its own error text.** `grep "real" <(cat f 2>&1)` passes when `f` is missing, because the
     error prints the path. Read with `2>/dev/null` and compare exactly.
   - **Fakes must answer by their inputs.** A fake that returns the same data for any keyword, filter or id hides
     key-mixing and empty-result bugs. Make it vary with each input, and add one test per input.
   - **A surviving mutant** is one of three: the test input is too easy (harden it), the guard is redundant (delete the
     guard), or the mutant is equivalent (write why in `evidence/`). Run each mutant against only the test it targets.
     A mutation counts only if it really ran broken: see the red line at the assertion the fix targets.
   - **A removed or moved guard or early return** makes every check below it reachable for the case it skipped, and skips
     any shared tail (refresh, save, cleanup) the old path ran. One test row per later check and per tail statement.
   - **Heuristic code** (parsers, classifiers): every input a review or real data breaks goes into ONE table-driven
     corpus with its cautious answer; each later fix keeps the whole corpus green.
   - **Each new timer, lock, cache, retry or two-event flag** gets a failure-mode test (expiry mid-operation,
     contention, the second event never arrives). Cache keys carry every input that changes the answer; one test
     changes each input alone.
   - **A "kept unchanged" assert on a fresh fixture** (`after` equals `before`) cannot fail when the regression resets
     to defaults and the fixture already holds defaults. Check: seed a non-default value first, assert the seed landed,
     and see red from a mutant that writes the defaults.
   - **A new focusable control on a shared screen** changes Tab order for every spec that walks that screen by keyboard,
     even specs that never touch the changed logic. Check: `grep -rlE "press\(.*[^A-Za-z]([A-Za-z]+\+)*Tab[^A-Za-z]" "<e2e dir>"`;
     add each hit that visits the screen to the covering run.
   - **Fixtures shaped like the real repo.** A toy fixture hides real bugs: run a tool once on a real repo and open
     what it built before calling it green.
1c. **Missing-case walk.** Once per diff, before the final run, for each input or state the diff touches: case and
   spelling variants, long or non-Latin or right-to-left text, an empty list, a first page with nothing usable and
   more pages after it, deleted or stale items, the same data reached another way,
   an item mid-workflow with no value yet (queued, pending) at each keep rule before a delete or cleanup,
   for each path that feeds it. Each case gets a test or an
   `n/a: <why>` line in `evidence/missing-cases.md`. A case that looks unreachable gets a trace of its input first.
2. **E2E green (browser-visible changes).** The E2E test ran against the real running app and passed, and was seen red
   before the fix. A new test that is green before the fix: open its screenshot and check the fixture can reproduce at all.
   Before the run, confirm the build is fresh (grep the built file for the changed line) and the app responds.
   The assertions show the trigger AND the end state, and check side effects, not just pixels. Save the output and a
   screenshot. A path you can't reach: name it and why in `evidence/skips.md`, then cover the closest real path.
   Before/after screenshots only when a picture shows the change; a backend fix with the same screen gets none.
   Removed markup: for each element or class the diff deletes, `grep -rnF` the test dirs. Removed symbol: the same for each
   function, hook name or property it deletes, and each symbol whose only caller went with it. Every hit is fixed in
   this change. Keep a "gone" check as the removal's guard, and prove it red on the base code.
   A run of named spec files counts only when every named file shows up in the result: a project's test match rules
   can drop files silently and the run still exits 0.
3. **Lint + types.** Linter and type checker pass where the project has them.
4. **Diff is scoped.** `git diff --name-only` touches only files in `scope.txt` (🟡: the chat plan). An unplanned file
   is stop-and-ask, not a quiet add. Debug leftovers: `git diff <base> | grep -nE '^\+.*(console\.(log|debug)|debugger\b|\.only\()'`;
   each hit is removed or named. The user widened the scope mid-build: update the plan's "What won't change" in that
   same turn. A review fix stays inside code already written; a new feature asked for mid-review is its own slice.
   Plan promises kept: every proof the plan names ("3 runs of base vs branch", a saved file) exists in `evidence/` at
   that count, and every `Claude decides` line that promises something visible is in the code.
5. **Names, clean code, comments.** List each new top-level name in the diff and check it says what it does to what
   (`army()` fails). For each function the slice adds or changes: over 40 lines, nested deeper than 3, more than 4
   parameters, a boolean argument that switches behaviour, a bare meaningful number or string, or one that both
   reads data and renders output each blocks, unless a one-line reason sits in `evidence/`. Each new comment says a
   why the code can't, and every code it credits was opened and confirmed. When a change narrows a condition,
   re-read the comments on the unchanged lines next to it. A review finding about comment wording: delete the
   comment if it restates the code; do not reword it.
6. **No code review here.** The relay step 6 loop runs it once per change.
7. **Evidence saved.** Before the final run, fetch the PR base; if it moved, rebase onto it first, or every saved proof
   describes a tree the PR will not have. Test output and screenshots go to the plan's `evidence/` (🟡: in chat).
   Save each run as `{ <cmd>; echo "exit=$?"; } > <file> 2>&1` with no pipe: a pipe returns the last stage's status,
   so a red suite reads green. Name run files with a proof word (`test`, `run`, `e2e`, `spec`, `result`).
   Any code edit after the last saved run, even a comment, makes that proof stale: re-run the tests that cover it.
   A green counts only if the tool's own result line is in the output (`N passed` with N > 0). An A/B comparison
   needs both sides to run the same command with N > 0 tests.
8. **Lessons walked.** Read `lessons.md` and run each line's **Check** that applies to this diff; one line per
   applicable lesson in `evidence/lessons.md`: lesson → how it was checked → result. A failing check is a red check.
8b. **Mechanical greps.** Run the repo's own grep checks and any grep a lesson was demoted to (see `meditate`) on the
   diff's added lines (`git diff -U0 <base>`); each hit is fixed or explained in `evidence/lessons.md`. Ones that
   apply everywhere: an always-true assertion in a test (`|| true`); a hardcoded absolute path in code or tests; a
   fixed password, token or key in a seed, fixture or test; `await` or `.then(` that writes state with no
   latest-request guard; a new exported function with no non-test caller; an early return that makes a later check dead.
9. **UI gates (UI changes only).** An accessibility audit and a design-quality pass run; HIGH findings block;
   MEDIUM/LOW are documented. With a design target, screenshot the built screen into `evidence/` and compare side
   by side: layout differences block, colour and copy differences are noted.

**Gotcha:** parsers and extractors run once over a copy of the REAL data before review; save a summary to `evidence/`.
**Gotcha:** tests run the code the way production runs it. A transpiling runner can pass code the real runtime
rejects: boot the real entrypoint once and hit one route.
**Gotcha:** gate every commit on the test command's own exit code, never on a `| tail` or `| grep` stage.
**Gotcha:** a long background run is not a stop. Meanwhile do work that edits no tested file (evidence pages, PR body
draft, cold diff read), then end the turn naming the run still going.
**Gotcha:** a change that widens which rows a LIMITed query returns (more statuses, types or tags) while a per-row
filter runs after the query lets new rows the filter rejects take the limited slots, and so does a batch cap on a
filter-then-fill loop. Check: `limit=1`, a newer row the filter rejects, an older row it keeps: the kept row shows on
base and branch, also behind (cap + 1) rejected rows.

## Output
One line per check, kid-simple, each marked PASS / FAIL / NOT_RUN / BLOCKED / N/A, then one line
`Status: COMPLETE / BLOCKED / FAILED / NEEDS_HUMAN_REVIEW` (pick one). COMPLETE never sits beside a NOT_RUN.
Say "tested X of Y" and list them, never "all tested". All green → next slice; after the last slice, the step 6 review
loop; the hand test (5b) runs after step 9 with the PR preview, and for a step 8 fix only if the user can see it.
Any red → back to build.
