"""Turn `go test -json` streams into the grader's RESULT line (tasks/README.md, "Grading").

usage: python3 -I evaluate_go.py HIDDEN_IDS BASE_PASS_IDS EXCLUDED_IDS REPORT.json [REPORT.json ...]

Test ids are "<package>::<TestName>" (subtests "<package>::<TestName>/<sub>"), one per line in the id
files ('#' comment lines allowed; anything after the id on a line is ignored). Base-passing tests that do not pass (or are missing, for example because
their package no longer compiles) are rerun once per package with `go test -count=1 -json -run`, so a
flaky test does not count as a regression. EXCLUDED_IDS are never counted as regressions.
Runs with the system python, outside any project environment.
"""

import json
import os
import re
import subprocess
import sys
from collections import defaultdict

RERUN_LIMIT = 60
MODULE_DIRS = {  # import-path prefix -> module directory in /work
    "sigs.k8s.io/kustomize/api": "/work/api",
    "sigs.k8s.io/kustomize/kyaml": "/work/kyaml",
    "sigs.k8s.io/kustomize/kustomize/v5": "/work/kustomize",
    "sigs.k8s.io/kustomize/cmd/config": "/work/cmd/config",
    "sigs.k8s.io/kustomize/plugin/builtin": "/work/plugin/builtin",
}


def outcomes(paths):
    res = {}
    for path in paths:
        if not os.path.exists(path):
            continue
        with open(path, encoding="utf-8", errors="replace") as f:
            for line in f:
                try:
                    e = json.loads(line)
                except ValueError:
                    continue
                test, action = e.get("Test"), e.get("Action")
                if not test or action not in ("pass", "fail", "skip"):
                    continue
                key = f"{e.get('Package')}::{test}"
                status = {"pass": "passed", "fail": "failed", "skip": "skipped"}[action]
                if res.get(key) != "failed":
                    res[key] = status
    return res


def ids(path):
    with open(path, encoding="utf-8") as f:
        return [s.split()[0] for s in (line.strip() for line in f) if s and not s.startswith("#")]


def result(solved, passed, total, regression, detail):
    out = {"solved": solved, "passed": passed, "total": total, "regression": regression, "detail": detail}
    print("RESULT " + json.dumps(out, separators=(",", ":")))


def module_dir(pkg):
    for prefix, d in sorted(MODULE_DIRS.items(), key=lambda kv: -len(kv[0])):
        if pkg == prefix or pkg.startswith(prefix + "/"):
            return d
    return None


def rerun(failing):
    by_pkg = defaultdict(set)
    for t in failing:
        pkg, name = t.split("::", 1)
        by_pkg[pkg].add(name.split("/", 1)[0])
    reports = []
    for i, (pkg, tops) in enumerate(sorted(by_pkg.items())):
        d = module_dir(pkg)
        if d is None:
            continue
        rx = "^(" + "|".join(re.escape(t) for t in sorted(tops)) + ")$"
        out = f"/tmp/grade-rerun-{i}.json"
        try:
            with open(out, "w") as f:
                subprocess.run(["go", "test", "-count=1", "-json", "-run", rx, pkg], cwd=d, stdout=f,
                               stderr=subprocess.DEVNULL, timeout=600)
        except Exception:
            pass
        reports.append(out)
    return outcomes(reports)


def main():
    hidden_file, base_file, excl_file = sys.argv[1:4]
    reports = sys.argv[4:]
    hidden, base, excluded = ids(hidden_file), ids(base_file), set(ids(excl_file))
    res = outcomes(reports)
    if not res:
        result(False, 0, len(hidden), True, "no test report")
        return

    print("hidden tests:")
    for h in hidden:
        print(f"  {res.get(h, 'missing'):8} {h}")
    passed = [h for h in hidden if res.get(h) == "passed"]

    base = [b for b in base if b not in excluded]
    failing = [b for b in base if res.get(b) != "passed"]
    flaky = []
    if failing and len(failing) <= RERUN_LIMIT:
        res2 = rerun(failing)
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
