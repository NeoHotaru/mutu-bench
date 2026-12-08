"""Turn `go test -json` output into the grader's RESULT line (tasks/README.md, "Grading").

usage: python3 -I evaluate.py RUN.json HIDDEN BASE_PASS SKIP_LIST

HIDDEN / BASE_PASS / SKIP_LIST: "<package> <TopLevelTest>" per line ('#' comments allowed).
Only top-level tests count. A base-passing test that does not pass is rerun once (flaky guard).
Tests of a package whose test binary did not build are not counted as regressions: every hidden
test lives in such a package and fails then, so the task is unsolved anyway.
Tests in SKIP_LIST (the base transport/core tests, when they do not compile against the
candidate's unexported transport API) are not counted either.
"""
import json
import subprocess
import sys


def ids(path):
    with open(path, encoding="utf-8") as f:
        return [tuple(s.split()) for s in (line.strip() for line in f) if s and not s.startswith("#")]


def parse(path):
    res, failed_build = {}, set()
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            try:
                e = json.loads(line)
            except ValueError:
                continue
            pkg, test, action = e.get("Package"), e.get("Test"), e.get("Action")
            if test is None:
                if action == "fail" and e.get("FailedBuild"):
                    failed_build.add(pkg)
                continue
            if "/" in test or action not in ("pass", "fail", "skip"):
                continue
            res[(pkg, test)] = action
    return res, failed_build


def result(solved, passed, total, regression, detail):
    out = {"solved": solved, "passed": passed, "total": total, "regression": regression, "detail": detail}
    print("RESULT " + json.dumps(out, separators=(",", ":")))


def main():
    run, hidden_file, base_file, skip_file = sys.argv[1:5]
    hidden, base, skip = ids(hidden_file), ids(base_file), set(ids(skip_file))
    res, failed_build = parse(run)
    if failed_build:
        print("test build failed:", " ".join(sorted(failed_build)))

    print("hidden tests:")
    for h in hidden:
        print(f"  {res.get(h, 'missing'):8} {h[0].rsplit('/', 1)[-1]} {h[1]}")
    passed = [h for h in hidden if res.get(h) == "pass"]

    failing = [b for b in base if b not in skip and b[0] not in failed_build and res.get(b) != "pass"]
    flaky = []
    if failing and len(failing) <= 40:
        by_pkg = {}
        for pkg, test in failing:
            by_pkg.setdefault(pkg, []).append(test)
        res2 = {}
        for pkg, tests in by_pkg.items():
            p = subprocess.run(
                ["go", "test", "-count=1", "-json", "-run", "^(" + "|".join(tests) + ")$", pkg],
                cwd="/work", capture_output=True, text=True, timeout=900,
            )
            with open("/tmp/grade-rerun.json", "w", encoding="utf-8") as f:
                f.write(p.stdout)
            res2.update(parse("/tmp/grade-rerun.json")[0])
        flaky = [b for b in failing if res2.get(b) == "pass"]
        failing = [b for b in failing if res2.get(b) != "pass"]
    if failing:
        print(f"regressions ({len(failing)} of {len(base)} base-passing tests):")
        for b in failing[:20]:
            print(f"  {res.get(b, 'missing'):8} {b[0].rsplit('/', 1)[-1]} {b[1]}")
    if flaky:
        print("failed once, passed on rerun (not counted):", " ".join(t for _, t in flaky[:10]))

    counted = len([b for b in base if b not in skip and b[0] not in failed_build])
    detail = f"hidden {len(passed)}/{len(hidden)} passed; regressions {len(failing)}/{counted}"
    if skip and any(b in skip for b in base):
        detail += "" if not sys.argv[5:] else f"; {sys.argv[5]}"
    if flaky:
        detail += f"; {len(flaky)} flaky (passed on rerun)"
    solved = len(passed) == len(hidden) and not failing
    result(solved, len(passed), len(hidden), bool(failing), detail)


if __name__ == "__main__":
    main()
