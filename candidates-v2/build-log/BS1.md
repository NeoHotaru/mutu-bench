# BS1 build log (nushell #19051 → PR #19052)

**Result: built, TASK-CHECK PASSED (2026-12-08, second builder).** Image `mutu-bench/task-bs1`: 4.59 GB content
(task-check's number), 18.8 GB disk usage; build 30.5 min. Details in `tasks/BS1/VALIDATION.md`.

## History

The first builder wrote the Dockerfile, reference patch, hidden test lists, grader, evaluator, leak scan and the
statement, then Docker went down on 2026-12-08 ~20:57 when drive F: filled up (its full-debug image reached
34 GB on disk; the last build died while exporting layers). Its notes, kept in short: base `394a9ec8`, Rust
1.96.1; per-package `cargo test -p X` recompiles dependencies, so the grader uses exactly the warm-up command;
21 of the fix's new tests fail on the base (hidden), 6 pass (guards).

## What the second builder did

- Image made lean: `ENV CARGO_PROFILE_DEV_DEBUG=0` before the build (and so for the agents and the grader).
  Result 4.59 GB content / 18.8 GB disk (`target/` 9.0 GB unpacked, of which 4.0 GB incremental caches, kept so
  agent rebuilds and grades stay fast; dropping them would save ~4 GB unpacked). The planned `du` diagnostic line
  in the Dockerfile was not applied (no effect on the image); sizes were measured in a container instead.
- `evaluate.js`: added a builder-only switch `EVAL_DUMP_PASSED=<file>` that writes the passing test ids (used to
  make `base_pass.txt`; inert during normal grading).
- Three base grades → identical pass lists, 6841 tests → `hidden/base_pass.txt`; `excluded.txt` stays empty.
- Reference grade: solved 21/21, no regression, ~9 min → `curveStepMin` 5, `gradeTimeoutMin` 60.
- `publicTest` = the grader's cargo command filtered to `try_` (no recompilation on the warm image; 71 s).
- Recency re-checked: PR #19052 opened 2026-09-19, no other PR/patch for #19051.
- task-check: PASSED (base 0/21; reference 21/21 twice; leak scan clean). 3 of 3 reference grades pass.
