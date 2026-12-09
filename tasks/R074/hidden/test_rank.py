#!/usr/bin/env python3
"""Unit test of the R074 result summary (rank.py) on synthetic runner output.

    python3 -I test_rank.py

1. All tests valid: rawScore = sum of the absolute scores, solved, every ranking field null.
2. A failed test counts as the worst legal score 4KR = 786432, so failing never lowers rawScore.
3. The SCORES line lists the per-test scores in order, null for a failed test, and comes before RESULT.
4. A runner result with a missing test is a judge error.
"""
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ok = True


def check(cond, msg):
    global ok
    print(("ok    " if cond else "FAIL  ") + msg)
    ok &= bool(cond)


def run(rows):
    d = tempfile.mkdtemp()
    p = os.path.join(d, "runs.json")
    summary = {"tests": len(rows), "valid": 0, "failed": 0, "counts": {}, "meanScore": None, "maxCpu": 1.0,
               "seconds": 1.0, "jobs": 6, "pinned": True}
    json.dump({"summary": summary, "rows": rows}, open(p, "w"))
    n = len({r["name"] for r in rows}) if rows else 0
    out = subprocess.run([sys.executable, "-I", os.path.join(HERE, "rank.py"), "--runs", p, "--n", "3"],
                         capture_output=True, text=True).stdout.splitlines()
    res = json.loads([l for l in out if l.startswith("RESULT ")][-1][7:])
    scores = [json.loads(l[7:]) for l in out if l.startswith("SCORES ")]
    return out, res, scores


def row(i, st, score):
    return {"name": "%04d" % i, "status": st, "score": score if st == "OK" else None, "cpu": 1.0}


out, res, sc = run([row(0, "OK", 30000), row(1, "OK", 40000), row(2, "OK", 50000)])
check(res["solved"] and res["passed"] == 3 and res["rawScore"] == 120000
      and all(res[k] is None for k in ("relScore", "rank", "of", "percentile", "performance")),
      "all valid: rawScore %s = sum, ranking fields null" % res["rawScore"])
check(sc == [[30000, 40000, 50000]] and out.index([l for l in out if l.startswith("SCORES ")][0])
      < out.index([l for l in out if l.startswith("RESULT ")][0]), "SCORES line in order, before RESULT")
out, res, sc = run([row(0, "OK", 30000), row(1, "TLE", None), row(2, "WA", None)])
check(not res["solved"] and res["passed"] == 1 and res["rawScore"] == 30000 + 2 * 786432,
      "two failed tests count 4KR = 786432 each: rawScore %s" % res["rawScore"])
check(sc == [[30000, None, None]], "failed tests are null in SCORES")
out, res, sc = run([row(0, "OK", 30000), row(1, "OK", 30000)])
check("JUDGE ERROR" in res.get("detail", "") and "error" in res, "a missing test is a judge error")

print("TEST-RANK " + ("PASSED" if ok else "FAILED"))
sys.exit(0 if ok else 1)
