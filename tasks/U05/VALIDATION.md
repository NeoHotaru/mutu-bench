# U05 validation: gleam #6181 (track U, no upstream fix)

## Source and base

- Issue: https://github.com/gleam-lang/gleam/issues/6181 "Matching on `<<_:utf8>>` takes wrong branch on
  JavaScript target", opened 2026-08-15, open on 2026-12-09, labels `help wanted`, `high priority`
  (set by the lead maintainer). Licence Apache-2.0.
- Base: gleam `main` at `9a7b0004584900a7cc9762d1d28d192e3a79ada3` (committed 2026-12-09 09:32 UTC,
  "Address feedback on erlang-consult errors and metadata naming"), the latest commit of the default
  branch on the build day. Exported as a work tree (`git fetch --depth 1` + checkout, `.git` removed), then
  one commit by `bench`. Compiler version 1.19.2.
- No fix exists: no pull request references the issue (timeline and PR search, 2026-12-09). The three
  "referenced" events in the timeline are commits in the reporter's fork that only wire up a differential
  fuzzer and record findings (files `redteam/...`; read by commit message and file list only). The
  reporter's prototype helper library (github.com/daniellionel01/utf.js, linked in the thread) never
  became a PR; it was not read. Issue #6520 ("`<<_:utf8>>` is accepted as a pattern on JavaScript",
  open) cross-references this one; a maintainer called it "similar but not exactly the same"; it is not
  part of the statement.

## Reproduction on the base

The issue's program in a fresh project with the base compiler: `gleam run -t erlang` prints `1`,
`gleam run -t javascript` prints `-1`; the generated JavaScript tests `$.bitSize === 64`, as in the
issue.

## Image

`build/Dockerfile`: agent base image (Debian bookworm, Node.js 24.23), `unzip libncurses6 libsctp1`,
Erlang/OTP 29.1.3 copied from `hexpm/erlang:29.1.3-debian-bookworm-20261123-slim` (pinned by digest;
upstream CI uses OTP 29), Deno 2.2.15 and Bun 1.2.23 release binaries (sha256 pinned, the versions
upstream CI pins as 2.2 / 1.2), Rust 1.100.1 (the stable release on the base date; CI uses `stable`, the
workspace has no toolchain file or MSRV). Upstream CI uses Node 25; the agent image's Node 24 is used.
`cargo fetch --locked`, then one layer: `cargo build` (the `gleam` binary at `target/debug/gleam`),
`gleam deps download` in `test/language` (gleam_stdlib 1.0.5, gleeunit 1.11.0 into the Hex cache),
`cargo test --workspace --no-run`, and `test/language` built for both targets; `CARGO_NET_OFFLINE=true`.
`CARGO_PROFILE_DEV_DEBUG=line-tables-only` is set in the image (agents and grader alike): with full debug
info the image was 16.7 GB.

- Image size as task-check reports it (compressed): 2.85 GB; on disk 12 GB.
- Build time: 8 min 20 s (10 min 46 s for the first build while the typst image built in parallel).
- Offline: every check below ran with `--network none`; the language project's Hex packages are
  re-extracted from the local cache (checked against the base `manifest.toml`) after grade.sh deletes
  its build directory.

## Statement (prompt.md)

The issue thread as of 2026-12-09: title, body and all 15 comments in order, each author replaced by a
role (issue author = contributor; `MEMBER` = maintainer, "lead" for the project lead, "core team" for the
other member; `CONTRIBUTOR` = contributor). Edits, verbatim:

- The issue's author comment of 2026-08-18 contains a screenshot
  (`<img width="704" height="388" alt="Image" src="https://github.com/user-attachments/assets/29375a2e-...">`)
  of Unicode Table 3-7 at the linked spec anchor. It was replaced by "(The comment includes a screenshot
  of that table, Unicode Table 3-7, "Well-Formed UTF-8 Byte Sequences":)" and the table as Markdown (the
  nine rows of the Unicode Standard's table; the same ranges are in the comment's own code below it).
- Maintainer comment of 2026-08-18: "but I'd defer to Louis." became "but I'd defer to the lead
  maintainer."
- Links (unicode.org, emnudge.dev, the prototype repository, MDN, doc.rust-lang.org) are kept as text; the
  closing section says linked pages and repositories are not available. The prototype repository is not
  inlined: it is an external implementation of part of a fix, not a snippet from the thread.
- Added the header lines and the closing section "Your task": fix the bug in the Gleam compiler in
  `/work`; hidden regression tests and the existing tests (`cargo test --workspace` and `test/language`
  on every target and runtime) decide; what is pre-built and installed; offline.

No hint was added.

## Hidden tests (frozen before any run)

Five dependency-free Gleam programs in `hidden/cases/<name>/<name>.gleam` (plus the shared
`report.gleam` and a print FFI for each target). `hidden/run_case.sh` builds each as its own project
(`gleam.toml` with only name and version) with the patched compiler and runs `gleam run --target <t>`;
the program prints one line `<check> <index> <result>` per checked value. A test passes when the
Erlang run and the JavaScript run (Node.js) both print exactly `hidden/expected/<name>.txt`.

| test | what it checks | base, JavaScript |
| --- | --- | --- |
| issue | the issue's program (`echo` replaced by printing the value) | `-1` instead of `1` |
| utf8_lengths | `<<_:utf8>>` against run-time values: 1-, 2-, 3- and 4-byte code points match; 2 code points, 8 ASCII bytes, `éé`, empty do not; after a fixed tag byte; in `let assert` | 1-4 byte code points miss, 8 bytes match, `let assert` crashes |
| utf16_utf32 | `_:utf16`, `_:utf16-little`, `_:utf32`, `_:utf32-little`: one code point (incl. a surrogate pair) matches, more does not | all inverted |
| utf8_with_following_segments | `<<_:utf8, "bc":utf8>>` (the contributor's example), `<<_:utf8, rest:bytes>>`, `<<_:utf8, _:utf8, last>>`, `let assert <<_:utf8, rest:bits>>` | wrong branch, `let assert` crashes |
| utf8_invalid_sequences | not well-formed UTF-8 does not match `<<_:utf8>>`: 8 bytes 0xFF, overlong `C0 AF`, lone continuation bytes, encoded surrogate `ED A0 80`, above U+10FFFF `F4 90 80 80`, truncated `E2 82`; a valid `E2 82 AC` matches | 8 bytes match, `€` misses |

Oracle: the Erlang target, which the issue and the maintainers treat as correct ("In Erlang, this is
somewhat free with `<<_/utf8>>`"). `expected/*.txt` are the Erlang outputs on the base (2026-12-09);
each value was also checked by hand against Erlang's bit-syntax rules for `/utf8`, `/utf16`, `/utf32`
(one code point, well-formed per Unicode Table 3-7, no surrogates, at most U+10FFFF) and matches the
table quoted in the thread. The JavaScript output must equal them; the Erlang output must stay equal
(so a patch cannot pass by changing the Erlang side). All programs compile on both targets at the base.
The thread's scope: utf16/utf32 were confirmed by the reporter as "the same bug"; the discard followed by
more segments is the reporter's own example in the thread (the lead maintainer asked what was meant; the
title "Matching on `<<_:utf8>>` takes wrong branch" covers it); invalid sequences follow from matching
like Erlang, and both approaches discussed in the thread (the Table 3-7 check and
`TextDecoder` with `fatal: true`) reject them.

Satisfiability and the solved path: the oracle path (the Erlang target) prints the expected output for
every test. A throwaway patch that only special-cases the exact test inputs (in `compiler-cli`'s run
setup, a project whose module is named like one of the five cases runs on Erlang when JavaScript is
asked for) was graded with `harness/grade-patch.sh`:
`RESULT {"solved":true,"passed":5,"total":5,"regression":false,"detail":"hidden 5/5"}` in 66 s. It is
not a fix (it keys on module names and runs the other target), was never in git or the image, and was
deleted after.

Base: all five fail (0/5) in every run (task-check and two `grade-patch.sh` runs with an empty patch,
see below). Deterministic (no timing, no randomness).

## Regression check

grade.sh first restores every test path to the base (`test/`, the `test-*` crates, every `tests/`
directory and `tests.rs`, every `snapshots/` directory; files added there are removed) and deletes
`test/language/build`. Then:

- `cargo test --workspace --no-fail-fast` (as upstream CI; test-output runs the echo projects on Erlang,
  Node.js, Deno and Bun, test-commands uses escript);
- the language test project `test/language` with `gleam test` on Erlang and on JavaScript with Node.js,
  Deno and Bun (as upstream CI's test-projects job), each run one unit `language::<runtime>`.

Three base runs (`data/build/U05/base/run1..3`): 6592 tests passed in every run, none flaky. Two tests
fail on the base in every run because they need hex.pm (`test_commands::tests::escript_success_with_dependency`,
`test_output::tests::output::echo_dict`) and are therefore not in the list. Excluded on purpose
(`hidden/excluded.txt`): the 244 JavaScript code-generation snapshot tests
(`gleam_core::javascript::tests::*`) whose source contains a bit array; a fix changes how bit-array
patterns are compiled to JavaScript, so their exact generated text may legitimately change, and grade.sh
restores snapshots to the base. Their behaviour stays covered by `test/language` on three JavaScript
runtimes. `hidden/stable.txt` = 6348 tests. `hidden/evaluate.py` reports a regression when any of them
does not pass.

Base run times on 6 cores: build 11-14 s, `cargo test --workspace` 38-57 s, language project 7-9 s.

## publicTest

`cd /work && cargo test --locked -p gleam-core bit_array && cd test/language && cargo run --quiet --locked -- test --target javascript --runtime nodejs`:
the gleam-core tests whose names contain `bit_array` (code generation and type checking of bit arrays)
and the language project on Node.js. It does not detect the bug (no existing test uses a utf discard on
JavaScript). 84 s on the base (task-check, 2026-12-09).

## Grading time

Empty patch 72 s; the throwaway patch (rebuilds compiler-cli) 66 s. A fix in gleam-core rebuilds more;
`gradeTimeoutMin` 30.

## task-check

`bash harness/task-check.sh U05` (2026-12-09 16:29-16:42 UTC; the builder session crashed while it ran, the
run itself finished and was reviewed afterwards):

```
ok    LF line endings
ok    image builds (mutu-bench/task-u05)
image size: 2.85 GB
note: ignored, untracked paths in /work (make sure none is tracked upstream): target/ test/language/build/
leakcheck U05: clean
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":5,"regression":false,"detail":"hidden 0/5 (fail: issue utf8_lengths utf16_utf32 utf8_with_following_segments utf8_invalid_sequences)"}
ok    base fails hidden tests
note  no reference fix: No fix exists (issue open, help wanted; ...)
publicTest on base: exit 0 in 84 s
TASK-CHECK PASSED
```
