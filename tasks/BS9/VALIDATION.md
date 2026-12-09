# BS9 validation: jackson-core issue #1849

Validated 2026-12-08. `bash harness/task-check.sh BS9` → **TASK-CHECK PASSED** (log: `validation.log`).

## Source, licence and base

- Issue: https://github.com/FasterXML/jackson-core/issues/1849, opened 2026-11-30 by an outside reporter
  (yppp). Fix: PR #1850 by another contributor (akasakariko), squash-merged into `3.x` on 2026-12-03 as
  `c5e2707d08144a3653bc464a47d858f193803110` (the maintainer added two commits during review).
- Recency: no other PR or public patch for #1849 (searched PRs for "1849" and "keyword" since 2026-06); the
  issue and fix are from 2026-11-30 / 2026-12-03, after the cutoff window start (2026-09-07).
- Base: `67c8f2942eee09a12a08f91f2cdb9c5948131539`, the parent of `c5e2707d` (branch 3.x, 3.4.0-SNAPSHOT).
  Licence: Apache-2.0.
- Exported with a work-tree checkout in a builder stage (no tracked file is ignored locally: "force-added 0"),
  then `git init` + one `base` commit (author `bench`, 2026-01-01).
- `reference.patch` = the PR's only non-test code file, `src/main/java/tools/jackson/core/json/async/
  NonBlockingUtf8JsonParserBase.java` (+67/−41). Left out: `release-notes/CREDITS` and `release-notes/VERSION`.

## Image

- `FROM mutu-bench/agent`; OpenJDK 17 (Debian bookworm, the project's baseline JDK), Maven 3.9.11 through the
  repo's own wrapper `./mvnw` (the repo's CLAUDE.md asks for it). The parent pom
  `tools.jackson:jackson-base:3.4.0-SNAPSHOT` comes from the Central snapshot repository at build time
  (pom only: plugin and dependency versions, no Jackson code); jackson-core itself has one compile dependency
  (fastdoubleparser 2.0.1) and JUnit 5 / AssertJ for tests.
- Build: `./mvnw test-compile`, one full test run (2423 tests, 0 failures, 7 skipped), one offline run
  (`-o`), surefire reports removed, workspace clean. `MAVEN_OPTS=-Xmx2g`.
- Size **1.00 GB**. Build time 9 min 13 s (cold, on the loaded host; the full test run is most of it).
- Offline: every grading run uses `--network none` and `./mvnw -o`.

## Prompt (`prompt.md`)

The issue text under a one-line framing and the sentence that hidden regression tests and the existing tests
check the work. Edits:

- Removed: "Tested on master (3.3-SNAPSHOT, commit f4922d0) with JDK 21" → "Tested on the current
  development branch with JDK 21" (version and commit id).
- Removed: the issue comment ("I'd like to work on this").
- Added (maintainer note, from the PR description, needed by the hidden test `nonStdNumberFollowedByStructure`
  which the issue does not mention): "the non-standard numeric tokens accepted with
  `JsonReadFeature.ALLOW_NON_NUMERIC_NUMBERS` (`NaN`, `Infinity`, `-Infinity`, ...) have the same problem in the
  non-blocking parsers (for example `[NaN[1]]` should give `START_ARRAY`, `VALUE_NUMBER_FLOAT`, then the "was
  expecting comma to separate Array entries" error, as with the blocking parsers). Both the `byte[]` and the
  `ByteBuffer` non-blocking parsers must behave like the blocking ones, for any feed chunk size."
  The PR description itself says "the same check in `_finishNonStdToken()` affected `NaN` and `Infinity`"; the
  method name was not copied.

## Hidden tests

From the fix commit (files in `hidden/src/test/java/...`, copied over the reset `src/test` at grading):

| test | base | reference |
|---|---|---|
| `AsyncKeywordTerminator1849Test::keywordFollowedByStructureAtRoot` (`true[1]`, `null[]`, `false{}`, `true{}` at root, every chunk size, byte[] and ByteBuffer) | fail | pass |
| `AsyncKeywordTerminator1849Test::keywordFollowedByStructureInContainer` (`[true[1]]`, `[null[]]`, `{"a":true[1]}` → token, then the "was expecting comma" error) | fail | pass |
| `AsyncNaNHandlingTest::nonStdNumberFollowedByStructure` (`[NaN[1]]`) | fail | pass |

Dropped: `AsyncKeywordTerminator1849Test::keywordFollowedByNonAscii`. It tests a second, separate change the
maintainer added during review: a multi-byte UTF-8 character right after a keyword (`trueé`) must not end the
token, and the error must name the token without the raw bytes (`Unrecognized token 'true':`, with
`_finishErrorToken` cut at the first non-ASCII byte). That is a pre-existing signed-byte problem the issue does
not report, and the exact token text in the error is a choice other correct fixes need not make. The test file
keeps its now-unused `F_NON_STD` field (harmless).

The error messages checked by the kept tests ("was expecting comma to separate Array/Object entries") are the
parser's existing messages and are quoted in the issue.

## Grading

`hidden/grade.sh`: resets `src/test`, `pom.xml`, `.mvn`, `mvnw` to the base (and removes files the candidate
added there), copies the hidden tests in, runs the whole suite once offline (`./mvnw -o test` with
`-Dmaven.test.failure.ignore`), then `evaluate.py` (surefire XML) checks the 3 hidden tests and the regression
baseline. `hidden/base_pass.txt` = the 2416 tests that passed in each of 3 offline base runs with the hidden
files present (all non-skipped tests except the 3 hidden ones; identical in all 3 runs). Base-passing tests
that fail are rerun once by class (flaky guard). One grade takes about 4–5 minutes on the loaded host.

## publicTest

`./mvnw -o -B -Dtest='tools/jackson/core/unittest/json/async/**,tools/jackson/core/unittest/async/**' test`:
the existing async parser tests. They pass on the base and cannot detect the bug (no existing test feeds a
keyword followed directly by `[` or `{`).

## task-check

```
ok    LF line endings
ok    image builds (mutu-bench/task-bs9)
image size: 1.00 GB
note: ignored, untracked paths in /work (make sure none is tracked upstream): target/
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":3,"regression":false,"detail":"hidden 0/3 passed; regressions 0/2416"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":3,"total":3,"regression":false,"detail":"hidden 3/3 passed; regressions 0/2416"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":3,"total":3,"regression":false,"detail":"hidden 3/3 passed; regressions 0/2416"}
ok    reference passes (run 2)
publicTest on base: exit 0 in 57 s
TASK-CHECK PASSED
```

`target/` is the Maven build output (ignored upstream, not tracked). One more reference grade before task-check
(`grade-patch.sh`): solved 3/3, 0 regressions, so 3 of 3 reference grades pass; the tests are deterministic.
Image disk usage (unpacked + content) is 3.49 GB.
