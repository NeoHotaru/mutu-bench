"""Turn `go test -json` output into the grader's RESULT line (tasks/README.md, "Grading").

usage: python3 -I evaluate.py RUN.json HIDDEN BASE_PASS

HIDDEN / BASE_PASS: "<package> <Test>[/<subtest>]" per line ('#' comments allowed). Top-level tests and subtests
both count. Base-passing tests that do not pass are rerun once (`go test -count=1 -json -run '^Top$' pkg`,
a flaky guard). Tests of a package whose test binary did not build are failures (the hidden tests live in
packages that must build), but they are not reported one by one.
"""
import json
import subprocess
import sys

RERUN_LIMIT = 40


def ids(path):
    with open(path, encoding="utf-8") as f:
        return [tuple(s.split(None, 1)) for s in (line.strip() for line in f) if s and not s.startswith("#")]


def parse(lines):
    res, failed_build = {}, set()
    for line in lines:
        try:
            e = json.loads(line)
        except ValueError:
            continue
        pkg, test, action = e.get("Package"), e.get("Test"), e.get("Action")
        if test is None:
            if action == "fail" and e.get("FailedBuild"):
                failed_build.add(pkg)
            continue
        if action in ("pass", "fail", "skip"):
            res[(pkg, test)] = action
    return res, failed_build


def result(solved, passed, total, regression, detail):
    out = {"solved": solved, "passed": passed, "total": total, "regression": regression, "detail": detail}
    print("RESULT " + json.dumps(out, separators=(",", ":")))


def main():
    run, hidden_file, base_file = sys.argv[1:4]
    hidden, base = ids(hidden_file), ids(base_file)
    with open(run, encoding="utf-8", errors="replace") as f:
        res, failed_build = parse(f)
    if failed_build:
        print("test build failed:", " ".join(sorted(failed_build)))

    print("hidden tests:")
    for h in hidden:
        print(f"  {res.get(h, 'missing'):8} {h[0].rsplit('/', 1)[-1]} {h[1]}")
    passed = [h for h in hidden if res.get(h) == "pass"]

    failing = [b for b in base if res.get(b) != "pass"]
    flaky = []
    if failing and len(failing) <= RERUN_LIMIT:
        res2 = {}
        tops = sorted({(p, t.split("/", 1)[0]) for p, t in failing})
        for pkg, top in tops:
            try:
                out = subprocess.run(["go", "test", "-count=1", "-json", "-run", f"^{top}$", pkg], cwd="/work",
                                     capture_output=True, text=True, timeout=900).stdout
                res2.update(parse(out.splitlines())[0])
            except Exception:
                pass
        flaky = [b for b in failing if res2.get(b) == "pass"]
        failing = [b for b in failing if res2.get(b) != "pass"]
    if failing:
        print(f"regressions ({len(failing)} of {len(base)} base-passing tests):")
        for b in failing[:20]:
            print(f"  {res.get(b, 'missing'):8} {b[0].rsplit('/', 1)[-1]} {b[1]}")
    if flaky:
        print(f"failed once, passed on rerun (not counted): {' '.join(t for _, t in flaky[:10])}")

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
