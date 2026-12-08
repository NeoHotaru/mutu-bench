"""Turn a pytest junit report into the grader's RESULT line (tasks/README.md, "Grading").

usage: python3 -I evaluate.py REPORT.xml HIDDEN_IDS BASE_PASS_IDS [-- RERUN_CMD ...]

HIDDEN_IDS / BASE_PASS_IDS: pytest node ids, one per line ('#' comments allowed).
Node ids are rebuilt from the junit classname against the files in /work.
Base-passing tests that do not pass are rerun once with RERUN_CMD + their ids, so a flaky
test does not count as a regression. Runs with the system python, outside the task venv.
"""

import json
import os
import subprocess
import sys
import xml.etree.ElementTree as ET

RERUN_LIMIT = 50  # more failures than this is a real regression, no need to rerun


def node_id(tc, root="/work"):
    # junit classname = the node id's path with "/" -> "." and ".py" dropped, plus the classes;
    # split it back at the longest prefix that is a file in the repo. (The "file" attribute is
    # where the function is defined, which differs for inherited test methods.)
    cls = tc.get("classname") or ""
    name = tc.get("name") or ""
    parts = cls.split(".") if cls else []
    for i in range(len(parts), 0, -1):
        mod_path = "/".join(parts[:i]) + ".py"
        if os.path.isfile(os.path.join(root, mod_path)):
            return "::".join([mod_path, *parts[i:], name])
    return f"{tc.get('file') or cls}::{name}"


def outcomes(report):
    res = {}
    for tc in ET.parse(report).getroot().iter("testcase"):
        nid = node_id(tc)
        tags = {child.tag for child in tc}
        if "failure" in tags or "error" in tags:
            status = "failed"
        elif "skipped" in tags:
            status = "skipped"
        else:
            status = "passed"
        if res.get(nid) != "failed":  # a test reported twice (call + teardown) keeps the worst
            res[nid] = status
    return res


def ids(path):
    with open(path, encoding="utf-8") as f:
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
        rerun_report = "/tmp/grade-rerun.xml"
        try:
            subprocess.run(
                rerun_cmd + [f"--junitxml={rerun_report}"] + failing,
                cwd="/work", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=600,
            )
            res2 = outcomes(rerun_report) if os.path.exists(rerun_report) else {}
        except Exception:
            res2 = {}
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
    main()
