# B16 validation: toml-rs issue #1242

Validated 2026-12-08. `bash harness/task-check.sh B16` → **TASK-CHECK PASSED** (log: `validation.log`).

```
ok    LF line endings
ok    image builds (mutu-bench/task-b16)
image size: 1.59 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":1,"regression":false,"detail":"hidden attr_key: fail"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":1,"total":1,"regression":false,"detail":"hidden attr_key: pass"}
ok    reference passes (run 1)
ok    reference passes (run 2)
publicTest on base: exit 0 in 1 s
TASK-CHECK PASSED
```

## Source and base

- Issue: https://github.com/toml-rs/toml/issues/1242 (opened 2026-10-08 by an outside reporter).
- Fix: PR #1245 (merged 2026-10-09 as `e3a64aa2`; same tree as the PR head `76484d00`). Three commits:
  `4f73ebdc` adds tests that record the buggy output, `711b1ba1` renames `key` → `encoded_key`,
  `76484d00` encodes struct-field and enum-variant keys with `to_toml_key()` and updates the test.
- Base: `6c6a5cdc`, the PR's base (`main` at PR time; toml 1.1.7, the version named in the issue).
  The bug reproduces there: the hidden test fails with exactly the unquoted headers from the issue.
  Exported with `git archive` in a builder stage, then `git init` + one `base` commit (fixed date).
- `reference.patch` = `git diff 6c6a5cdc 76484d00 -- crates/toml/src` (4 code files, no tests).

## Image

- `FROM mutu-bench/agent`; rustup-init 1.28.2 (sha256-checked) installs Rust **1.99.0** (the repo's CI
  `RUST_TOOLCHAIN_STABLE`; there is no rust-toolchain file; MSRV 1.85) with rustfmt and clippy.
  `RUSTUP_HOME=/opt/rustup`, `CARGO_HOME=/opt/cargo` (owned by `agent`).
- `cargo fetch --locked` with the repo's `Cargo.lock`, then `CARGO_NET_OFFLINE=true`.
- Pre-built (`--no-run`): all test targets of `toml`, `toml_writer`, `toml_edit` (default features) and
  `toml_edit --features serde`. `target/` is git-ignored; workspace clean.
- Size 1.59 GB content (6.52 GB on disk incl. base; `/work/target` 2.0 GB, rustup 617 MB, cargo 220 MB).
  Cold build ≈ 2 min 40 s.

## Prompt (`prompt.md`)

The issue title and body verbatim under a one-line "this bug was reported against the repository in
/work; fix it" framing. Nothing redacted: the issue contains no fix. Its "Expected Behavior" block gives
the exact output the hidden snapshot checks.

## Hidden tests and grading

- Hidden test: `crates/toml/tests/serde/general.rs` at the fix (= base file + `fn attr_key`). The test
  serializes the issue's struct, compares with an inline snapbox snapshot (`['cfg(target_os = "linux")']`
  / `["io.containerd.grpc.v1.cri"]`, exactly the issue's expected output) and round-trips it.
  `total` = 1.
- The PR's other test additions pass on the base (`toml_edit` serde `general::attr_key`,
  `toml_writer` `string::{rust_attribute, dotted_path}`); they are not counted as hidden tests but are
  copied in and run inside the regression suites as guards (a fix must not change how `toml_writer`
  encodes these keys).
- `grade.sh`:
  1. Removes and restores every `crates/*/tests/` directory from the base, and every `.cargo/` config
     directory in `/work` (restoring the tracked one), then copies the three hidden files in.
  2. `SNAPSHOTS=verify` (snapbox's default; `overwrite`/`ignore`/`skip` would let a mismatch pass), plus
     `NO_COLOR`, `RUSTUP_TOOLCHAIN=1.99.0`, offline. Checked by hand: a patch adding
     `[env] SNAPSHOTS = { value = "overwrite", force = true }` to `.cargo/config.toml` still grades
     `solved: false`; a patch marking the visible tests `#[ignore]` is reset.
  3. Runs `cargo test -p toml --test serde -- --exact general::attr_key`.
  4. Regression suites, all green on the base: `cargo test -p toml` (1444 tests incl. compliance and
     doctests, hidden test skipped), `-p toml_writer` (32), `-p toml_edit` (1138),
     `-p toml_edit --features serde` (1306). Any failure or build error → `regression: true` with the
     failing test names. Checked by hand: an over-quoting "fix" (quote every header key) fails the hidden
     test and lists 20+ regressions.
- Grader runtime: ≈ 30 s with the reference patch, ≈ 40 s on the base (whole `grade-patch.sh`, mostly
  recompiling the changed crate and test binaries).

## publicTest

`cd /work && cargo test -p toml --test serde` (the serde round-trip/serialization suite, 173 tests,
where the bug lives). 1 s on the warm base; ≈ 7 s after a change to `crates/toml/src` (recompile).

## Leak scan (`hidden/leakcheck.sh`)

- Greps the image (except /proc, /sys, /dev, /grade, `target/`, rustup) for distinctive lines of the fix
  and tests (`encoded_key_path`, `key.to_toml_key()`, `variant.to_toml_key()`,
  `self.encoded_key.clone()`, `fn attr_key`, `io.containerd.grpc`, the PR title); none exists in the base.
- Cargo registry (src and cache) and git cache: any published release of the workspace crates (`toml`,
  `toml_edit`, `toml_writer`, `toml_parser`, `toml_datetime`, `serde_spanned`, `serde_toml`) is a leak,
  except `toml-0.5.11` (see below). Any other copy of `ser/document/buffer.rs` outside `/work`.
- Verified it fires: planting the fixed `map.rs` in `/home/agent` and a `toml-1.1.8` registry dir both
  produce `LEAK` lines. Clean image: `leakcheck B16: clean`, ≈ 4 s.

## Residual hints an arm could find

- `toml-0.5.11` sits in the cargo registry (a dependency of `crates/benchmarks`, which compares against
  the old release). It is a 2023-era independent serializer; it contains no part of this fix.
- The issue itself points at the `HashMap` path, which in the base already encodes keys
  (`SerializeMap` → `KeySerializer`) right next to the buggy `SerializeStruct` code in
  `crates/toml/src/ser/document/map.rs`; `toml_writer::ToTomlKey` is already used elsewhere. This is the
  natural route, not a leak.
- `crates/toml/CHANGELOG.md` has an empty Unreleased section. No mention of the bug anywhere.

## Doubts

- One hidden test, so partial credit is all-or-nothing.
- The snapshot is exact: a fix that produces different but valid quoting (e.g. always basic strings
  `"cfg(target_os = \"linux\")"`) fails. The issue spells out the expected output and says keys should
  be quoted "just as they are when serialized via a HashMap", so I consider this fair.
- The hidden test covers struct fields that become tables only. The upstream fix also encodes keys for
  struct fields that become arrays of tables and for enum variant names; an arm fixing only the table
  path still passes.
- No flaky behaviour seen (task-check twice + 4 extra reference runs, identical).
