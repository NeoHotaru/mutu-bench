# F5 validation: simdjson PR #2881 (On-Demand getters for narrow integers and std::float32_t/float64_t)

Validated 2026-12-08. `bash harness/task-check.sh F5` → **TASK-CHECK PASSED** (log: `validation.log`).

```
ok    LF line endings
ok    image builds (mutu-bench/task-f5)
image size: 0.98 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":6,"regression":false,"detail":"hidden 0/6 passed"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":6,"total":6,"regression":false,"detail":"hidden 6/6 passed"}
ok    reference passes (run 1)
ok    reference passes (run 2)
publicTest on base: exit 0 in 3 s
TASK-CHECK PASSED
```

## Source and base

- PR: https://github.com/simdjson/simdjson/pull/2881 by lemire (maintainer), opened 2026-09-24, merged 2026-09-25 as
  squash commit `cbd4e2a0` with no review. One commit, `fad789a0`. No linked issue. The PR body says it was
  "drafted with Claude and reviewed locally".
- Licence: Apache-2.0 / MIT (simdjson).
- **Base = `6913ee1a17a57d23a2e9f458d8e04e96cd43ecab`**, the merge base of the PR with master (the PR commit's
  parent). The squash commit's parent `b04be0e7` is 4 commits later (DOM reverse iteration, prettify benchmark,
  FracturedJson options, serde-style annotations); none touches the On-Demand number getters. The PR diff applies to
  both, and `git diff 6913ee1a fad789a0` equals `git diff b04be0e7 cbd4e2a0`.
- Exported with `git fetch --depth 1` + `git archive` in a builder stage; `/work` has one `base` commit (bench,
  2026-01-01).
- `reference.patch` = `git diff 6913ee1a fad789a0 -- include/` (6 header files, +480/-44). Left out: `doc/basics.md`
  (docs) and the two test files (hidden).

## Image (`mutu-bench/task-f5`)

- `std::float32_t` / `std::float64_t` need C++23 `<stdfloat>`, i.e. GCC >= 13; bookworm has GCC 12. GCC **14.3.0** is
  copied from the official `gcc:14-bookworm` image (pinned by digest) into `/opt/gcc-14` without Go, Fortran and man
  pages, put first on `PATH`, `CC`/`CXX` set, `/opt/gcc-14/lib64` in `ld.so.conf`. A build step proves
  `#include <stdfloat>` + `std::float32_t` compile and run. cmake 3.25 from bookworm.
- `/work/build`: `cmake -DSIMDJSON_DEVELOPER_MODE=ON -DSIMDJSON_CXX_STANDARD=23 -DSIMDJSON_COMPETITION=OFF
  -DSIMDJSON_GOOGLE_BENCHMARKS=OFF`, fully built (`cmake --build build -j6`, ≈ 5 min). `build/` is git-ignored
  (`/build*/`), the workspace is clean. Competition and Google-benchmark targets are off because they download other
  JSON libraries at configure time.
- CPM's three downloads (counters v3.1.0, cxxopts, simdjson-data) sit in `CPM_SOURCE_CACHE=/opt/cpm-cache`, so a new
  build directory also configures offline.
- On the base, in this configuration, `ctest` runs **137 tests, all pass** (≈ 72 s with `-j6`).
- Size: 0.98 GB content (3.71 GB on disk incl. the 2.9 GB agent base). Cold build ≈ 5 min 40 s.

## Prompt (`prompt.md`)

Rewritten from the PR description as a feature request.

Removed (implementation details or PR meta):
- "Each one calls `get_uint64()` or `get_int64()` and range-checks the result." (kept only the observable rule: a
  negative number on an unsigned getter is `INCORRECT_TYPE` "as for `get_uint32()`").
- "The copied 32-bit checks now go through one helper, `narrow_integer`."
- "`get_float32()` parses with `get_float()` and converts to `std::float32_t` … `get_float64()` is `get_double()`
  converted to `std::float64_t`." (kept as behaviour: same value and errors as `get_float()` / `get_double()`).
- "A static assert requires `float` to be binary32 and `double` to be binary64 when those getters are compiled."
- "The generic C++20 floating-point deserializer only special-cased `float`. `std::float32_t` went through
  `get_double()` and was rounded twice. `get<std::float32_t>()` and that deserializer now use the binary32 path."
  (kept as the requirement that `simdjson::deserialize` and `get<std::vector<std::float32_t>>()` give the nearest
  binary32 value, plus "Today such a value is rounded twice").
- Type-of-change checklist, "How to verify / test" (names the test files and their cases), compiler matrix, links,
  the AI-drafting note.

Added (facts the hidden tests need):
- The list of the six classes (`value`, `document`, `document_reference` and their `simdjson_result` wrappers) and the
  return types `simdjson_result<uint8_t>` etc. (the PR says "on value, document, document_reference and their
  simdjson_result wrappers").
- "a value that is not an integer (a number such as `1.0` or `1e2`, a string, a boolean, `null`, an array, an
  object) is `INCORRECT_TYPE`" — the PR says the getters behave like the 32-bit ones; the examples make it explicit.
- "Define the macros `SIMDJSON_SUPPORTS_FLOAT32_T` and `SIMDJSON_SUPPORTS_FLOAT64_T` to `1` when these getters are
  available and to `0` otherwise, so that user code can test them with `#if`." The PR names the macros; the value 1 is
  from its `doc/basics.md` change. Needed because the hidden float tests are inside `#if SIMDJSON_SUPPORTS_FLOAT32_T`.
- "Build and checking": `/work/build` is C++23 with GCC 14.3; hidden tests are built in that configuration and the
  existing `ctest` suite must keep passing.

## Hidden tests and grading

- Hidden files: the PR's versions of `tests/ondemand/ondemand_number_tests.cpp` (adds `get_uint16_values`,
  `get_int16_values`, `get_uint8_values`, `get_int8_values`) and `tests/ondemand/ondemand_float_tests.cpp` (adds
  `float32_getters`, `float64_getters`). **Changed by me:** only `run()` in each file. Upstream chains the test
  functions with `&&`, so the first failure hides the rest; the hidden copies run every function and print
  `BENCH-TEST <name> PASS|FAIL`, so each new function is counted on its own (partial credit) and the old functions
  serve as regression guards. Test bodies unchanged. `total` = 6.
- All six fail on the base: the number file does not compile (no `get_uint16` …), the float functions are compiled
  out (`SIMDJSON_SUPPORTS_FLOAT32_T` undefined) and therefore reported missing. All six pass with `reference.patch`.
- `grade.sh`:
  1. Resets `tests/`, `cmake/`, `dependencies/` and `CMakeLists.txt` to the base (`git checkout` + `git clean -fdx`;
     the feature is header-only) and copies the two hidden files in.
  2. Re-configures `/work/build` with the image's options (C++23, `CMAKE_CXX_STANDARD=23`) and rebuilds everything
     with `make -k`.
  3. Runs the two hidden binaries (only if `make` reported them built in this run) and reads the `BENCH-TEST` lines:
     a hidden function counts only if it printed `PASS`; any old function of these files that does not print `PASS`
     is a regression.
  4. `ctest -j6` over the other 135 tests (all pass on the base); any failure, or fewer than 135 tests run, is a
     regression.
- Grader runtime: ≈ 7 min with the reference (full rebuild after a header change ≈ 5 min + ctest), ≈ 4.7 min on the
  base. `gradeTimeoutMin` 40.

Extra checks with `grade-patch.sh`:

| patch | result |
|---|---|
| empty (base) | solved false, 0/6, no regression |
| `reference.patch` (×3: task-check ×2 + once by hand) | solved true, 6/6, 135/135 ctest |
| reference with the float macros forced to 0 (integer getters only) | solved false, 4/6 (float functions missing) |

The tests are deterministic (no timing, no randomness, no threads), so no flakiness checks beyond these runs.

## publicTest

`cd /work/build && cmake --build . -j6 --target ondemand_number_tests ondemand_float_tests && ctest -R
'^ondemand_(number|float)_tests$' --output-on-failure` → exit 0 in 3 s on the base. It runs the existing number and
float tests (the files the hidden tests extend); it cannot detect the missing feature.

## Leak scan (`hidden/leakcheck.sh`)

- Image-wide: `SIMDJSON_SUPPORTS_FLOAT32_T`, `SIMDJSON_SUPPORTS_FLOAT64_T`, `float32_getters`, `float64_getters`,
  `get_uint16_values`, `check_narrow_integer`, `SIMDJSON_NARROW_GETTER`, the PR title.
- In `/work /opt /home /tmp /usr/local`: `get_uint16`, `get_int16`, `get_uint8`, `get_int8`, `get_float32`,
  `get_float64`, `narrow_integer` (glib and libcbor headers elsewhere in the system have a `get_uint16`).
- No `simdjson.h`, `value-inl.h` or `libsimdjson*` outside `/work`, no simdjson Debian package, single commit, and
  the CPM cache holds only counters, cxxopts, simdjson-data and CPM itself.
- Verified it fires on the applied reference patch and on a copy of a hidden test file in `/home/agent`. Clean image:
  `leakcheck F5: clean`.

## Residual hints an arm could find

- `include/simdjson/internal/fast_float.h` (base code) already tests `__STDCPP_FLOAT32_T__` and uses
  `std::float32_t`; `build/singleheader/` is the base amalgamation. Natural context, not part of the fix.
- The existing `get_uint32()` / `get_int32()` and `get_float()` paths are the obvious templates.
- `singleheader/simdjson.h` in the repo is the released amalgamation of the base; the prompt says it need not be
  regenerated (the PR did not either).

## Doubts

- The PR had no review and its change is repetitive (four integer types and two float types on six classes). The
  difficulty comes from the number of access paths (`value`, `document`, `document_reference`, the three
  `simdjson_result` wrappers, `get<T>()`, `get(T&)`, the C++20 deserializer) and from C++23 `<stdfloat>` details.
- PR authored with AI assistance (stated in its body).
- A full rebuild after any header change takes ≈ 5 min on 6 CPUs; agents can build single targets instead.
