# BS1 build log (nushell #19051 → PR #19052)

**Result: not finished (blocked).** Work stopped on 2026-12-08 ~20:57 local because the Docker engine went down:
drive F: reached 0 bytes free (`F:\AI\WSL\DockerDesktopWSL\disk\docker_data.vhdx` = 198.6 GB) and every Docker API
call returns HTTP 500 (later the engine pipe disappeared entirely: Docker Desktop stopped or restarting; F: back to
4.8 GB free). The final BS1 build ended with "failed to receive status: rpc error ... EOF" while exporting
layers, after 48 min. task-check has not been run. Not a skip: nothing found so far argues against building it.

Earlier note (previous builder, kept): BS1 was not started in the first wave (BB5, BS8 and BB6 filled the quota).

Done so far (tasks/BS1/):
- Base `394a9ec849e07f32d40f2f368573f59552c16e8f`, parent of squash-merge `9fc5f8d1` (PR #19052). Rust 1.96.1
  (rust-toolchain.toml). `reference.patch` = the 7 non-test files of the fix (nu-engine compile/builder.rs,
  compile/keyword.rs, eval_ir.rs; nu-protocol engine/error_handler.rs, engine/stack.rs, ir/display.rs, ir/mod.rs).
- `build/Dockerfile`: depth-1 fetch + work-tree checkout (0 tracked files ignored), rustup 1.96.1, `cargo fetch`,
  `CARGO_NET_OFFLINE`, `cargo build`, then one run of the grading command
  `cargo test --locked --no-fail-fast -p nu -p nu-command -p nu-cmd-lang -p nu-engine -p nu-protocol --lib --bins --tests`
  (so the harness's helper binaries are built too). The 2nd build (warm-up via `--no-run` only) succeeded:
  7.38 GB, ~12 min. The 3rd (final warm-up) build ran all tests green (nu-command 3353 passed / 35 ignored, root
  2135 / 21 ignored, engine 6, protocol 286, …) and died while exporting the layer, when F: filled up.
  Lesson: per-package `cargo test -p X` invocations recompile dependencies (feature unification differs), so the
  grader must use exactly the warm-up command.
- Hidden tests: the fix's `crates/nu-command/tests/commands/try_.rs` (base file + 27 new tests). Run on the base
  image: 21 new tests fail (20 `try_handlers_run_in_order` rstest cases + `exit_in_nested_try_skips_catch_but_runs_finally`)
  → `hidden/hidden.txt`; 6 pass on the base (cases 07, 12, 14, 15, `error_in_try_with_only_finally_…`,
  `nested_try_finally_value_is_seen_by_outer_catch`) → `hidden/guards.txt`. All existing try_ tests pass on the base.
- `hidden/grade.sh` + `evaluate.js` written (not yet run): reset `crates/*/tests`, `tests/`, nu-test-support(-macros),
  testbins; copy try_.rs; `--no-run --message-format=json` to label binaries; one test run; second run of the
  tests that did not pass (`--exact` filters, same command); regression vs `base_pass.txt` (still empty: to be
  generated from 3 base grades). `hidden/leakcheck.sh` written (not yet run).
- `prompt.md` drafted: the issue (version table removed) + the PR's before/expected table, its behaviour notes
  (release-notes bullets, minus the `view ir` instruction bullet), its "examples after the fix", and the release
  notes' heading ("`finally` always runs, in the right order, however a `try` block is left"). Removed: the PR's
  description of the cause ("catch handlers and finally handlers lived on two separate stacks in `Stack`
  (`error_handlers` and `finally_run_handlers`)"), "The fix" section (`ErrorHandlerStack` / `TryHandler`), the IR
  bullet, links. The `exit` hidden test is covered by that heading plus the `$in` bullet that lists `exit`.

To finish once Docker is back: rebuild the image (≈ 22 min on the loaded host; the image will be ~8–10 GB because
`target/` holds the debug build of the whole workspace), 3 base grades → base_pass.txt/excluded.txt, reference
grades, leak scan, task.json (`timeLimitMin` 120; a grade after an engine change recompiles most crates, likely
> 5 min → `curveStepMin` 5), VALIDATION.md, task-check.
