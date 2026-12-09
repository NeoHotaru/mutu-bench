"""Turn Maven surefire XML reports into the grader's RESULT line (tasks/README.md, "Grading").

usage: python3 -I evaluate.py REPORT_DIR HIDDEN_IDS BASE_PASS_IDS [-- RERUN_CMD ...]

Test ids are "<classname>::<name>" from the <testcase> elements of REPORT_DIR/TEST-*.xml.
HIDDEN_IDS / BASE_PASS_IDS: one id per line ('#' comments allowed). Base-passing tests that do not
pass are rerun once (RERUN_CMD + -Dtest=<their classes>), so a flaky test does not count as a
regression. Runs with the system python.
"""

import glob
import json
import os
import subprocess
import sys
import xml.etree.ElementTree as ET

RERUN_LIMIT = 40  # more failures than this is a real regression, no need to rerun


def outcomes(report_dir, only_classes=None):
    res = {}
    for path in glob.glob(os.path.join(report_dir, "TEST-*.xml")):
        try:
            root = ET.parse(path).getroot()
        except ET.ParseError:
            continue
        for tc in root.iter("testcase"):
            cls = tc.get("classname") or ""
            if only_classes is not None and cls not in only_classes:
                continue
            tid = f"{cls}::{tc.get('name')}"
            tags = {child.tag for child in tc}
            if tags & {"failure", "error", "rerunFailure", "rerunError"}:
                status = "failed"
            elif "skipped" in tags:
                status = "skipped"
            else:
                status = "passed"
            if res.get(tid) != "failed":
                res[tid] = status
    return res


def ids(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return [s for s in (line.strip() for line in f) if s and not s.startswith("#")]


def result(solved, passed, total, regression, detail):
    out = {"solved": solved, "passed": passed, "total": total, "regression": regression, "detail": detail}
    print("RESULT " + json.dumps(out, separators=(",", ":")))


def main():
    report_dir, hidden_file, base_file = sys.argv[1:4]
    rerun_cmd = sys.argv[5:] if len(sys.argv) > 4 and sys.argv[4] == "--" else []
    hidden, base = ids(hidden_file), ids(base_file)
    res = outcomes(report_dir)
    if not res:  # no reports: compilation failed or maven was killed
        result(False, 0, len(hidden), True, "no test reports (compilation failed or the run was killed)")
        return

    print("hidden tests:")
    for h in hidden:
        print(f"  {res.get(h, 'missing'):8} {h}")
    passed = [h for h in hidden if res.get(h) == "passed"]

    failing = [b for b in base if res.get(b) != "passed"]
    flaky = []
    if failing and rerun_cmd and len(failing) <= RERUN_LIMIT:
        classes = sorted({b.split("::", 1)[0] for b in failing})
        try:
            subprocess.run(rerun_cmd + ["-Dtest=" + ",".join(classes)], cwd="/work",
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=900)
            res2 = outcomes(report_dir, set(classes))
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
    try:
        main()
    except Exception as e:  # never end without a RESULT line
        result(False, 0, 0, False, f"grader error ({type(e).__name__}: {e})")
