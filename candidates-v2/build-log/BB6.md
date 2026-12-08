# BB6 build log (arrow-rs #11598 → PR #11771, #11834 → PR #11925)

**Result: built, `bash harness/task-check.sh BB6` → TASK-CHECK PASSED** (2026-12-08).

- Base `9532701801cf2aada8b1450170c691192ff92bc7` (parent of `14c2fef3` = #11925); #11771's diff
  (`3f109cdf..76d0ac0b`) applies cleanly on it, alone and stacked.
- Image `mutu-bench/task-bb6`, 1.87 GB, Rust 1.99.1 (rust-toolchain.toml), tracked Cargo.lock, offline,
  build ≈ 8 min.
- Inline-test problem solved by moving the hidden tests into `cfg(test)` modules appended to each
  crate's lib.rs at grading (the candidate's sources are never replaced).
- #11771's tests mostly pin down a decoding policy for null Union rows (first nullable field, run-end
  capacity fallback, dictionary children) that the issue does not specify: 4 tests dropped, 3 kept with
  their decode-policy assertions removed, 1 reduced to its ordering check (its decoding part cannot run
  on the base: unions with dictionary children fail to decode there, a separate bug). A maintainer note
  on decoding null rows was added to the statement. #11925's 2 tests kept unchanged.
- The two existing tests the PR updated (`test_sparse/dense_union_with_nulls`) are excluded in their
  base form and run in their updated form as guards.
- Reference graded 5 times (task-check ×2 + 3 extra), always solved. Details in tasks/BB6/VALIDATION.md.
