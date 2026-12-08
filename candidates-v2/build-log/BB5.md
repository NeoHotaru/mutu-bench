# BB5 build log (rollup #6642 → PR #6645, #6650 → PR #6651)

**Result: built, `bash harness/task-check.sh BB5` → TASK-CHECK PASSED** (2026-12-08).

- Base `6be8a51a08d34efdd15d3222de3de050c35ac95f` (parent of `8b1d2b3a` = #6645). `git apply --check` of
  both PR diffs on the base: clean alone and stacked.
- Image `mutu-bench/task-bb5`, 2.01 GB, build ≈ 12.5 min: npm ci from the repo lockfile, Rust
  nightly-2025-07-25 + wasm32 + cmake (first build failed without cmake: the native parser's mimalloc
  crate needs it), native (debug + release) and wasm parsers and dist/ pre-built, every npm build script
  offline.
- Full mocha suite with all PR tests copied in, base vs reference, to classify: 41 PR samples fail on
  the base; most belong to behaviour the issues do not report (CommonJS/AMD var exports, catch
  parameters, var declarations outside for-of/for-in heads, namespace member *assignments*,
  `delete obj?.prop` tree-shaking). Kept 7 function samples (4 delete-on-namespace, trimmed to delete
  cases; 3 system-format destructuring / for-of / for-in), dropped the rest and the form (exact output)
  samples. Details in tasks/BB5/VALIDATION.md.
- One sentence added to the statement for `var` loop heads (needed by `system-export-var-for-loops`).
- Pitfalls found: form tests pick a random format for "from the cache" (titles normalised in the
  evaluator); `NO_COLOR` in the grader broke 5 cli tests (unset now); leak marker `isDeleteTarget`
  also occurs in TypeScript (replaced by the full line).
- The first task-check run was killed after a leak-scan false positive and its leftover process wrote
  into validation.log; the task-check was re-run from scratch for a clean log (see VALIDATION.md).
- Reference graded: task-check ×2 (twice) + 1 extra, all solved.
