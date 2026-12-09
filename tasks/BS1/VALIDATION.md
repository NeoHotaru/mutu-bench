# BS1 validation: nushell issue #19051

Validated 2026-12-08. `bash harness/task-check.sh BS1` → **TASK-CHECK PASSED** (log: `validation.log`).
Build history: started by an earlier build agent (see `candidates-v2/build-log/BS1.md`); its full-debug image
filled drive F: on 2026-12-08. This version builds without debug info (below).

## Source, licence and base

- Issue: https://github.com/nushell/nushell/issues/19051, opened 2026-09-19 by an outside reporter (weirdan).
  Fix: PR #19052 by fdncred, opened 2026-09-19, squash-merged 2026-09-21 as
  `9fc5f8d10e0f86e328021023ffc9a989e890578e` (no reviews).
- Recency: no earlier PR or patch for this issue (searched PRs for "19051" and "finally" since 2026-01). Earlier
  `finally` PRs (#17451, #18075, #18155, #18519, all merged before the base) are different features and are part
  of the base.
- Base: `394a9ec849e07f32d40f2f368573f59552c16e8f`, the parent of `9fc5f8d1`. Licence: MIT.
- Exported with a depth-1 fetch and a work-tree checkout ("force-added 0"), `git init` + one `base` commit.
- `reference.patch` = the 7 non-test files of the fix: nu-engine `compile/builder.rs`, `compile/keyword.rs`,
  `eval_ir.rs`; nu-protocol `engine/error_handler.rs`, `engine/stack.rs`, `ir/display.rs`, `ir/mod.rs`.

## Image

- `FROM mutu-bench/agent`; rustup-init 1.28.2 (sha256-checked), Rust **1.96.1** (the repo's
  `rust-toolchain.toml`) with rustfmt and clippy; `CARGO_HOME=/opt/cargo`, `cargo fetch --locked`, then
  `CARGO_NET_OFFLINE=true`.
- **`CARGO_PROFILE_DEV_DEBUG=0`** is set as an image-wide environment variable before the build, so the
  pre-built `target/`, the agents' own builds and the grader all use the same profile (no debug info) and stay
  incremental. With debug info the same build was 34 GB on disk.
- Warm start: `cargo build`, then one run of exactly the grader's command
  `cargo test --locked --no-fail-fast -p nu -p nu-command -p nu-cmd-lang -p nu-engine -p nu-protocol --lib --bins --tests`
  (builds the test helper binaries too; all green on the base: nu-command 3353 passed / 35 ignored, root 2135 /
  21 ignored, ...). Per-package `cargo test -p X` invocations recompile dependencies (different feature
  unification), so the grader uses exactly this command.
- Size: **4.59 GB** content (`docker image inspect .Size`, what task-check prints); **18.8 GB disk usage**
  (unpacked: `target/` 9.0 GB of which `target/debug/incremental` 4.0 GB and `deps` 4.9 GB, `/opt/cargo`
  1.7 GB, `/opt/rustup` 0.6 GB). The incremental caches are kept on purpose: a grade after an engine change
  recompiles most of the workspace and takes about 9 minutes with them. Dropping them (`CARGO_INCREMENTAL=0`)
  would save about 4 GB unpacked at the cost of slower agent rebuilds and grades.
- Build time 30.5 min on the loaded host (cargo build 5.5 min, warm-up test run 16 min, layer export ≈ 12 min).
- Offline: every grading run uses `--network none`.

## Prompt (`prompt.md`)

The issue text (title, "Describe the bug", "How to reproduce", "Expected behavior") under a one-line framing and
the sentence on hidden regression tests, then a section "Related cases found by the maintainers" taken from the
PR description: its before/expected table, its behaviour notes (release-notes bullets) and its "Examples after
the fix". The fix also changes those cases and the hidden tests cover them, so they have to be stated.

- Removed from the issue: the version table (`version` output).
- Removed from the PR text: the cause ("`catch` handlers and `finally` handlers lived on two separate stacks in
  `Stack` (`error_handlers` and `finally_run_handlers`)"), the whole "The fix" section (`ErrorHandlerStack`,
  `TryHandler`, the single unwinding path, the new IR instructions), the release-notes bullet about `view ir`
  output, links.
- Added: the heading sentence "Expected behaviour in short: `finally` always runs, in the right order, however a
  `try` block is left." (the release notes' heading). The hidden `exit` test is covered by it and by the `$in`
  bullet that lists `exit`.

## Hidden tests

The fix's version of `crates/nu-command/tests/commands/try_.rs` (the base file plus 27 new tests), in
`hidden/tests`. On the base:

- 21 fail → `hidden/hidden.txt` (all must pass): the 20 failing cases of the rstest table
  `try_handlers_run_in_order` (cases 01–06, 08–11, 13, 16–24) and `exit_in_nested_try_skips_catch_but_runs_finally`.
- 6 pass → `hidden/guards.txt` (must keep passing): cases 07, 12, 14, 15,
  `error_in_try_with_only_finally_still_propagates_after_nested_finally`,
  `nested_try_finally_value_is_seen_by_outer_catch`.

None of them uses names the fix introduces; they run nu scripts and compare output.

## Grading

`hidden/grade.sh`: resets `crates/*/tests`, `tests/`, `nu-test-support(-macros)`, `crates/testbins` to the base
(removing added files), copies `try_.rs` in, builds every test binary (`--no-run --message-format=json` maps each
binary to its package/target), runs the command above once, reruns the tests that did not pass (same command,
`--exact` filters), then `evaluate.js`. Regression baseline `hidden/base_pass.txt` = 6841 tests that passed in
each of 3 base grades (the three lists were identical; `excluded.txt` stays empty). One grade after the reference
change ≈ 9 min (recompiles most crates), so `curveStepMin` is 5. `gradeTimeoutMin` 60.

## publicTest

`cargo test --locked --no-fail-fast -p nu -p nu-command -p nu-cmd-lang -p nu-engine -p nu-protocol --lib --bins --tests -- try_`:
the grader's command (no recompilation on the warm image) filtered to tests whose name contains `try_`. Passes on
the base; it cannot detect the bug (no existing test nests `finally` inside an outer `catch`).

## task-check

```
ok    LF line endings
ok    image builds (mutu-bench/task-bs1)
image size: 4.59 GB
note: ignored, untracked paths in /work (make sure none is tracked upstream): target/ 
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":21,"regression":false,"detail":"0/21 hidden (fail: exit_in_nested_try_skips_catch_but_runs_finally case_01_nested_finally_runs_before_outer_catch case_02_error_after_finally_does_not_continue_the_block case_03_error_in_catch_runs_finally_before_outer_catch case_04_rethrow_in_catch_runs_finally_before_outer_catch case_05_error_in_finally_replaces_the_original_error case_06_finally_parameter_sees_the_error_when_nested case_08_ever"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":21,"total":21,"regression":false,"detail":"21/21 hidden"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":21,"total":21,"regression":false,"detail":"21/21 hidden"}
ok    reference passes (run 2)
publicTest on base: exit 0 in 71 s
TASK-CHECK PASSED
```

A third reference grade (`grade-patch.sh`, before task-check): solved 21/21, no regression, 8 min 56 s. The 3 base
grades used for `base_pass.txt` gave identical pass lists. `target/` is cargo's build output (ignored upstream).
