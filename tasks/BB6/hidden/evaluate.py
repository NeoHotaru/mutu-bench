"""BB6 evaluator: parses `cargo test -p arrow-row -p arrow-select` output and prints the RESULT line.

    python3 -I evaluate.py <cargo-output> <base_pass.txt> <build_ok 0|1>

Test ids are "<binary>::<test name>", where <binary> is the crate name of the "Running unittests"
section (arrow_row / arrow_select) or "doctests" for doc tests.
"""
import json
import re
import sys

HIDDEN = {
    "P1-11598": [
        "arrow_row::hidden_bb6::union_rows_follow_requested_sort_order",
        "arrow_row::hidden_bb6::union_selected_dictionary_values_and_nulls",
        "arrow_row::hidden_bb6::unions_inside_structs_and_lists_follow_same_ordering",
        "arrow_row::hidden_bb6::unions_inside_unions_follow_same_ordering",
    ],
    "P2-11834": [
        "arrow_select::hidden_bb6::test_merge_dictionaries_whose_combined_values_overflow_the_key_type",
        "arrow_select::hidden_bb6::test_merge_n_dictionaries_whose_combined_values_overflow_the_key_type",
    ],
}
# Existing tests whose expectations fix PR #11771 changed (they assert that a null Union row keeps
# its type id through a round trip, which no fix of the ordering problem can keep). Their updated
# versions run as hidden_bb6::guard_* regression guards instead.
EXCLUDED = {
    "arrow_row::tests::test_sparse_union_with_nulls",
    "arrow_row::tests::test_dense_union_with_nulls",
}

out_file, base_pass_file, build_ok = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(out_file, encoding="utf-8", errors="replace").read()
status = {}
section = "?"
for line in text.splitlines():
    m = re.match(r"\s*Running unittests src/lib\.rs \(target/[^)]*/deps/(\w+?)-[0-9a-f]+\)", line)
    if m:
        section = m.group(1)
        continue
    if re.match(r"\s*Doc-tests ", line):
        section = "doctests"
        continue
    m = re.match(r"test (.+?) \.\.\. (ok|FAILED|ignored)$", line)
    if m:
        name = m.group(1)
        if section == "doctests":
            name = re.sub(r" \(line \d+\)", "", name)  # line numbers move when lib.rs changes
        key = f"{section}::{name}"
        # a doc test name may occur several times; any failure counts
        if status.get(key) != "FAILED":
            status[key] = m.group(2)

passed = 0
total = 0
by_problem = []
for problem, tests in HIDDEN.items():
    ok = [t for t in tests if status.get(t) == "ok"]
    failing = [t.split("::")[-1] for t in tests if status.get(t) != "ok"]
    passed += len(ok)
    total += len(tests)
    for t in tests:
        print(f"== hidden {problem} {t.split('::')[-1]}: {status.get(t, 'not run')}")
    by_problem.append(f"{problem} {len(ok)}/{len(tests)}" + (f" (fail: {' '.join(failing)})" if failing else ""))

base_pass = [l.strip() for l in open(base_pass_file, encoding="utf-8") if l.strip() and not l.startswith("#")]
hidden_all = {t for ts in HIDDEN.values() for t in ts}
regressions = []
for t in base_pass:
    if t in hidden_all or t in EXCLUDED:
        continue
    if status.get(t) != "ok":
        regressions.append(t)
guards = ["arrow_row::hidden_bb6::guard_sparse_union_with_nulls", "arrow_row::hidden_bb6::guard_dense_union_with_nulls"]
for g in guards:
    if status.get(g) != "ok":
        regressions.append(g)
failed_other = [t for t, s in status.items() if s == "FAILED" and t not in hidden_all and t not in EXCLUDED and t not in regressions]
regressions += failed_other
regression = build_ok != "1" or bool(regressions)
print(f"== suite: {sum(1 for s in status.values() if s == 'ok')} ok, {sum(1 for s in status.values() if s == 'FAILED')} failed; "
      f"{len(regressions)} regressions")
for t in regressions[:25]:
    print(f"   REGRESSION: {t}")

detail = "; ".join(by_problem)
if build_ok != "1":
    detail += "; build failed"
if regressions:
    detail += f"; regressions: {len(regressions)} ({', '.join(t.split('::')[-1] for t in regressions[:3])})"
detail = detail.replace('"', "").replace("\\", "")[:400]
result = {"solved": passed == total and not regression, "passed": passed, "total": total,
          "regression": regression, "detail": detail}
print("RESULT " + json.dumps(result, separators=(",", ":")))
