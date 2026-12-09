"""Turn a pytest junit report into the grader's RESULT line (tasks/README.md, "Grading").

usage: python3 -I evaluate.py REPORT.xml HIDDEN_IDS BASE_PASS_IDS [-- RERUN_CMD ...]

Test ids are "<classname>::<name>" from the junit <testcase> attributes (pytest: classname = dotted module path,
plus the class for methods). HIDDEN_IDS / BASE_PASS_IDS: one id per line ('#' comments allowed). Base-passing
tests that do not pass are rerun once (RERUN_CMD + --junitxml FILE + their node ids), so a flaky test does not
count as a regression. Runs with the system python.
"""
import json
import os
import subprocess
import sys
import xml.etree.ElementTree as ET

RERUN_LIMIT = 40  # more failures than this is a real regression, no need to rerun


def outcomes(report):
    res = {}
    for tc in ET.parse(report).getroot().iter("testcase"):
        tid = f"{tc.get('classname')}::{tc.get('name')}"
        tags = {child.tag for child in tc}
        if "failure" in tags or "error" in tags:
            status = "failed"
        elif "skipped" in tags:
            status = "skipped"
        else:
            status = "passed"
        if res.get(tid) != "failed":
            res[tid] = status
    return res


def node_id(tid):
    """sympy.core.tests.test_x::test_y (or ...test_x.TestC::test_y) -> pytest node id."""
    cls, name = tid.split("::", 1)
    parts = cls.split(".")
    for i in range(len(parts), 0, -1):
        path = "/".join(parts[:i]) + ".py"
        if os.path.exists(os.path.join("/work", path)):
            return "::".join([path] + parts[i:] + [name])
    return None


def ids(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return [s for s in (line.strip() for line in f) if s and not s.startswith("#")]


def result(solved, passed, total, regression, detail):
    out = {"solved": solved, "passed": passed, "total": total, "regression": regression, "detail": detail}
    print("RESULT " + json.dumps(out, separators=(",", ":")))


def main():
    report, hidden_file, base_file = sys.argv[1:4]
    rerun_cmd = sys.argv[5:] if len(sys.argv) > 4 and sys.argv[4] == "--" else []
    hidden, base = ids(hidden_file), ids(base_file)
    try:
        res = outcomes(report)
    except Exception as e:  # no report: pytest crashed or was killed
        result(False, 0, len(hidden), True, f"no test report ({type(e).__name__}: {e})")
        return

    print("hidden tests:")
    for h in hidden:
        print(f"  {res.get(h, 'missing'):8} {h}")
    passed = [h for h in hidden if res.get(h) == "passed"]

    failing = [b for b in base if res.get(b) != "passed"]
    flaky = []
    if failing and rerun_cmd and len(failing) <= RERUN_LIMIT:
        nodes = sorted({n for n in (node_id(b) for b in failing) if n})
        rerun_report = "/tmp/grade-rerun.xml"
        res2 = {}
        try:
            if os.path.exists(rerun_report):
                os.remove(rerun_report)
            subprocess.run(rerun_cmd + ["--junitxml", rerun_report] + nodes, cwd="/work",
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=900)
            if os.path.exists(rerun_report):
                res2 = outcomes(rerun_report)
        except Exception:
            pass
        flaky = [b for b in failing if res2.get(b) == "passed"]
        failing = [b for b in failing if res2.get(b) != "passed"]
    if failing:
        print(f"regressions ({len(failing)} of {len(base)} base-passing tests):")
        for b in failing[:20]:
            print(f"  {res.get(b, 'missing'):8} {b}")
    if flaky:
        print(f"failed once, passed on rerun (not counted): {' '.join(flaky[:10])}")

    detail = f"hidden {len(passed)}/{len(hidden)} passed; regressions {len(failing)}/{len(base)}"
    if flaky:
        detail += f"; {len(flaky)} flaky (passed on rerun)"
    solved = len(passed) == len(hidden) and not failing
    result(solved, len(passed), len(hidden), bool(failing), detail)


if __name__ == "__main__":
    try:
        main()
    except Exception as e:  # never end without a RESULT line
        result(False, 0, 0, False, f"grader error ({type(e).__name__}: {e})")
