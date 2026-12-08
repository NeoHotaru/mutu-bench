# BS8 build log (ripgrep #3593 → PR #3602)

**Result: built, `bash harness/task-check.sh BS8` → TASK-CHECK PASSED** (2026-12-08).

- Base `16f9b2e64a42c43a469f72260226a6c65a4c88b9` = parent of the rebase-merged fix `991405e8`
  (verified: `git log -1 --format=%P 991405e8`).
- Image `mutu-bench/task-bs8`, 1.46 GB, Rust 1.99.0, offline, workspace pre-built with and without pcre2.
- Hidden: integration `regression::r3593` + the PR's two `glue.rs` unit tests moved to their own
  `cfg(test)` module (byte-count line not compared, see tasks/BS8/VALIDATION.md). All 3 fail on the
  base (outputs `1:a 2:b 3:foo 4:c 5:foo 6:d` and `1:a 2:NEEDLE 3:b 4:c 5:d`), pass with the reference.
- Regression: `cargo test --workspace --features pcre2`, 1245 tests, green on base and reference.
- Reference graded 4 times (task-check ×2 + 2 extra): always solved.
- Statement: issue text minus "Cause", "Suggested fix", links and the master commit hash.
