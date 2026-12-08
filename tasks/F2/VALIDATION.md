# F2 validation: BurntSushi/ripgrep PR #3462 (`--in` / `--in0`)

Validated 2026-12-08. `bash harness/task-check.sh F2` → **TASK-CHECK PASSED** (log: `validation.log`).

```
ok    LF line endings
ok    image builds (mutu-bench/task-f2)
image size: 1.38 GB
note: ignored, untracked paths in /work (make sure none is tracked upstream): target/
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":6,"regression":false,"detail":"hidden 0/6 passed; regressions 0/1233"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":6,"total":6,"regression":false,"detail":"hidden 6/6 passed; regressions 0/1233"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":6,"total":6,"regression":false,"detail":"hidden 6/6 passed; regressions 0/1233"}
ok    reference passes (run 2)
publicTest on base: exit 0 in 4 s
TASK-CHECK PASSED
```

Reference graded 3 more times with `harness/grade-patch.sh`: identical `solved: true`, 6/6, 0/1233 each time.
`target/` is the warm debug build (build output, ignored upstream too).

## Source and base

- PR: https://github.com/BurntSushi/ripgrep/pull/3462 by ltrzesniewski, opened 2026-07-05, merged 2026-11-22 as squash
  `f831189d` by BurntSushi; reviews by BurntSushi and okdana (1 "changes requested", 18 inline comments). Linked
  issues #3459 (the author, 2026-07-01) and #273 (2016). Licence MIT/Unlicense.
- **Base = `5302ffaeb2d8b582603f5c88bf352d4c631cf684`**, the PR's base and the squash commit's parent (PR head
  `26424424` = one commit on it; `git diff 26424424 f831189d` is empty).
- `reference.patch` = `git diff 5302ffae f831189d -- crates/ ci/`: 6 files, +434/-30
  (`crates/core/flags/{defs,hiargs,lowargs,parse}.rs`, `crates/core/flags/complete/rg.zsh`, `ci/test-complete`).
  It includes the PR's inline unit test `test_in_in0` in `defs.rs` (part of that source file).
- Level 2 (PLAN.md): non-test code ≈ 254 changed lines once the inline unit test (≈ 198 lines) is counted as test.
- `/work` = work-tree checkout of the base, one `base` commit (bench, 2026-01-01); no upstream file matches
  `.gitignore` (checked in the Dockerfile).
- Contamination: the PR was created after the knowledge cutoff; the candidate file found no earlier PR for the
  feature. The linked 2016 issue #273 is a feature request without code.

## Image (`mutu-bench/task-f2`)

- Rust **1.100.0** (stable when the PR was merged; workspace `rust-version` 1.96) via rustup 1.28.2 (sha256-pinned
  installer), profile minimal + rustfmt + clippy, `RUSTUP_HOME=/opt/rustup`, `CARGO_HOME=/opt/cargo`.
- `cargo fetch --locked` with network at build time (registry 76 MB), then `CARGO_NET_OFFLINE=true`.
- Warm `/work/target`: `cargo build --workspace` and `cargo test --workspace --no-run` (benches need nightly and are
  not built). Cargo.lock and the work tree stay unmodified (checked).
- On the base, `cargo test --workspace` passes offline.
- Size: 1.38 GB content (rustup 624 MB, cargo registry 76 MB, warm target 1.1 GB). Build ≈ 3 min.

## Prompt (`prompt.md`)

Built from the PR description (final state) and the squash commit message.

Removed:
- The struck-through superseded design text: "~If the file contains relative paths, their paths are resolved
  relatively to the input file.~", "~Empty entries are ignored.~" and the struck-through implementation note asking
  the maintainer whether paths should be relative to the input file (replaced by its "**Decision:** interpret
  everything as if it were a command-lime argument.", restated as the first bullet).
- Implementation notes: "There is no data streaming: all the paths are read into memory before searching. This
  keeps the implementation relatively simple.", the note that the implementation "is loosely based on `--file`" and
  sits in `rg::flags::hiargs::Paths::read_from_input` (and the `grep_cli::input` alternative), and the
  `std::io::Result` / `anyhow::Result` note.
- "Related issues: Closes #3459, Closes #273, #875".

Kept verbatim: the first paragraph, the `files.txt` example, "`--in` reads from a text file (supporting LF and CRLF
line terminators), while `--in0` reads from a null-delimited file. Both flags can be used multiple times", the
chaining example and its `xargs` equivalent, "This implies the exit code will always be 2 if there's any
non-existent path in an input file.", "If a file passed to `--in` contains a NUL byte, it's almost certainly an
error, and is reported as such."

Added (facts the hidden or guard tests check that the description does not state):
- ", and take their value as the next argument or after `=`".
- "relative paths are relative to the current working directory (as with `xargs`), not to the input file" (the PR's
  decision, from its struck-through note). "The last path does not need a terminator." (`in_unterminated`,
  `in0_unterminated`).
- The ordering bullet with its example (`input_order`; wording from the PR's own `--in` help text: "as if the file
  paths in the file provided were passed as positional arguments in the same order as they are in the file and
  relative to other positional arguments").
- "An input file that does not exist or cannot be read is an error too." (guards `in_non_existing_file`,
  `in0_non_existing_file`).
- The empty-input bullet (guard `in_empty`; the reference's error "when --in or --in0 are used, ripgrep requires at
  least one path", not quoted, since the tests only check the exit code).
- The stdin bullet: stdin consumed once by `-f -`, `--in -`/`--in0 -`, or a `-` path on the command line or in an
  input file; a second use is an error, "and so is giving the `-` path more than once" (hidden
  `arg_stdin_consumed_by_search` — a behaviour change: the base accepts `rg pat - -`; guards for the other 13
  combinations and `in_contains_stdin_*`).
- "Errors are reported like ripgrep's other errors, with exit code 2." and the closing line about hidden tests.
- Not specified on purpose: how empty lines in an input file are treated (the PR dropped "Empty entries are
  ignored"; no test checks it, so any behaviour passes).

## Hidden tests and grading

Hidden files: the PR's `tests/input.rs` (new), `tests/tests.rs` (adds `mod input;`), `tests/util.rs` (adds one
`#[allow(dead_code)]`).

Hidden tests (6, `hidden_tests.txt`): the input.rs tests that fail on the base, all pass with the reference:
`in_terminated`, `in0_terminated`, `in_unterminated`, `in0_unterminated`, `input_order`,
`arg_stdin_consumed_by_search`.

Regression guards (the other 20 tests of input.rs; they pass on the base because `--in` is an unknown flag there,
which exits with 2): `positional_args`, `in_with_nul_byte`, the 4 non-existing-file tests, the 13 other stdin
consumption tests, `in_empty`, `in_contains_stdin_in_in0`, `in_contains_stdin_in0_in`. With a candidate's
implementation they check the error cases, and any failure is a regression (so the task is unsolved).

Dropped: `test_in_in0` (inline unit test in `crates/core/flags/defs.rs`, on the private `InputSource` enum and
`parse_low_raw`). It lives in a source file the candidate edits, so it can be neither hidden nor reset.

Left out of the regression check for every candidate (orchestrator rule 2026-12-08): the unit tests inside the rg
binary (`crates/core`, 117 tests on private flag-parsing types such as `LowArgs.positional`, which the reference
replaces), and doctests (identified by line numbers).

`grade.sh`:
1. Restores every `tests/` directory of the workspace to the base (`tests/`, `crates/*/tests`), removes files the
   candidate added there, copies the three hidden files in.
2. `run-tests.sh`: `cargo test --offline --no-fail-fast -p ripgrep --test integration` (CLI tests, run the built rg
   binary) and `cargo test --offline --no-fail-fast --workspace --exclude ripgrep --tests` (unit and integration
   tests of globset, grep-*, ignore). Cargo.toml/Cargo.lock are not reset and `--locked` is not used, so a
   candidate may use another crate already in the offline cache.
3. `evaluate.py` parses libtest output; ids are `<package>/<test binary>::<test>` (two binaries are named
   `integration`). Hidden = 6; regression = any of the 1233 tests in `base_pass.txt` (3 identical base runs with the
   hidden files in place; 1240 results, 6 hidden failures, 1 ignored) that does not pass after one full rerun.
   A candidate that does not compile has no ripgrep results: unsolved and regression.
- Runtime ≈ 10 to 60 s per grade (incremental build). `gradeTimeoutMin` 15.

## publicTest

`cd /work && cargo test --offline -p ripgrep` → exit 0 in 4 s on the warm base (117 unit tests of the rg binary +
355 integration tests). The existing tests of the `ripgrep` package; they cannot detect the missing flags.

## Leak scan (`hidden/leakcheck.sh`)

- Image-wide (incl. `/work/target`): `InputSource::PositionalArgument`, `enum InputSource`,
  `InputSource::NulTerminated`, `InputSource::LineTerminated`, `add_paths_from_input`, `fn consume_input`, four
  `rgtest!(<hidden or guard test>` lines, the reference's error texts ("when --in or --in0 are used", "did you
  intend to use --in0"), the PR's help text ("Read paths to search from the given") and the commit title. None is in
  the base (a bare `InputSource` hits Python's `xml.sax`, hence the qualified forms). `/work/tests/input.rs` must not
  exist and `tests/tests.rs` must not declare `mod input;`.
- No ripgrep/grep-cli/ignore/globset crate in the cargo registry (they are path dependencies) and no other copy of
  `core/flags/hiargs.rs`.
- Verified it fires on the applied reference patch and on a planted `tests/input.rs`. Clean image:
  `leakcheck F2: clean`.

## Residual hints an arm could find

- `-f/--file` (`PatternSource`, `Patterns::from_low_args`) is the existing model for reading a list from a file or
  stdin, and `State::stdin_consumed` already tracks stdin use; both are the natural route.
- The CHANGELOG and docs of the base say nothing about the flags.
