#!/usr/bin/env python3
"""Unit test of the R073 ranking (rank.py) on the data in hidden/private/.

    python3 -I test_rank.py [hidden/private]

1. humans.csv reproduces the official places: every rated contestant's place = 1 + number of contestants with a
   strictly higher total (standings.json scores, results.json places).
2. A total equal to the winner's ranks 1st with the official top performance; a copy of the 100th ranks 100th
   with about the official performance.
3. The estimate: 150 x mean (failed = 0), rounded; plain sums for exactly 150 tests.
4. A solution that fails every test gets the last place's performance; the bootstrap interval of a constant score
   is a single point; failures lower the estimate.
"""
import csv
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rank  # noqa: E402

P = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "private")
with open(os.path.join(P, "humans.csv")) as f:
    rows = [{k: int(v) for k, v in r.items()} for r in csv.DictReader(f)]
perf = rank.load_perf(os.path.join(P, "rank_performance.csv"))
st = rank.Standings(rank.load_humans(os.path.join(P, "humans.csv")), perf)
res = json.load(open(os.path.join(P, "results.json"), encoding="utf-8"))
stand = json.load(open(os.path.join(P, "standings.json"), encoding="utf-8"))["StandingsData"]
ok = True


def check(cond, msg):
    global ok
    print(("ok    " if cond else "FAIL  ") + msg)
    ok &= bool(cond)


rated = [r for r in res if r["IsRated"]]
print("rated contestants %d, with a total in the standings %d, interpolated %d, total 0: %d"
      % (len(rated), sum(1 for r in rows if not r["interpolated"]), sum(r["interpolated"] for r in rows),
         sum(1 for r in rows if r["score"] == 0)))

# 1. Places from totals.
scores = sorted((r["score"] for r in rows), reverse=True)
bad = [r for r in rows if 1 + sum(1 for s in scores if s > r["score"]) != r["place"]]
check(not bad, "places recomputed from the totals agree with the official places: %d/%d (first mismatch %s)"
      % (len(rows) - len(bad), len(rows), bad[0] if bad else "-"))
names = {r["UserScreenName"] for r in rated}
want = sorted(r["TotalResult"]["Score"] // 100 for r in stand if r["UserScreenName"] in names)
got = sorted(r["score"] for r in rows if not r["interpolated"])
check(want == got and len(rows) == len(rated),
      "humans.csv totals = the rated contestants' standings totals / 100 (%d), plus %d interpolated"
      % (len(got), len(rows) - len(got)))

# 2. Copies of the winner and of the 100th.
top = min(rated, key=lambda r: r["Place"])
ev = st.evaluate(scores[0])
check(ev["rank"] == 1 and ev["performance"] == top["Performance"],
      "total of the winner (%d): rank %d of %d, performance %d (official %d)"
      % (scores[0], ev["rank"], ev["of"], ev["performance"], top["Performance"]))
r100 = rows[99]
ev = st.evaluate(r100["score"])
check(ev["rank"] == r100["place"] and abs(ev["performance"] - r100["performance"]) <= 10,
      "total of place %d (%d): rank %d, performance %d (official %d)"
      % (r100["place"], r100["score"], ev["rank"], ev["performance"], r100["performance"]))
ev = st.evaluate(scores[0] + 1)
check(ev["rank"] == 1 and ev["percentile"] == 100.0, "one point above the winner: rank 1, percentile 100")

# 3. Estimate.
check(rank.estimate([1000] * 150, 150) == 150000 and rank.estimate([1, 2] * 500, 150) == 225
      and rank.estimate([3, 0, 0], 150) == 150, "estimate = round(150 x mean), failed tests counting 0")

# 4. All failed / constant / failures.
ev = st.evaluate(0)
check(ev["performance"] == perf.data[perf.keys[-1]],
      "all tests failed: estimate 0, rank %d, performance %d (last place)" % (ev["rank"], ev["performance"]))
mid = rows[len(rows) // 2]["score"] // 150      # per-test level of the median contestant
b = rank.bootstrap([mid] * 1000, 150, st)
check(b["rank"][0] == b["rank"][2] and b["performance"][0] == b["performance"][2],
      "constant per-test score: bootstrap interval is one point (rank %d, performance %d)"
      % (b["rank"][1], b["performance"][1]))
e1 = st.evaluate(rank.estimate([mid] * 1000, 150))
e2 = st.evaluate(rank.estimate([mid] * 990 + [0] * 10, 150))
check(e2["rank"] > e1["rank"], "10 failed tests of 1000 at the median level lower the estimate: rank %d -> %d"
      % (e1["rank"], e2["rank"]))

print("TEST-RANK " + ("PASSED" if ok else "FAILED"))
sys.exit(0 if ok else 1)
