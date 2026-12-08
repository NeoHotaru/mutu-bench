# BB3 build log (babel #18369 → PR #18371, #18355 → PR #18490, #18512 → PR #18527)

**Result: built, `bash harness/task-check.sh BB3` → TASK-CHECK PASSED** (2026-12-08). Details in
tasks/BB3/VALIDATION.md.

Earlier note (previous builder, kept): BB3 was not started in the first wave (BB5, BS8 and BB6 filled the quota).

- Base `2060a762d3cfcc8f436ea464643e2246514c0fd9` (parent of `790d5194` = #18371). Code parts of all three
  fixes apply cleanly, alone and stacked. All three bugs reproduce on the base build with the issues' inputs.
- Image `mutu-bench/task-bb3`, 0.95 GB, build ≈ 4 min: depth-1 fetch of the base + work-tree checkout (a
  blobless clone + checkout died on a network drop after 12 min; switched), 0 upstream-tracked files ignored,
  yarn 4.17.0 `install --immutable` (retries added after a yarn crash on a network hiccup), yarn cache kept for
  offline `yarn install`, `make build`.
- Statement: the previous builder's two notes were right. #18369's second snippet: native logs `1`, Babel logs `2`
  (measured; the PR's exec test asserts `[1, 2]`; the fixer said so in the thread), so the issue's "should log 0
  but they log 1" was replaced by the correct values. #18512's "Possible solution" section removed, plus links,
  PR/issue numbers, versions and npm steps (all listed in VALIDATION.md).
- Hidden: exec fixtures only (output.js fixtures are exact output). 11 hidden (8 + 1 + 2), 4 guards that already
  pass on the base. Dropped `loop.skip-bundled.js` (imports the fix's new helper) and the exponentiation
  default-parameter exec fixture (fails on the base but is plain JS in a default parameter, not the reported
  TS-wrapper bug).
- Grading: whole jest suite (~38k tests, ~100 s) with `OVERWRITE=true` so exact-output expectations are rewritten,
  not compared; regression = any of 37,851 base-passing tests failing, except 8 babel-cli `--watch` tests (one
  flaked in 1 of 3 base runs).
- Pitfalls found: the upstream yarn.lock hunk applies to the wrong lockfile entry at this base (ambiguous context,
  43-line offset); reference.patch uses the lock diff `yarn install` produces instead. `CI=true` makes `yarn
  install` immutable, so the grader passes `--no-immutable`. Jest titles with line breaks, trailing spaces and lone
  surrogates needed normalised ids.
- Reference graded: 2 task-check runs (×2 each) + 6 extra. One extra run with the first grader hit 7 flaky
  babel-cli spawn tests (`regression: true`); the grader now re-runs files with failures once (2 workers) and
  counts only tests failing twice; final grader: task-check ×2 + 3 extra, all solved. A deliberately broken
  patch is still flagged.
