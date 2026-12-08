#!/usr/bin/env bash
# F5 grader (simdjson PR #2881: narrow integer and std::float32_t/std::float64_t getters).
# Runs as `agent` in a fresh container, candidate patch already applied to /work, this folder at /grade.
#   hidden tests : 6 test functions added by the PR, in its versions of tests/ondemand/ondemand_number_tests.cpp
#                  (get_uint16_values, get_int16_values, get_uint8_values, get_int8_values) and
#                  tests/ondemand/ondemand_float_tests.cpp (float32_getters, float64_getters); run() rewritten
#                  to run every test function and print "BENCH-TEST <name> PASS|FAIL".
#   regressions  : the other test functions of those two files, and every other ctest test (137 on the base,
#                  all passing), after a full rebuild in C++23 with GCC 14.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":6,"regression":false,"detail":"no /work"}'; exit 0; }
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)
LOG=/tmp/grade; mkdir -p "$LOG"
HIDDEN=(get_uint16_values get_int16_values get_uint8_values get_int8_values float32_getters float64_getters)
export PATH=/opt/gcc-14/bin:$PATH CC=/opt/gcc-14/bin/gcc CXX=/opt/gcc-14/bin/g++ CPM_SOURCE_CACHE=/opt/cpm-cache
unset CXXFLAGS CFLAGS CPPFLAGS LDFLAGS

# 1. Tests and build configuration back to the base (the feature is header-only), untracked files there removed,
#    then the hidden test files in.
RESET=(tests cmake dependencies CMakeLists.txt)
git checkout -q "$BASE" -- "${RESET[@]}"
git clean -fdxq -- "${RESET[@]}"
cp /grade/tests/ondemand/ondemand_number_tests.cpp tests/ondemand/ondemand_number_tests.cpp
cp /grade/tests/ondemand/ondemand_float_tests.cpp tests/ondemand/ondemand_float_tests.cpp

# 2. Configure the existing build directory with the image's options (C++23, so <stdfloat> is available) and
#    rebuild everything, keeping going past errors.
cmake -S . -B build -DSIMDJSON_DEVELOPER_MODE=ON -DSIMDJSON_CXX_STANDARD=23 -DCMAKE_CXX_STANDARD=23 \
  -DSIMDJSON_COMPETITION=OFF -DSIMDJSON_GOOGLE_BENCHMARKS=OFF > "$LOG/cmake.txt" 2>&1 \
  || { tail -20 "$LOG/cmake.txt"; echo 'RESULT {"solved":false,"passed":0,"total":6,"regression":true,"detail":"cmake configure failed"}'; exit 0; }
cmake --build build -j6 -- -k > "$LOG/build.txt" 2>&1
build_exit=$?
echo "== build exit $build_exit"
[ $build_exit = 0 ] || grep -E "error:|\*\*\*" "$LOG/build.txt" | head -15

# 3. Hidden test binaries.
declare -A status
for bin in ondemand_number_tests ondemand_float_tests; do
  exe=build/tests/ondemand/$bin
  if [ -x "$exe" ] && [ "$exe" -nt /grade/tests/ondemand/$bin.cpp ] && grep -q "Built target $bin\$" "$LOG/build.txt"; then
    (cd build/tests/ondemand && timeout 600 ./$bin) > "$LOG/$bin.txt" 2>&1
    echo "== $bin exit $?"
    while read -r _ name st; do status[$name]=$st; done < <(grep -E '^BENCH-TEST [A-Za-z0-9_]+ (PASS|FAIL)$' "$LOG/$bin.txt")
    grep -E '^(FAIL|ERROR|.*[Ff]ailed)' "$LOG/$bin.txt" | head -5
  else
    echo "== $bin: did not build"
    grep -B2 -A6 "tests/ondemand/$bin.cpp.*error" "$LOG/build.txt" | head -20
  fi
done
passed=0
for h in "${HIDDEN[@]}"; do
  st=${status[$h]:-missing}
  echo "  hidden $h: $st"
  [ "$st" = PASS ] && passed=$((passed+1))
  unset "status[$h]"
done
regression=false; regs=""
for name in "${!status[@]}"; do
  [ "${status[$name]}" = PASS ] || { regression=true; regs="$regs $name"; }
done

# 4. Every other ctest test (all pass on the base).
(cd build && timeout 1500 ctest -j6 -E '^(ondemand_number_tests|ondemand_float_tests)$' > "$LOG/ctest.txt" 2>&1)
grep -E "tests passed|tests failed" "$LOG/ctest.txt" | tail -1
failed=$(sed -n '/The following tests FAILED:/,$p' "$LOG/ctest.txt" | grep -oE ' - [^ ]+' | sed 's/ - //' | tr '\n' ' ')
ran=$(grep -oE 'out of [0-9]+' "$LOG/ctest.txt" | tail -1 | grep -oE '[0-9]+')
if [ -n "$failed" ] || [ "${ran:-0}" -lt 135 ]; then
  regression=true; regs="$regs ${failed:-ctest ran ${ran:-0} tests}"
  echo "== ctest failures: $failed"
fi

[ $passed = ${#HIDDEN[@]} ] && [ $regression = false ] && solved=true || solved=false
detail="hidden $passed/${#HIDDEN[@]} passed"
[ $regression = true ] && detail="$detail; regressions:$(echo "$regs" | tr -d '"\' | cut -c1-300)"
echo "RESULT {\"solved\":$solved,\"passed\":$passed,\"total\":${#HIDDEN[@]},\"regression\":$regression,\"detail\":\"$detail\"}"
