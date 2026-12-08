# BB3 validation: babel bundle (#18369 + #18355 + #18512)

Validated 2026-12-08. `bash harness/task-check.sh BB3` → **TASK-CHECK PASSED** (log: `validation.log`).

```
ok    LF line endings
ok    image builds (mutu-bench/task-bb3)
image size: 0.95 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":11,"regression":false,"detail":"P1-18369 0/8 (fail: for-test-closure for-update-closure for-test-update-closure-mutation for-test-update-closure-continue for-test-closure-shadowed-in-body for-test-closure-function-in-switch for-test-closure-function-in-body-reassigned for-test-closure-await-in-test); P2-18355 0/1 (fail: nullish-callee-evaluation-order); P3-18512 0/2 (fail: ts-exec ts-exec)"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":11,"total":11,"regression":false,"detail":"P1-18369 8/8; P2-18355 1/1; P3-18512 2/2"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":11,"total":11,"regression":false,"detail":"P1-18369 8/8; P2-18355 1/1; P3-18512 2/2"}
ok    reference passes (run 2)
publicTest on base: exit 0 in 43 s
TASK-CHECK PASSED
```

This is the second complete task-check (2026-12-08T19:27Z), run after the grader got its second-chance rerun
(below). The first one (19:11Z, same results, publicTest 18 s) used the grader without the rerun.

Extra reference grades (`harness/grade-patch.sh BB3 tasks/BB3/reference.patch`): with the first grader, 3 runs on a
loaded host gave 2× solved and **1× `regression: true` from 7 babel-cli tests** (`babel dir --out-dir no filenames`,
`babel dir --out-file`, … in `batch-test-runner/3.js`; these spawn node processes with fixed timeouts). That is
why the grader now re-runs, with 2 workers, every test file holding a hidden test, guard or base-passing test that
did not pass, and counts a failure only if it fails in both runs. Checked that this still catches a real
regression: reference + `Math.pow(right, left)` in the exponentiation plugin → `regression: true` (exponentiation
`comprehensive` exec fixture fails twice), 10/11 hidden. Base with the rerun: 0/11, no regression, 4 files re-run.
With the final grader: task-check ×2 + 3 extra reference grades, all `{"solved":true,"passed":11,"total":11,"regression":false}`.

## Sources, licence, base, bundle

- Problem 1: issue https://github.com/babel/babel/issues/18369 (opened 2026-10-20 by nicolo-ribaudo), fixed by
  PR #18371 (joellemd, 12 reviews, merged 2026-10-29 as `790d5194`, parent = the base).
- Problem 2: issue https://github.com/babel/babel/issues/18355 (opened 2026-10-19 by zloirock), fixed by PR #18490
  (joellemd, 14 reviews, merged 2026-11-13 as `ed208fe7`).
- Problem 3: issue https://github.com/babel/babel/issues/18512 (opened 2026-11-03 by zloirock), fixed by PR #18527
  (joellemd, merged 2026-11-10 as `3e398e72`).
- Licence: MIT.
- Base: `2060a762d3cfcc8f436ea464643e2246514c0fd9` (main, 2026-10-29, "fix(parser): do not record strict mode errors
  during lookahead (#18410)"), the parent of `790d5194`. The code parts of all three fixes apply cleanly on it, alone
  and stacked. Commits between the base and the later fixes touch the same packages (e.g. #18562 in block-scoping,
  new helpers, releases v8.0.10 / v8.1.0 / v8.1.2) but none of them is needed: the reference passes on the base.
  None of the three bugs is caused by another fix of the bundle (different plugins, issues opened before or
  independently of the other PRs).
- All three bugs reproduce on the base build (checked directly with the issues' inputs, besides the hidden tests):
  P1 snippet 1 native `0` / Babel `1`, snippet 2 native `1` / Babel `2`; P2 native `["argument","TypeError"]` /
  Babel `["TypeError"]`; P3 `node input.ts` prints `1 {"1":1}`, Babel's output prints `2 {"2":1}` (`**=`:
  `2 {"1":25,"2":5}`).
- `reference.patch` = the non-test files of the three fix commits applied to the base, then `git diff` (15 files,
  +253/−40): block-scoping `src/index.ts`, `src/loop.ts`; spread `src/index.ts` + new `callSpread` helper
  (`babel-helpers/src/helpers/callSpread.ts`, `helpers-generated.ts`, runtime package exports, the corejs3 esm
  helper file the PR added); logical-assignment and exponentiation `src/index.ts`, `package.json`, `tsconfig.json`;
  `yarn.lock`. **yarn.lock note:** the upstream lockfile hunk has ambiguous context (every plugin entry looks the
  same) and, 43 lines off at this base, `git apply` put the logical-assignment line under the wrong package (yarn then
  refused it under `--immutable`). The yarn.lock part of reference.patch is therefore the diff `yarn install`
  (offline) itself produces after the two manifest changes: the same two added lines, under the right entries.

## Image

- `FROM mutu-bench/agent` (node 24.23). Builder stage: `git init` + `git fetch --depth 1 origin <base>` (with
  retries; a first attempt with a blobless clone died on a network drop while fetching blobs one batch at a time),
  then a **work-tree checkout** of the base into /export (`git --work-tree=/export checkout <base> -- .`), so
  `export-ignore` files are kept; the list of upstream-tracked paths is compared with the new index after
  `git add -A`: 0 tracked paths are ignored by the repo's .gitignore (none had to be force-added). One `base` commit
  (author `bench`, fixed date), owned by `agent`, no remotes or tags.
- Yarn 4.17.0 from the repo (`yarnPath`), `CI=true yarn install --immutable` (CI skips the husky hook setup of the
  root postinstall). The yarn global cache (`~/.yarn/berry/cache`, 82 MB) stays in the image and
  `YARN_ENABLE_NETWORK=0` is set, so `yarn install` works offline (checked: with the reference's two manifest
  changes it relinks and updates yarn.lock with no network).
- `make build` once (every package's lib/, generated helpers, transform-runtime dist, @babel/standalone).
  Workspace clean after the build. task-check note lists ignored untracked paths: lib/, node_modules/, dts/,
  `.yarn/install-state.gz`, tsbuildinfo, generated runtime helpers: all build outputs.
- Size 0.95 GB. Build ≈ 4 min from a warm agent image (fetch 30 s, yarn install 70 s, make build 77 s).
- The repo ships `AGENTS.md` (upstream contributor instructions) and `AI_POLICY.md`; left as is.
- Dependencies: the root devDependencies pull published Babel 8 packages from npm (`@babel/core` 8.0.1,
  `@babel/preset-env` 8.0.1, and through them `plugin-transform-block-scoping` 8.0.7, `-spread` 8.0.5,
  `-logical-assignment-operators` 8.0.1, `-exponentiation-operator` 8.0.1, `@babel/helpers` 8.0.7). These are the
  versions the base lockfile resolves (published before the base) and they contain the bugs (#18355 and #18512
  were reported against exactly spread 8.0.5 and logical-assignment 8.0.1). The leak scan checks that every copy of
  these packages in node_modules and in the yarn cache is a version the base lockfile resolves.

## Statement (prompt.md)

The three issues, one section each, in the order of the bundle. Edits, verbatim:

Problem 1 (#18369):
- Removed issue-template noise: `### 💻`, `- [ ] Would you like to work on a fix?`, `### Configuration file name`
  `_No response_`, `### Possible solution` `_No response_`, `### Environment` `7.29.`.
- **Corrected the expected behaviour.** The issue says `They should log \`0\` but they log \`1\`.` for both snippets,
  but for the second snippet that is wrong twice: natively it logs `1` (the fixer pointed this out in the issue
  thread: "for the second snippet the spec result should be 1 not 0. Since the update runs in the next iteration's
  copy of i"), and Babel logs `2`. The PR's exec fixture `for-update-closure` asserts `[1, 2]`. Measured on the base
  image: native `0` / `1`, Babel `1` / `2`. Replaced by: "Closures created in the loop's test or update expression
  should capture the per-iteration binding of `i`, exactly as when the code runs natively. Natively the first
  snippet logs `0` and the second logs `1` (the update expression runs in the next iteration's copy of `i`, so the
  closure sees the incremented value). After Babel, every closure shares one binding: the first snippet logs `1` and
  the second logs `2`."
- `This is similar to https://github.com/babel/babel/pull/18195, which fixed this case:` →
  `This is similar to an earlier fix, which made this case work:` (link removed; the example is kept).

Problem 2 (#18355):
- Removed: `The same class of evaluation-order failure in parenthesized optional calls is covered by the failing
  \`parenthesized-call-argument-evaluation\` test in #18317; its fix attempt #18298 was closed without being merged.`
  (other PRs/tests by number).
- Removed versions and npm steps (offline, and they name release numbers): `Reproduced on Node 26.12.0 with Babel core
  8.0.7 / transform-spread 8.0.5 and core 7.29.7 / transform-spread 7.29.8.`; ` per version` (twice); `In an empty
  directory, `; the `npm install --save-exact @babel/core@8.0.7 @babel/plugin-transform-spread@8.0.5` block; `This
  prints` → `` `node reproduce.mjs` prints ``; `Also reproduced with \`@babel/core@7.29.7\` and
  \`@babel/plugin-transform-spread@7.29.8\`.`
- The issue's own diagnosis sentence ("The generated call is `method.apply(void 0, ...)`. Reading `.apply` from
  `null` throws before the argument expression runs.") is kept: it describes the symptom/output, not where or how
  to fix (the PR's fix is a new runtime helper, not visible from it).

Problem 3 (#18512):
- **Removed the whole `### Possible solution` section** (it names both plugins' `t.isMemberExpression` checks with
  source links and the `@babel/helper-skip-transparent-expression-wrappers` fix).
- Removed versions/npm/environment: `With Babel 8, ` ; `Complete output with Babel 8.1.0:` → `Complete output:`;
  `In an empty directory, save` → `Save`; `Run with Node.js 26.13.0:` → `Then:` and the `npm init -y` / `npm install
  --save-exact ...` lines; the `### Environment` section (Node/npm/macOS and the version table).
- `Related: [#7604](...) fixed computed-key reuse for ordinary JavaScript member targets. That case still works; the
  reproduction here requires a TypeScript wrapper around the target. #18347 is the same kind of problem in the
  \`super\` transform: an assertion around \`super.m\` in a call is treated as a plain read, and the call loses its
  receiver.` → bullet `Computed-key reuse for ordinary JavaScript member targets works; the reproduction here requires
  a TypeScript wrapper around the target.` (links and the #18347 analogy, which hints at the cause, removed).
- The issues' "drafted with the help of LLMs" notes are kept (as BB5 kept its equivalent).

Added: the opening paragraph (three bugs, fix all; hidden regression tests compile small programs with the named
plugins and check runtime behaviour, plus the existing tests; "Exact output text is not compared, so
expected-output fixtures (`output.js`) may be regenerated where your change alters the generated code."). Nothing
about the fix was added.

## Hidden tests (`hidden/tests`, `hidden.txt`, `guards.txt`)

Babel fixtures are either exact-output (`input.js` + `output.js`) or runtime (`exec.js`/`exec.ts`: compiled with the
fixture's plugins, then run with `expect`). Exact output is unfair to other correct fixes (#18490 changed 15 existing
output fixtures: 13 spread, 1 optional-chaining, 1 regenerator), so **only exec fixtures are used**. Each fixture folder is copied with
its own `options.json` where it has one; the two new `transparent-expr-wrappers` suites of #18527 bring their suite
`options.json` (`[plugin, transform-typescript]`).

Kept as hidden (all fail on the base, pass with the reference):
- P1-18369 (8, from #18371, block-scoping `general/`): `for-test-closure`, `for-update-closure`,
  `for-test-update-closure-mutation`, `for-test-update-closure-continue`, `for-test-closure-shadowed-in-body`,
  `for-test-closure-function-in-switch`, `for-test-closure-function-in-body-reassigned`,
  `for-test-closure-await-in-test`. All are closures in the test/update expression observing the per-iteration
  binding (with break/continue, shadowing, function declarations, await); expectations are native semantics.
- P2-18355 (1, from #18490): `spread/nullish-callee-evaluation-order` (plain and member call with a null callee:
  the argument runs, then TypeError), exactly the issue's two cases.
- P3-18512 (2, from #18527): `transparent-expr-wrappers/ts-exec` of logical-assignment (`!`, `as`, `<any>…!`, `||=`,
  `&&=`, `??=`, effectful receiver) and of exponentiation (`!`, `as`, effectful receiver): every case is in the issue.

Guards (PR exec fixtures that already pass on the base; must keep passing, a failure counts as a regression):
`for-test-closure-function-in-body-exec`, `for-test-closure-not-mutated`, `for-test-update-closure-const` (#18371),
`spread/call-spread-helper-context` (#18490: the receiver is kept for a member call with impure spread arguments).

Dropped:
- All `output.js`/`input.*` fixtures of the three PRs (exact output): #18371 `for-test-closure`, `for-update-closure`,
  `for-test-update-closure-mutation`, `for-test-closure-function-in-body` outputs; #18490 `call-context/*` and the 15
  regenerated existing outputs; #18527 `transparent-expr-wrappers/{flow-typecast,parenthesized,ts-assertions,ts-non-null,
  ts-default-args}` and `memoise-computed-key-in-default-args/output.js`.
- #18371 `test/loop.skip-bundled.js`: imports `moveCapturingTestAndUpdateIntoBody`, a helper the fix introduces, and
  checks its printed output with inline snapshots. Not rewritable against public behaviour beyond what the exec
  fixtures already check.
- #18527 `exponentiation-operator/memoise-computed-key-in-default-args/exec.js`: fails on the base, but it tests
  plain-JS `o[g()] **= 2` in a default parameter (temp variables cannot be declared there), which the issue does not
  report (the issue is about TypeScript wrappers; it says plain JS targets work). Behaviour outside the statement.

## Grading (`grade.sh`, `evaluate.js`)

1. Test folders (`packages|codemods|eslint/*/test/**`) and `jest.config.ts` reset to the base, extra files there
   removed (`git clean -fdx`), hidden fixtures copied in.
2. If a `package.json` or `yarn.lock` differs from the base: `yarn install --no-immutable` offline (the reference
   needs this: two plugins gain a workspace dependency).
3. Build like `make build-no-bundle`: `BABEL_ENV=development yarn gulp build-dev && yarn gulp build-no-bundle` (mtime
   based, only changed sources recompile; the second pass compiles a regenerated `helpers-generated.ts`, so a new
   helper works even if the candidate did not regenerate it) + transform-runtime `build-dist`.
4. One run of the **whole jest suite** (277 files, ~38,000 tests; ~100 s on 6 workers) with `OVERWRITE=true`: under
   it the fixture runner rewrites `output.js`, stdout/stderr and source-map expectations instead of failing, so
   other correct output is accepted, while exec fixtures, `throws` expectations, compile crashes and every
   non-fixture assertion still count.
5. Second chance: every test file that holds a hidden test, guard or base-passing test that did not pass is run once
   more (`--runTestsByPath`, 2 workers, at most 60 files); a test counts as passed if it passed in either run.
6. `evaluate.js`: hidden pass = the test ran and passed; regression = a guard fails, the build/install fails, or any
   of the 37,851 tests that passed in three base runs (`base_pass.txt`) does not pass, except `excluded.txt`: the 8
   `babel-cli` `--watch` tests (file-system timing; one of them failed in 1 of 3 base runs). Test ids are file +
   describe titles + title (titles with line breaks/lone surrogates normalised).
- The reference makes no base-passing test fail (all its output changes are absorbed by OVERWRITE).
- Time per grade: ~90 s alone, 2.5 to 3.5 min when other graders run on the shared host. `gradeTimeoutMin` 30 (no
  `curveStepMin` needed).

## publicTest

`cd /work && (export BABEL_ENV=development; yarn gulp build-dev && yarn gulp build-no-bundle) > /tmp/build.log 2>&1 &&
yarn jest packages/babel-plugin-transform-block-scoping packages/babel-plugin-transform-spread
packages/babel-plugin-transform-logical-assignment-operators packages/babel-plugin-transform-exponentiation-operator`
(incremental build, then the existing tests of the four plugins: 229 tests, exit 0 in 18 to 43 s on the base). It cannot
detect the bugs (no existing fixture covers them); it does compare exact output, so a correct fix makes some of its
output fixtures fail until they are regenerated (`OVERWRITE=true yarn jest ...`, documented in the repo's
CONTRIBUTING.md). It contains nothing from the hidden tests.

## Leak scan (`leakcheck.sh`)

Markers only the fixes or their tests contain (`moveCapturingTestAndUpdateIntoBody`, `_callSpread`, `"callSpread"`,
`helpers/callSpread`, `skipTransparentExprWrapperNodes(node.left)`, the new fixture folder names, the PR titles);
the two manifests must not already depend on `helper-skip-transparent-expression-wrappers`; every installed or
cached copy of the four plugins and `@babel/helpers` must be a version the base lockfile resolves; no other copy of
the sources, no extra git history. Clean on the image; with the reference applied it reports the leaks (checked).

## Anything the orchestrator should know

- What an arm could still find: the repo's own git-free tree has `CHANGELOG.md` up to v8.0.9 (before the fixes). The
  #18195 init-closure fix mentioned in problem 1 is in `loop.ts` (it is where a developer would look anyway).
- The issue's reproduction scripts import `@babel/core` / the plugins by package name; from /work that resolves to
  the npm copies in node_modules (buggy 8.0.x releases), not the workspace packages. That is the real repository
  layout; Babel developers test via the fixture runner or the workspace `lib/` paths.
- The P1 fix in upstream is large (+142 lines in loop.ts) and has many edge cases; the hidden P1 tests cover them.
