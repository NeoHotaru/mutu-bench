#!/usr/bin/env python3
"""Unit test of the R072 ranking (rank.py) on the official data in hidden/private/.

    python3 -I test_rank.py [hidden/private]

1. Recomputing every contestant's relative score from result.csv reproduces the official final places
   (results.json) for the top 300.
2. A copy of the winner's 2000 raw scores, inserted as our row, ranks 1st with the official top performance.
3. Subset mode: on the first 200 tests, a copy of the best contestant on that subset ranks 1st.
4. A solution that fails every test gets relative score 0 and the last place's performance; a do-nothing solution
   (valid empty output, absolute score 100000 * M) ranks near the bottom.
"""
import csv
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rank  # noqa: E402

P = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "private")
names, human = rank.load_humans(os.path.join(P, "result.csv"))
perf = rank.load_perf(os.path.join(P, "rank_performance.csv"))
official = {r["UserScreenName"]: r for r in json.load(open(os.path.join(P, "results.json"), encoding="utf-8"))}
with open(os.path.join(P, "input.csv")) as f:
    M = [int(r[4]) for r in list(csv.reader(f))[1:]]
N = len(human[0])
ok = True


def check(cond, msg):
    global ok
    print(("ok    " if cond else "FAIL  ") + msg)
    ok &= bool(cond)


print("contestants %d, tests %d, failed cells %d" % (len(human), N, sum(1 for h in human for v in h if v < 0)))

# 1. Recomputed standings vs official places (no extra row: ours = failed everywhere changes no MIN).
totals, _, _ = rank.recompute(human, [-1] * N, range(N))
order = sorted(range(len(human)), key=lambda i: -totals[i])
agree = total = 0
worst = 0
for pos, i in enumerate(order[:300], 1):
    o = official.get(names[i])
    if o:
        total += 1
        agree += abs(o["Place"] - pos) <= 1
        worst = max(worst, abs(o["Place"] - pos))
check(agree == total, "top-300 recomputed places agree with the official places within 1: %d/%d (max diff %d)"
      % (agree, total, worst))

# 2. Copy of the winner.
w = order[0]
ev = rank.evaluate(human, human[w], N, perf)
top_perf = min(official.values(), key=lambda r: r["Place"])["Performance"]
check(ev["rank"] == 1 and ev["performance"] == top_perf,
      "copy of the winner (%s): rank %d of %d, performance %d (official top %d), relScore %d"
      % (names[w], ev["rank"], ev["of"], ev["performance"], top_perf, ev["relScore"]))

# 2b. Copy of the 100th: rank 100 (tie, rank of the better side), performance of place 100.
c = order[99]
ev = rank.evaluate(human, human[c], N, perf)
o = official.get(names[c])
check(ev["rank"] == 100 and abs(ev["performance"] - o["Performance"]) <= 5,
      "copy of the 100th (%s): rank %d, performance %d (official place %d, performance %d)"
      % (names[c], ev["rank"], ev["performance"], o["Place"], o["Performance"]))

# 3. Subset mode.
n = 200
sub_totals, _, _ = rank.recompute(human, [-1] * N, range(n))
b = max(range(len(human)), key=lambda i: sub_totals[i])
ev = rank.evaluate(human, human[b], n, perf)
check(ev["rank"] == 1, "subset of %d tests: copy of the subset's best (%s) ranks %d" % (n, names[b], ev["rank"]))

# 4. All failed / do nothing.
ev = rank.evaluate(human, [-1] * N, N, perf)
check(ev["relScore"] == 0 and ev["performance"] == perf.data[perf.keys[-1]],
      "all tests failed: relScore %d, rank %d, performance %d" % (ev["relScore"], ev["rank"], ev["performance"]))
ev = rank.evaluate(human, [100000 * m for m in M], N, perf)
check(ev["rank"] > 0.85 * len(human), "do-nothing (100000*M): rank %d of %d, performance %d, percentile %.1f"
      % (ev["rank"], ev["of"], ev["performance"], ev["percentile"]))

print("TEST-RANK " + ("PASSED" if ok else "FAILED"))
sys.exit(0 if ok else 1)
