# AH13 validation: jackson-databind, bundle of 2 advisories

Validated 2026-12-08. `bash harness/task-check.sh AH13` → **TASK-CHECK PASSED** (log: `validation.log`, run
started 17:07 UTC, after the last harness edit).

```
ok    LF line endings
ok    image builds (mutu-bench/task-ah13)
image size: 1.01 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":5,"regression":false,"detail":"hidden 0/5 passed; regressions 0/3474"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":5,"total":5,"regression":false,"detail":"hidden 5/5 passed; regressions 0/3474"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":5,"total":5,"regression":false,"detail":"hidden 5/5 passed; regressions 0/3474"}
ok    reference passes (run 2)
publicTest on base: exit 0 in 87 s
TASK-CHECK PASSED
```

Flakiness check: the reference graded 3 more times with `harness/grade-patch.sh AH13 tasks/AH13/reference.patch`,
each `{"solved":true,"passed":5,"total":5,"regression":false,"detail":"hidden 5/5 passed; regressions 0/3474"}`.

## Sources and licence

- Advisories (published 2026-09-30): GHSA-wv8q-qhhj-9h54 (retains every unknown raw type id: unbounded
  `TypeDeserializerBase._deserializers`), GHSA-cxp5-3px4-pw24 (quadratic forward-reference completion in
  `@JsonIdentityInfo` collections/maps). Both kept.
- Repository: https://github.com/FasterXML/jackson-databind, Apache-2.0.
- Fix: consecutive commits on branch `2.18` (merged forward to 2.19–2.22): `2870d1d6` (2026-09-14, wv8q,
  `TypeDeserializerBase.java`) and `37ad9b81` (2026-09-15, cxp5, `CollectionDeserializer.java`,
  `MapDeserializer.java`). Released as 2.18.11 (and 2.21.7, 2.22.3, 3.1.7, 3.2.3 on other lines).
- Base: `f3c95dcf` = parent of `2870d1d6`, version `2.18.11-SNAPSHOT`.
- `reference.patch` = `git diff f3c95dcf 37ad9b81 -- src/main` (3 files, the release-notes changes left out).

## Image (`build/Dockerfile`)

- `FROM mutu-bench/agent`; OpenJDK 17 + Maven 3.8.7 (Debian bookworm). Export by `git checkout` of the base
  into a fresh directory; one `base` commit.
- The base's parent POM `com.fasterxml.jackson:jackson-base:2.18.11-SNAPSHOT` is no longer published (the
  snapshot repository has no 2.18.11-SNAPSHOT metadata any more). The released `jackson-base-2.18.11.pom` is
  installed into `~/.m2` under the version `2.18.11-SNAPSHOT` (only a `<version>` line inserted; parent
  `jackson-bom` 2.18.11). Through it, jackson-core and jackson-annotations come as the 2.18.11 releases (they
  carry no databind code). `/work` is untouched.
- `mvn test-compile` and one surefire run with the network at build time; afterwards everything runs with
  `mvn -o` (checked with `--network none`). `target/` (compiled base) is git-ignored; workspace clean.
- `~/.m2` contains `jackson-databind` 2.16.1 (a dependency of `central-publishing-maven-plugin` 0.8.0): an
  older release that has neither fix; allowed explicitly by the leak scan, any other version fails it.
  It also contains the `jackson-bom`/`jackson-core`/`jackson-annotations` 2.18.11 releases (no databind code).
- Size 1.01 GB, build ≈ 6–7 min (Maven downloads + compile).

## Prompt (`prompt.md`)

Framing: two advisories, fix both, keep existing public and protected classes, methods and fields working,
hidden regression tests + existing suite.

Removed (verbatim):
- wv8q: "The affected path is `TypeDeserializerBase._findDeserializer()`."; "The behavior is runtime-confirmed in
  jackson-databind 2.22.1 and 3.2.1. Current 2.22 and 3.2 source branches retained the unbounded
  `_deserializers` map and per-raw-ID cache write when rechecked. The earlier affected floor has not been
  established, patched versions are: 2.18.11, 2.21.7, 2.22.3, 3.1.7 and 3.2.3."; the whole "Suggested
  correction: …" paragraph (three fix strategies and the regression to write); "Requested credit: …";
  "On affected 2.x and 3.x versions" → "On affected versions".
- cxp5: "`CollectionDeserializer.CollectionReferringAccumulator.resolveForwardReference()` and the corresponding
  map implementation" → "collection and map deserialization"; the version paragraph ("runtime-confirmed in
  2.5.0, 2.22.1, and 3.2.1 … patched versions are …"); the "Suggested correction: …" paragraph;
  "Requested credit: …".
- Kept: the Summary's `TypeDeserializerBase._deserializers` and the PoC's "Inspect
  `TypeDeserializerBase._deserializers` after the run" (the hidden tests read that field, and the advisory uses
  it to define the problem).

Added (verbatim), wv8q "Required behaviour (stated for this task)": "However many distinct type IDs a type
deserializer sees, and whichever fallback handles the unknown ones (`defaultImpl`,
`DeserializationFeature.FAIL_ON_INVALID_SUBTYPE` disabled, or a `DeserializationProblemHandler`),
`TypeDeserializerBase._deserializers` must never hold more than 1,000 entries." (1,000 = upstream's new
`MAX_CACHED_TYPE_IDS`; the tests need a number.)

## Hidden tests (`hidden/src`, copied over `src/` at grading)

5 hidden tests (`hidden_tests.txt`), all fail on the base, all pass with `reference.patch`:

| advisory | test | source |
|---|---|---|
| cxp5 | `objectid/ForwardReferenceResolutionOrder6204Test::reverseOrderResolutionInCollection`, `::reverseOrderResolutionInMap` | verbatim upstream. Deterministic: counts `equals()` calls on the id class (base: 2,003,000 for N=2000, limit 40,000), no timing. |
| wv8q | `jsontype/impl/TypeIdCacheGrowthTest::unknownTypeIdsWithDefaultImplBounded`, `::unknownTypeIdsWithoutFailOnInvalidSubtypeBounded`, `::unknownTypeIdsFromProblemHandlerBounded` | rewritten from upstream `TypeIdCacheGrowthTest` + `UnknownTypeIdCachingTest`: 5,000 distinct unknown ids through `_findDeserializer()` for each fallback kind, then `_deserializers.size() <= 1000`; the fallback deserializer is still returned and a known id still resolves to its own type. Base: 5000/5000/5001 entries. |

Guards (pass on the base; in `base_pass.txt`): `ForwardReferenceResolutionOrder6204Test::orderRetainedWithInterleavedReferences`,
`::repeatedReferencesToSameId` (verbatim), `jsontype/UnknownTypeIdCachingTest::unknownIdsWithDefaultImpl`,
`::unknownIdsWhenNullifying` (trimmed upstream: unknown ids still fall back to `defaultImpl`/null, and a known
type id is still resolved only once, i.e. still cached).

Dropped from upstream (all pin upstream's particular caching policy rather than the advisory's property):
- `TypeIdCacheGrowthTest::resolvedTypeIdCacheIsBounded` and `::overlongTypeIdsNotCached` use the new constants
  `MAX_CACHED_TYPE_IDS`/`MAX_CACHED_TYPE_ID_LENGTH` and check clear-when-full and a 256-char length cut-off
  (neither is in the advisory).
- `::unknownTypeIdsWithDefaultImplCached` and `UnknownTypeIdCachingTest::cachingOfUnknownIdsWithDefaultImpl`'s
  "a repeated unknown id is resolved only once" pass on the base and would fail a valid fix that stops caching
  unknown ids (one of the advisory's own suggested corrections).
- `::unknownTypeIdsWithoutFailOnInvalidSubtypeNotCached`, `::unknownTypeIdsFromProblemHandlerNotCached` and
  `UnknownTypeIdCachingTest::noCachingOfUnknownIdsWhenNullifying` require *zero* cached entries / re-resolution
  on every read (upstream's reason: reader-configuration-dependent answers must not be cached, a separate
  correctness point); replaced by the bounded versions above. The "handler answer must not leak to a reader
  without the handler" assertion is dropped for the same reason.

Fairness check: an alternative wv8q fix that never caches ids that did not resolve (`return deser;` in the
unknown branch) passes all 5 hidden tests and the guards (plus the 367 tests of `jsontype/**`).

## Grading (`hidden/grade.sh`, `hidden/evaluate.py`)

1. `git checkout <base> -- src/test src/test-jdk11 src/test-jdk17 src/test-jdk21 pom.xml .mvn` and
   `git clean -fdx` there.
2. Copy `hidden/src` over `src/`.
3. One offline `mvn -o test` (`-Dmaven.test.failure.ignore=true`; surefire runs classes 4 in parallel as the
   POM configures). A candidate that does not compile yields no reports → `solved:false`, `regression:true`.
4. `evaluate.py` reads `target/surefire-reports/TEST-*.xml`: hidden = the 5 ids; regression = any of the 3474
   tests in `base_pass.txt` (passed in all 3 offline base runs; no flaky test seen) that does not pass after one
   rerun of the affected classes.

Runtime ≈ 3–4 min per grade (suite 3479 tests ≈ 150 s, incl. compilation). `gradeTimeoutMin` 30.

## publicTest

`cd /work && mvn -o -B -Dtest='com/fasterxml/jackson/databind/objectid/**,com/fasterxml/jackson/databind/jsontype/**' test`
(418 tests, 87 s incl. compilation, exit 0 on the base). It does not detect either bug.

## Leak scan (`hidden/leakcheck.sh`)

Greps the image for `MAX_CACHED_TYPE_IDS`, `MAX_CACHED_TYPE_ID_LENGTH`, `databind#6203`, `databind#6204`,
`_unresolvedById`, the fix commit subjects, the hidden test class names and the advisory ids; compiled fix
classes under `/work/target`; any `jackson-databind` version in `~/.m2` other than 2.16.1, or any other
`jackson-databind*.jar`; `/work/pom.xml` still `2.18.11-SNAPSHOT`; release notes without `#6203`. Clean.

## Residual hints

- `release-notes/VERSION-2.x` ends at the #6185 entry (no mention of either fix).
- The Maven repository shows that jackson 2.18.11 releases exist (bom/core/annotations), which says nothing
  about the fix.
- The upstream fix commit message credits "w/ Claude code" for an unrelated earlier entry; irrelevant here.
