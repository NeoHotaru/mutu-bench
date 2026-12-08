# BB5 validation: rollup bundle (#6642 + #6650)

Validated 2026-12-08. `bash harness/task-check.sh BB5` → **TASK-CHECK PASSED** (log: `validation.log`).

```
ok    LF line endings
ok    image builds (mutu-bench/task-bb5)
image size: 2.01 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":7,"regression":false,"detail":"P1-6642 0/4 (fail: namespace-member-delete namespace-member-mutation-default-export namespace-member-mutation-freeze-false namespace-member-mutation-nested); P2-6650 0/3 (fail: system-export-destructuring-assignment system-export-for-loop-bindings system-export-var-for-loops)"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":7,"total":7,"regression":false,"detail":"P1-6642 4/4; P2-6650 3/3"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":7,"total":7,"regression":false,"detail":"P1-6642 4/4; P2-6650 3/3"}
ok    reference passes (run 2)
publicTest on base: exit 0 in 180 s
TASK-CHECK PASSED
```

Two complete task-check runs passed (the log is the second one; see "Doubts" for an earlier aborted
run), plus one extra `harness/grade-patch.sh BB5 tasks/BB5/reference.patch`: the reference was graded
5 times,
always `{"solved":true,"passed":7,"total":7,"regression":false}`. The mocha run uses `--retries 1`; no
test needed a retry in these runs as far as the results show (identical pass counts).

## Sources, licence, base, bundle

- Problem 1: issue https://github.com/rollup/rollup/issues/6642 (opened 2026-11-07 by an outside
  reporter), fixed by PR #6645 (merged 2026-11-08 as `8b1d2b3a`, parent = the base).
- Problem 2: issue https://github.com/rollup/rollup/issues/6650 (opened 2026-11-08 by the same
  reporter), fixed by PR #6651 (merged 2026-11-12 as `1e4ce9e5`, 15 commits, 1 request for changes).
- Licence: MIT.
- Base: `6be8a51a08d34efdd15d3222de3de050c35ac95f` (master 2026-11-08, version 4.68.0 + 3 commits;
  `rust/` identical to v4.68.0), the parent of `8b1d2b3a`. Both code patches apply cleanly on it, alone
  and stacked (`git apply --check`); no commit between the base and `1e4ce9e5`'s parent touches the
  files of either fix or `test/testHelpers.js`. Neither bug is caused by the other fix (issue 2 was
  reported against 4.68.0 and 5.0.0-2).
- Both bugs reproduce on the base: all 7 hidden tests fail there (output below).
- `reference.patch` = code parts of both fixes (`git apply --exclude='test/*'` of each PR diff on the
  base, then `git diff`): 16 files under `src/`, +483/−83.

## Image

- `FROM mutu-bench/agent` (node 24.23). Export of the base via `git archive` in a builder stage, `git init`
  + one `base` commit (fixed date), owned by `agent`.
- `npm ci --ignore-scripts` from the repo's lockfile (skips the `prepare` script: husky hooks and a
  release build), then `npx patch-package` (the `prepare:patch` step; docs-only patches).
- Rust **nightly-2025-07-25** (the repo's `rust-toolchain.toml`) via rustup-init 1.28.2 (sha256-checked),
  minimal profile + rust-src, rustfmt, clippy, target `wasm32-unknown-unknown`; `cmake` from apt (the
  native parser's mimalloc crate needs it). `cargo fetch --locked` in `rust/`, `CARGO_NET_OFFLINE=true`.
- Pre-built: `npm run build:napi` (debug, for `build:quick`) then `npm run build` (wasm parser via
  wasm-pack, which caches its wasm-bindgen/wasm-opt downloads in `~/.cache`; AST converters; release
  native parser; all JS bundles incl. `dist/es` and `browser/dist`; copy-native). So every documented
  script (`build`, `build:quick`, `build:cjs`, `build:js`, `update:js`, `update:napi`, `build:wasm`) works
  offline. The napi CLI prints a harmless "EACCES /native.d.ts" while writing its type file (upstream
  path quirk; exit 0; `native.d.ts` in the repo is unchanged). Workspace clean after the build.
- Size 2.01 GB content (`rust/target` 2.3 GB on disk, node_modules 869 MB, rustup 722 MB, cargo 218 MB).
  Build ≈ 12.5 min (most of it the release + debug + wasm Rust builds).
- The repo ships `AGENTS.md`/`CLAUDE.md` (upstream contributor instructions, incl. "open PRs with
  _generated with AI_"); left as is, they are part of the repository.

## Prompt (`prompt.md`)

One numbered section per issue, issue text verbatim except:

- Problem 1: the "Link To Reproduction" REPL URL removed; its decoded content (main.js / m.js /
  `output.format: 'es'`) put in a "Reproduction" section instead. The trailing
  "Credit: https://ucsbplse.github.io/" line removed. The bot comment ("resolved via #6645 as part of
  rollup@4.68.1") removed.
- Problem 2: the REPL URL replaced by its decoded content (main.js / m.js / `output.format: 'system'`,
  `output.preserveModules: true`). "Credit: https://ucsbplse.github.io/" and "_generated with AI_"
  removed; "reviewed and edited by me" → "reviewed and edited by the reporter". Comments removed (the
  fixer's "I can reproduce this on f92bf715; working on a fix with a test", two bot comments naming
  #6651 and rollup@4.68.3).
- **Added** (needed by the hidden sample `system-export-var-for-loops`, which the maintainer asked for
  in review): "Note from the maintainers: the same applies when a `for...of` / `for...in` head declares
  the exported binding with `var` (for example `export var current; for (var current of ['a', 'b'])
  { ... }`): the `system` output must parse and the export must be updated for every value the loop
  assigns."
- Framing line: "The following two bugs were reported ... Fix both of them. Your work is checked with
  hidden regression tests for each problem, together with the repository's existing tests."

## Hidden tests (7) and what was dropped

All are rollup `function` samples (bundle, execute, assert at runtime); none compares output text.

Problem 1 (#6642, PR #6645), 4 tests:
- `namespace-member-delete` (PR's main.js unchanged: `delete ns.x` / `ns['x']` / `ns?.x` / dynamic key
  throw TypeError, deleting missing members returns true). **Changed**: the PR's `warnings` check
  asserted exactly 5 × ILLEGAL_REASSIGNMENT + 3 × MISSING_EXPORT; now every warning must have one of
  those two codes, any number (the base already emits 6 ILLEGAL_REASSIGNMENT; the count is an
  implementation detail the issue does not fix).
- `namespace-member-mutation-default-export`, `namespace-member-mutation-freeze-false`,
  `namespace-member-mutation-nested`: **trimmed** to their delete cases. Removed lines:
  `ns.mutable = 2` (+ its assert) in default-export, `ns.mutable = 2; assert.strictEqual(mutable, 1);`
  in freeze-false, `assert.throws(() => { ns.inner.value = 2; }, TypeError);` in nested. Warnings
  checked by code only (upstream: exact counts; nested also required '"ns.inner"' in the message).
  Descriptions adjusted ("mutation and deletion" → "deletion").
- Dropped: `namespace-member-assignment` and `namespace-member-mutation-synthetic` (assignments to
  namespace members, a behaviour the issue does not report; the PR extended the fix to it),
  `delete-optional-chain` (tree-shaking of `delete obj?.prop` on a plain object, a separate bug the PR
  fixed on the way).

Problem 2 (#6650, PR #6651), 3 tests, unchanged:
- `system-export-destructuring-assignment` (the issue's case 1 and variants),
- `system-export-for-loop-bindings` (case 2: `let` bindings assigned in for-of/for-in heads, incl.
  destructuring heads and an `exports` binding shadowed in the loop body),
- `system-export-var-for-loops` (`var` declarations of exported bindings in for-of/for-in heads; see the
  added prompt sentence).
- They use `getSystemExportRecorder`, which the PR appended to `test/testHelpers.js`; the hidden copy of
  `testHelpers.js` is the PR's (base file + that helper; the file is unchanged between the base and the
  PR's parent). It is test infrastructure, not a name from the fix.
- Dropped (fail on the base, but outside the reported problems; the PR's later commits fixed them
  after review): CommonJS/AMD var-export samples (`cjs-export-var-*`, `amd-export-var-loops`, the issue
  says cjs/es output is correct), catch-parameter samples (`*-catch-parameter*`,
  `catch-scope-var-merges-function-parameter`), var declarations outside for-of/for-in heads
  (`system-export-var-for-statement`, `-for-init`, `-braceless-loop-bodies`, `-for-of-body`,
  `-if-branches`, `-shadowed-exports`), `var-merge-with-renamed-parameter`, and the two `form` samples
  (`system-export-assignment-and-for-loops`, `export-var-loops`: exact output text).

Every hidden test fails on the base for the reported reason: the four delete samples with
"Delete of an unqualified identifier in strict mode", destructuring with "Function statements require
a function name", for-loop-bindings with `undefined !== 'b'`, var-for-loops with "Unexpected token 'in'".

## Grading (`hidden/grade.sh`, `evaluate.js`)

1. `git checkout <base> -- test package.json package-lock.json rollup.config.ts build-plugins
   tsconfig.json`, `git clean -fdx -- test build-plugins`, remove `.mocharc*`; copy `hidden/tests/`
   into `test/`.
2. Rebuild the native parser (`build:napi --release`) only if `rust/` differs from the base; then
   `npm run build:cjs && npm run build:copy-native`.
3. One mocha run (`--no-config --no-package --retries 1`, JSON reporter) over every suite of
   `test/test.js` except `watch` (timing-based file watching, far from the changed code): misc, function,
   form, chunking-form, file-hashes, sourcemaps, incremental, hooks, load-config-file, cli.
4. `evaluate.js`: a hidden test passes when its sample's test passed. Regression = any of the 5551 tests
   that pass on the base (`base_pass.txt`, recorded with this grader and an empty patch) does not pass,
   or the build fails. Form samples with several formats re-run one *randomly chosen* format "from the
   cache", so those titles are compared with the format replaced by `*`. `excluded.txt`:
   `namespace-reassign-import-fails` and `namespace-update-import-fails` are not regression guards: the
   PR changed their expected output (`foo = 2` → `exp.foo = 2`) and runtime error for assignments, the
   out-of-scope behaviour; with the reference they fail in their base form, with a delete-only fix
   they pass in their base form, so neither version can be required.
- On the base: exactly the 7 hidden tests fail. With the reference: the 7 pass and only the 2 excluded
  tests fail. Grading ≈ 4 min per run (23 s build + ≈ 2 min mocha).
- The `NO_COLOR`/`FORCE_COLOR`/`CI` variables are unset in the grader (with `NO_COLOR` set, 5 cli tests
  fail on the base).

## publicTest

`cd /work && npm run build:cjs && npm run build:copy-native && npx mocha test/test.js` (the repo's
`test:cjs` plus copying the native parser into `dist/`). 3 to 4.5 min on the base (180 s and 253 s
measured), exit 0. It cannot detect
either bug (no existing sample covers them).

## Leak scan (`hidden/leakcheck.sh`)

- Greps the image (except /proc, /sys, /dev, /grade, `target/`, rustup) for new identifiers of the fixes
  (`systemExportIifeStartsStatement`, `renderSystemExportForLoop`, `cannotBeRenderedAsExportsMember`,
  `isDeclaredInMultiDeclaratorSingleStatement`, `scopeShadowsExportedBindings`,
  `isDeclaredWithoutBinding`, `isSimpleCatchParameter`, `const isDelete = this.isDeleteTarget();`),
  the test helper name `getSystemExportRecorder`, hidden test descriptions and both PR titles. The bare
  name `isDeleteTarget` was replaced by the full line because TypeScript's compiler in node_modules has
  its own `isDeleteTarget`.
- Any `rollup` / `@rollup/*` package in node_modules with version ≥ 4.68.1 (the first release with a
  fix); the repo's own devDependency is rollup 4.67.4 (older than the base). Newer rollup in the npm
  cache. Any other copy of `src/ast/nodes/VariableDeclaration.ts`. History in /work.
- Clean image: `leakcheck BB5: clean`.

## Residual hints

- `CHANGELOG.md` ends at 4.68.0 (no entry for either fix). The REPL / docs in `docs/` do not mention
  them.

## Doubts

- Problem 2's hidden tests are broad (36-step trace in `system-export-var-for-loops`, renamed and
  shadowed `exports` bindings); together with the added sentence they define the scope. Problem 1's
  tests are narrower than the upstream fix (assignments dropped), which keeps the statement faithful to
  the issue.
- The first task-check run hit a leak-scan false positive (`isDeleteTarget`, see above); it was stopped,
  but its child process kept writing into `validation.log` while the next run started. That next run
  passed with a mixed log; the log in the folder is from one more, clean run, which also passed.
- A fix that changes the `system` rendering of other, already-working assignments may break existing
  `form` snapshots and count as a regression; `publicTest` shows such failures, so arms can see them.
