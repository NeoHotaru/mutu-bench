#!/usr/bin/env python3
"""Summarise a solution's AHC074 results on the official system-test inputs (no human ranking).

    rank.py --runs RUNS.json --n N [--features FEATURES.csv --input-csv input.csv]

AHC074 ranked contestants per test case by a rank score (round(1e9 * (1 - r / n_submit)) inside each division),
which needs every contestant's absolute score on every test. AtCoder has not published those per-test results
(https://img.atcoder.jp/ahc_standings/ahc074/result.csv: 403 when this task was built), so this task gives NO
human rank or performance: rank, of, percentile, performance and relScore are null, and the task is for
comparisons between benchmark arms only.

What it reports: the absolute score 2KE + T of every test (lower is better). A failed test (illegal output,
protocol error, a limit exceeded, crash) counts as the worst score a legal output can get, 4KR = 786432
(E = R incorrect orders and T = 2K operations for each of them), so failing never pays off in the sum.
rawScore = sum over the N tests with that rule; the detail line also gives the mean of the valid tests.
A `SCORES [...]` line (per-test absolute scores in seed order, null = failed) comes before RESULT so that the
contest's per-test rank rule can be applied across runs later.
"""
import argparse
import csv
import json
import sys

K, R = 192, 1024
WORST = 4 * K * R  # 2K * E + T with E = R and T = 2K * R


def check_features(features_csv, input_csv, n):
    """The regenerated inputs must match the features recorded when the task was built (gen -v)."""
    with open(features_csv) as f:
        got = [r for r in csv.reader(f)][1:]
    with open(input_csv) as f:
        want = [r for r in csv.reader(f)][1:]
    bad = [g[0] for g, w in zip(got, want[:n]) if g[1:] != w[1:]]
    if len(got) != n or bad:
        return "regenerated inputs differ from the recorded input.csv (%d rows, mismatches %s)" % (len(got), bad[:5])
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--runs", required=True)
    ap.add_argument("--n", type=int, required=True)
    ap.add_argument("--features")
    ap.add_argument("--input-csv")
    a = ap.parse_args()

    def fail(detail):
        print("RESULT " + json.dumps({"solved": False, "passed": 0, "total": a.n, "regression": False,
                                      "error": detail, "detail": detail}, separators=(",", ":")))
        sys.exit(0)

    if a.features:
        err = check_features(a.features, a.input_csv, a.n)
        if err:
            fail("JUDGE ERROR: " + err)
    runs = json.load(open(a.runs))
    rows = {int(r["name"]): r for r in runs["rows"]}
    if sorted(rows) != list(range(a.n)):
        fail("JUDGE ERROR: runner returned %d of %d tests" % (len(rows), a.n))
    ok = [rows[i]["status"] == "OK" for i in range(a.n)]
    valid = [rows[i]["score"] for i in range(a.n) if ok[i]]
    raw = sum(valid) + WORST * (a.n - len(valid))
    counts = {}
    for i in range(a.n):
        counts[rows[i]["status"]] = counts.get(rows[i]["status"], 0) + 1
    s = runs["summary"]
    detail = ("%d tests (%s); absolute score 2KE+T, lower is better: sum %d (failed tests count %d), mean %.1f per "
              "test, mean of the valid tests %s; no human ranking (per-test human results not published); "
              "max cpu %.2fs; %d parallel%s, %.0f s") % (
        a.n, ", ".join("%s %d" % kv for kv in sorted(counts.items())), raw, WORST, raw / a.n,
        "%.1f" % (sum(valid) / len(valid)) if valid else "-", s["maxCpu"], s["jobs"], " pinned" if s["pinned"] else "",
        s["seconds"])
    print("SCORES " + json.dumps([rows[i]["score"] if ok[i] else None for i in range(a.n)], separators=(",", ":")))
    print("RESULT " + json.dumps({
        "solved": all(ok), "passed": sum(ok), "total": a.n, "regression": False,
        "rawScore": raw, "relScore": None, "rank": None, "of": None, "percentile": None, "performance": None,
        "detail": detail,
    }, separators=(",", ":")))


if __name__ == "__main__":
    main()
