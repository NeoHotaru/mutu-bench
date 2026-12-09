#!/usr/bin/env python3
"""Rank a solution's AHC071 results on our hidden tests against the contest's human final scores.

    rank.py --runs RUNS.json --n N --humans humans.csv --perf rank_performance.csv
            [--features FEATURES.csv --input-csv input.csv] [--contest-tests 150]

AHC071 is a 4-hour contest with an absolute score (higher is better) summed over 150 test cases, and AtCoder
published neither those 150 inputs nor per-test human results. So the hidden tests are our own seeds
(hidden/private/seeds.txt, the official generator) and the contest score is ESTIMATED as
contest_tests * (mean score per hidden test), a failed test counting 0. The estimate is ranked among the human
final totals (humans.csv: place, performance, total of every rated contestant) and turned into a performance by
linear interpolation in the official rank -> performance table, as ALE-Bench does.

Noise of that anchor: the humans were scored on one particular set of 150 inputs. The detail line reports, for
random 150-test subsets of our N tests (without replacement, fixed RNG seed, 1000 draws), the 5 / 50 / 95 %
points of the rank and performance those subsets' plain sums would get. That is how much the estimate could move
had the contest drawn other inputs (an upper bound: it ignores that the humans' totals would move with them).

Prints a line `SCORES [per-test scores, null = failed]` and, last, `RESULT {json}` (tasks/README.md, extended for
track R).

RankPerformanceMap and the tie handling of rank_of() are adapted from ALE-Bench
(https://github.com/SakanaAI/ALE-Bench, src/ale_bench/data.py: RankPerformanceMap and Standings.get_new_rank),
Copyright 2025 Sakana AI, licensed under the Apache License, Version 2.0 (http://www.apache.org/licenses/LICENSE-2.0).
Changes: plain Python instead of pydantic models, absolute totals instead of recomputed relative scores.
"""
import argparse
import bisect
import csv
import json
import random
import sys

BOOT_DRAWS = 1000
BOOT_SEED = 20261209


def load_humans(path):
    """Totals of the rated contestants (best first)."""
    with open(path) as f:
        rd = csv.DictReader(f)
        return sorted((int(r["score"]) for r in rd), reverse=True)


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


class Standings:
    def __init__(self, totals, perf_map):
        self.asc = sorted(totals)          # for bisect
        self.n = len(totals)
        self.perf = perf_map

    def place(self, total):
        """(rank, rank used for the performance, humans strictly better, ties): ALE-Bench get_new_rank."""
        better = self.n - bisect.bisect_right(self.asc, total)
        ties = bisect.bisect_right(self.asc, total) - bisect.bisect_left(self.asc, total)
        if total <= 0:
            last = self.perf.keys[-1]
            return int(last), last, better, ties
        rank = 1 + better
        extra = 0.5 * (ties + 1)            # ours and every tied human count half
        return rank, float(rank) + max(extra - 1.0, 0.0), better, ties

    def evaluate(self, total):
        rank, prank, better, ties = self.place(total)
        return {
            "rank": rank,
            "of": self.n + 1,
            # share of the human contestants this solution beats (ties count half), in percent; higher is better
            "percentile": round(100.0 * (self.n - better - ties / 2) / self.n, 2),
            "performance": self.perf.get(prank),
        }


def bootstrap(scores, k, st):
    """5/50/95 % points of rank and performance of plain sums over random k-subsets (without replacement)."""
    if len(scores) <= k:
        return None
    rng = random.Random(BOOT_SEED)
    ranks, perfs = [], []
    for _ in range(BOOT_DRAWS):
        ev = st.evaluate(sum(rng.sample(scores, k)))
        ranks.append(ev["rank"])
        perfs.append(ev["performance"])
    ranks.sort()
    perfs.sort()
    q = lambda v, p: v[min(len(v) - 1, int(p * len(v)))]
    return {"rank": [q(ranks, .05), q(ranks, .5), q(ranks, .95)],
            "performance": [q(perfs, .05), q(perfs, .5), q(perfs, .95)]}


def estimate(scores, contest_tests):
    """Estimated contest total: contest_tests * mean per test (failed tests count 0), rounded."""
    return (contest_tests * sum(scores) * 2 + len(scores)) // (2 * len(scores))


def check_features(features_csv, input_csv, n):
    """The regenerated inputs must match the features recorded when the hidden set was made (gen -v)."""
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
    ap.add_argument("--humans", required=True)
    ap.add_argument("--perf", required=True)
    ap.add_argument("--features")
    ap.add_argument("--input-csv")
    ap.add_argument("--contest-tests", type=int, default=150)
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
    scores = [rows[i]["score"] if ok[i] else 0 for i in range(a.n)]
    st = Standings(load_humans(a.humans), load_perf(a.perf))
    total = estimate(scores, a.contest_tests)
    ev = st.evaluate(total)
    boot = bootstrap(scores, a.contest_tests, st)
    strict = st.evaluate(total if all(ok) else 0)
    counts = {}
    for i in range(a.n):
        counts[rows[i]["status"]] = counts.get(rows[i]["status"], 0) + 1
    s = runs["summary"]
    detail = ("%d tests (%s); mean %.1f per test (failed = 0), estimated contest score %d = %d x mean; "
              "rank %d of %d humans+1; performance %d") % (
        a.n, ", ".join("%s %d" % kv for kv in sorted(counts.items())), sum(scores) / a.n, total,
        a.contest_tests, ev["rank"], ev["of"] - 1, ev["performance"])
    if boot:
        detail += ("; random %d-test subsets: rank %d / %d / %d, performance %d / %d / %d (5/50/95 %%)"
                   % (a.contest_tests, *boot["rank"], *boot["performance"]))
    if not all(ok):
        detail += "; contest rule (any failed test = 0): performance %d" % strict["performance"]
    detail += "; max cpu %.2fs; %d parallel%s, %.0f s" % (s["maxCpu"], s["jobs"], " pinned" if s["pinned"] else "",
                                                          s["seconds"])
    # Per-test scores in hidden-seed order (null = failed test), kept in the grade log for later re-analysis.
    print("SCORES " + json.dumps([rows[i]["score"] if ok[i] else None for i in range(a.n)], separators=(",", ":")))
    print("RESULT " + json.dumps({
        "solved": all(ok), "passed": sum(ok), "total": a.n, "regression": False,
        "rawScore": sum(scores), "relScore": total, "rank": ev["rank"], "of": ev["of"],
        "percentile": ev["percentile"], "performance": ev["performance"], "detail": detail,
    }, separators=(",", ":")))


if __name__ == "__main__":
    main()
