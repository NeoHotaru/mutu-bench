# BS8 validation: ripgrep issue #3593

Validated 2026-12-08. `bash harness/task-check.sh BS8` → **TASK-CHECK PASSED** (log: `validation.log`).

```
ok    LF line endings
ok    image builds (mutu-bench/task-bs8)
image size: 1.46 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":3,"regression":false,"detail":"hidden 0/3 (fail: r3593 regression_3593_invert_max_count_after_context regression_3593_invert_max_count_after_context_chunks)"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":3,"total":3,"regression":false,"detail":"hidden 3/3"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":3,"total":3,"regression":false,"detail":"hidden 3/3"}
ok    reference passes (run 2)
publicTest on base: exit 0 in 16 s
TASK-CHECK PASSED
```

Two more reference gradings with `harness/grade-patch.sh BS8 tasks/BS8/reference.patch`: both
`{"solved":true,"passed":3,"total":3,"regression":false}` (4 of 4 in total, deterministic tests).

## Source, licence and base

- Issue: https://github.com/BurntSushi/ripgrep/issues/3593 (opened 2026-11-05 by an outside reporter).
- Fix: PR #3602 by another contributor, rebase-merged 2026-11-20 as one commit `991405e8`
  (3 files: `crates/searcher/src/searcher/core.rs` code, `glue.rs` unit tests, `tests/regression.rs`).
- Base: `16f9b2e64a42c43a469f72260226a6c65a4c88b9`, the parent of `991405e8` (master, ripgrep 15.2.0,
  grep-searcher 0.1.17). Licence: MIT / Unlicense (dual).
- Exported with `git archive` in a builder stage, then `git init` + one `base` commit (fixed date).
- `reference.patch` = `git diff 16f9b2e6 991405e8 -- crates/searcher/src/searcher/core.rs`
  (1 file, +25/−34; the only non-test file of the fix).

## Image

- `FROM mutu-bench/agent`; rustup-init 1.28.2 (sha256-checked) installs Rust **1.99.0** (stable at the
  fix date; no toolchain file, MSRV 1.96) with rustfmt and clippy. `CARGO_HOME=/opt/cargo`,
  `RUSTUP_HOME=/opt/rustup`, owned by `agent`.
- `cargo fetch --locked`, then `CARGO_NET_OFFLINE=true`. Pre-built: `cargo build --workspace`,
  `cargo test --workspace --no-run`, and the same with `--features pcre2` (upstream CI tests with PCRE2).
- Size 1.46 GB content (`target/` 1.4 GB, rustup 617 MB, cargo 99 MB). Build ≈ 2.5 min with the
  rustup layer cached (shared with B16), ≈ 4 min cold.
- Offline: every grading run uses `--network none` (task-check) and builds/tests without fetching.

## Prompt (`prompt.md`)

The issue text under a one-line framing and a sentence that hidden regression tests and the existing
tests check the work. Removed (verbatim headings / content):

- The whole `### Cause` section (names `src/searcher/core.rs`, `Core::shortest_match`,
  `find_by_line_fast`, `has_exceeded_match_limit()`, `match_by_line_slow`, `sink_matched`,
  `after_context_left`, `match_by_line_fast_invert`, `match_by_line_fast`, `after_context_by_line`,
  and explains both faulty conditions plus a third sink-`false` problem).
- The whole `### Suggested fix` section ("When the limit is exceeded, decide match or context with the
  real matcher (`is_match`, ...) ... And stop on a sink's `false` in the fast path ...").
- The commit hash in "The code is the same on master (91f5d22)" → "The code is the same on master".
- In "Why it matters": the trg link and the pointer into trg's sources (`MaxCount` in `src/search.rs`);
  reworded to "A tool that uses grep-searcher on decompressed streams ... works around the problem in
  its own sink for this flag combination."
- The issue template checkbox line and the issue comments (one by the fixer naming `core.rs`).

Kept: the `--debug` output (it names flag-parsing files only, natural symptom output), both
reproductions and both expected outputs. Nothing added: the expected outputs in the issue are exactly
what the hidden tests check.

## Hidden tests and grading

Three hidden tests, all fail on the base and pass with the reference:

1. `tests/regression.rs` at the fix (= base file + `rgtest!(r3593, ...)`): `rg -n -v -m 2 -A 1 '\Afoo'`
   on the issue's file must print exactly `1:a\n2:b\n3-foo\n` (the issue's expected output). With
   `--features pcre2` the macro runs it with both regex engines.
2. + 3. The PR's two unit tests from `glue.rs`'s `mod tests` (`regression_3593_invert_max_count_after_context`:
   slow path via `\Afoo` without a line terminator, and fast path with one; `..._chunks`: a reader that
   delivers `a\n` then `NEEDLE\nb\nc\nd\n`, i.e. the issue's pipe case). Moved into
   `hidden/hidden_3593.rs`, copied to `crates/searcher/src/hidden_3593.rs` and registered by appending
   `#[cfg(test)] mod hidden_3593;` to `crates/searcher/src/lib.rs` at grading, so the candidate's
   `glue.rs` is never replaced. **One change**: the KitchenSink output is compared without its trailing
   `byte count:N` line. Upstream asserts 8 / 16 / 9 bytes; its own comment says the paths "stop at
   different positions, so their byte counts differ", i.e. how far the searcher reads after it stopped
   reporting is an implementation detail a different correct fix may not match. The printed lines
   (line numbers, offsets, match vs context markers) are compared exactly.

`grade.sh`:
1. Removes and restores every `tests/` directory of the base (root and crates) and every `.cargo/`
   directory, copies `tests/regression.rs` and `hidden_3593.rs` in, appends the module line.
2. `cargo test --features pcre2 --test integration -- --exact regression::r3593` and
   `cargo test -p grep-searcher --lib -- hidden_3593::`.
3. Regression: `cargo test --no-fail-fast --workspace --features pcre2` skipping the hidden tests
   (1245 tests incl. doctests, all pass on the base and with the reference). Any failure or build
   error → `regression: true`.
- Grading time ≈ 40 s per run (recompiling grep-searcher and dependents).

## publicTest

`cd /work && cargo test -p grep-searcher && cargo test --test integration regression::` (the searcher
crate's unit tests and the integration regression tests; 16 s on the warm base). It does not detect the
bug (no existing test combines `-v`, `-m` and `-A`).

## Leak scan (`hidden/leakcheck.sh`)

- Greps the image (except /proc, /sys, /dev, /grade, `target/`, rustup) for distinctive fix/test lines:
  `regression_3593`, `rgtest!(r3593`, `hidden_3593`, `let exhausted = self.has_exceeded_match_limit()`,
  the fix's new comments, the commit/PR titles. None exists in the base.
- Cargo registry and git cache: any published ripgrep workspace crate (`grep-*`, `globset`, `ignore`,
  `ripgrep`) is a leak (the workspace uses path dependencies; none is present).
- Any other copy of `searcher/src/searcher/core.rs` outside `/work`.
- Clean image: `leakcheck BS8: clean`.

## Residual hints

- `CHANGELOG.md` has no entry for the bug. The doc comments in `core.rs` are the base's.
- The issue's description of the two triggers (slow line-by-line path, limit at a buffer end) points at
  the searcher's core loops; that is symptom-level and natural.

## Doubts

- The fix itself is small (1 file, ~60 changed lines); the difficulty comes from locating two
  interacting paths (slow path and fast path across buffers). The candidate file rated it a single
  issue with "two trigger paths"; it may be screened out as too easy.
- The third problem the issue's Cause section mentions (a sink's `false` in the fast path leads to a
  second call) is fixed by the reference but not tested by any hidden test; removing the Cause section
  removes that mention, so no arm is asked to fix it.
