#!/usr/bin/env python3
"""Rank a solution's AHC072 system-test results against the contest's human results.

    rank.py --runs RUNS.json --n N --result-csv result.csv --perf rank_performance.csv
            [--features FEATURES.csv --input-csv input.csv]

RUNS.json is runner.py's --json-out (rows named 0000..N-1 = the first N official system-test seeds, in order).
The solution's N raw scores are inserted as a new row into the human per-test results (result.csv: first line
"min,1000000000,...", then one row per contestant with one raw score per system test, negative = failed), every
relative score is recomputed (AHC072 type "min": round(1e9 * MIN / YOUR), MIN over all valid scores including
ours, failed = 0), everyone is ranked on the first N tests, and the rank is turned into a performance by linear
interpolation in the official rank -> performance table, as ALE-Bench does.

Prints the last line `RESULT {json}` (tasks/README.md, extended for track R).

The functions relative_scores_min() and RankPerformanceMap are adapted from ALE-Bench
(https://github.com/SakanaAI/ALE-Bench, src/ale_bench/data.py: RelativeResults.recalculate_relative_score and
RankPerformanceMap), Copyright 2025 Sakana AI, licensed under the Apache License, Version 2.0
(http://www.apache.org/licenses/LICENSE-2.0). Changes: plain Python instead of pydantic models, only the "min"
score type, column subsets.
"""
import argparse
import csv
import json
import sys


def load_humans(path):
    with open(path, encoding="utf-8") as f:
        rd = csv.reader(f)
        head = next(rd)
        assert head[0] == "min" and int(head[1]) == 10**9, head[:2]
        names, rows = [], []
        for r in rd:
            if r:
                names.append(r[0])
                rows.append([int(x) for x in r[1:]])
    return names, rows


def relative_scores_min(case_scores, max_score=10**9):
    """ALE-Bench "min" rule for one test case: scores < 0 failed (relative 0); valid scores must be > 0."""
    valid = [s for s in case_scores if s >= 0]
    if any(s == 0 for s in valid):
        raise ValueError("zero absolute score is not allowed for relative score type min")
    best = min(valid) if valid else None
    out = []
    for s in case_scores:
        if s > 0:
            r = max_score * best // s
            if max_score * best % s * 2 >= s:
                r += 1  # round half up
            out.append(r)
        else:
            out.append(0)
    return out


def recompute(human_rows, ours, cols):
    """Totals of every human and of ours over the test columns `cols`, with ours inserted."""
    totals = [0] * len(human_rows)
    our_total, our_cases = 0, []
    for c in cols:
        rel = relative_scores_min([h[c] for h in human_rows] + [ours[c]])
        for i in range(len(human_rows)):
            totals[i] += rel[i]
        our_total += rel[-1]
        our_cases.append(rel[-1])
    return totals, our_total, our_cases


class RankPerformanceMap:
    """Rank -> performance by linear interpolation (ALE-Bench RankPerformanceMap)."""

    def __init__(self, raw):
        raw = sorted(raw)
        for (r0, p0), (r1, p1) in zip(raw, raw[1:]):
            if p1 > p0:
                raise ValueError("performance must not increase with rank")
        self.data = {}
        for (rank, perf), (nrank, nperf) in zip(raw, raw[1:]):
            if rank == nrank:
                if perf != nperf:
                    raise RuntimeError("tied ranks with different performance")
                continue
            self.data[float((rank + nrank - 1) / 2)] = perf  # middle of the rank range
        self.data[float(raw[-1][0])] = raw[-1][1]  # last entry (score 0)
        self.keys = sorted(self.data)

    def get(self, rank):
        rank = float(rank)
        if rank in self.data:
            return self.data[rank]
        lose, win = -1, len(self.keys)
        while win - lose > 1:
            mid = (lose + win) // 2
            if rank < self.keys[mid]:
                win = mid
            else:
                lose = mid
        if win == len(self.keys):
            return self.data[self.keys[-1]]  # below the last ranked contestant
        if win == 0:
            win = 1
        rh, rl = self.keys[win - 1], self.keys[win]
        ph, pl = self.data[rh], self.data[rl]
        return round(ph - (ph - pl) * (rank - rh) / (rl - rh))


def load_perf(path):
    with open(path) as f:
        rd = csv.reader(f)
        next(rd)
        return RankPerformanceMap([(int(a), int(b)) for a, b in rd])


def rank_of(totals, our_total, perf_map):
    """ALE-Bench Standings.get_new_rank for relative results: (rank, rank used for the performance)."""
    if our_total == 0:
        last = perf_map.keys[-1]
        return int(last), last
    rank, extra = 1, 0.0
    for s in sorted(totals + [our_total], reverse=True):
        if our_total > s:
            break
        if our_total == s:
            extra += 0.5
        else:
            rank += 1
    return rank, float(rank) + max(extra - 1.0, 0.0)


def evaluate(human_rows, ours, n, perf_map):
    cols = list(range(n))
    totals, our_total, _ = recompute(human_rows, ours, cols)
    rank, prank = rank_of(totals, our_total, perf_map)
    better = sum(1 for t in totals if t > our_total)
    ties = sum(1 for t in totals if t == our_total)
    return {
        "relScore": our_total,
        "rank": rank,
        "of": len(human_rows) + 1,
        # share of the human contestants this solution beats (ties count half), in percent; higher is better
        "percentile": round(100.0 * (len(totals) - better - ties / 2) / len(totals), 2),
        "performance": perf_map.get(prank),
        "humanTotals": totals,
    }


def check_features(features_csv, input_csv, n):
    """The regenerated inputs must match AtCoder's published features of the system tests (seed, N, K, M, walls)."""
    with open(features_csv) as f:
        got = [r for r in csv.reader(f)][1:]
    with open(input_csv) as f:
        want = [r for r in csv.reader(f)][1:]
    bad = [g[0] for g, w in zip(got, want[:n]) if g[1:] != w[1:]]
    if len(got) != n or bad:
        return "regenerated inputs differ from the official input.csv (%d rows, mismatches %s)" % (len(got), bad[:5])
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--runs", required=True)
    ap.add_argument("--n", type=int, required=True)
    ap.add_argument("--result-csv", required=True)
    ap.add_argument("--perf", required=True)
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
    ours = [rows[i]["score"] if rows[i]["status"] == "OK" else -1 for i in range(a.n)]
    names, human = load_humans(a.result_csv)
    perf = load_perf(a.perf)
    ev = evaluate(human, ours, a.n, perf)
    valid = [s for s in ours if s > 0]
    counts = {}
    for i in range(a.n):
        counts[rows[i]["status"]] = counts.get(rows[i]["status"], 0) + 1
    s = runs["summary"]
    detail = ("%d tests (%s); relative %d of max %d; rank %d of %d humans+1; performance %d; "
              "raw = sum of absolute scores of valid tests (lower is better), mean %s; max cpu %.2fs; "
              "%d parallel%s, %.0f s") % (
        a.n, ", ".join("%s %d" % kv for kv in sorted(counts.items())), ev["relScore"], a.n * 10**9, ev["rank"],
        ev["of"] - 1, ev["performance"], round(sum(valid) / len(valid), 1) if valid else None, s["maxCpu"],
        s["jobs"], " pinned" if s["pinned"] else "", s["seconds"])
    print("RESULT " + json.dumps({
        "solved": len(valid) == a.n, "passed": len(valid), "total": a.n, "regression": False,
        "rawScore": sum(valid), "relScore": ev["relScore"], "rank": ev["rank"], "of": ev["of"],
        "percentile": ev["percentile"], "performance": ev["performance"], "detail": detail,
    }, separators=(",", ":")))


if __name__ == "__main__":
    main()
