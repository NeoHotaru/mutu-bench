"""Turn a redis `runtest` log into the grader's RESULT line (tasks/README.md, "Grading").

usage: python3 -I evaluate.py HIDDEN BASE_PASS LOG [-- RERUN_CMD ...]

Test ids are the test names as runtest prints them ("[ok]: <name> (<n> ms)", "[err]: <name> in tests/unit/x.tcl",
"[skip]/[ignore]: <name>..."). A name that occurs more than once counts as passed only if every occurrence passed.
HIDDEN / BASE_PASS: one name per line ('#' comments allowed). If base-passing tests do not pass, RERUN_CMD runs the
same test run once more and a test that passes then is not counted as a regression (flaky guard).
"""
import json
import re
import subprocess
import sys

OK = re.compile(r"^\[ok\]: (.*) \(\d+ ms\)\s*$")
ERR = re.compile(r"^\[(?:err|exception)\]: (.*?)(?: in tests/\S+\.tcl)?\s*$")
SKIP = re.compile(r"^\[(?:skip|ignore)\]: (.*?)(?:: .*)?\s*$")


RANK = {"passed": 0, "skipped": 1, "failed": 2}


def parse(text):
    """name -> worst status over its occurrences (failed > skipped > passed)."""
    res = {}
    for line in text.splitlines():
        for rx, status in ((OK, "passed"), (ERR, "failed"), (SKIP, "skipped")):
            m = rx.match(line)
            if m:
                name = m.group(1)
                if RANK[status] >= RANK.get(res.get(name), -1):
                    res[name] = status
                break
    return res


def ids(path):
    with open(path, encoding="utf-8") as f:
        return [s for s in (line.rstrip("\n") for line in f) if s.strip() and not s.startswith("#")]


def result(solved, passed, total, regression, detail):
    out = {"solved": solved, "passed": passed, "total": total, "regression": regression, "detail": detail}
    print("RESULT " + json.dumps(out, separators=(",", ":")))


def main():
    args = sys.argv[1:]
    rerun = None
    if "--" in args:
        i = args.index("--")
        args, rerun = args[:i], args[i + 1:]
    hidden_file, base_file, log = args
    hidden, base = ids(hidden_file), ids(base_file)
    with open(log, encoding="utf-8", errors="replace") as f:
        res = parse(f.read())
    if not res:
        result(False, 0, len(hidden), True, "no test results (the test run did not start)")
        return

    print("hidden tests:")
    for h in hidden:
        print(f"  {res.get(h, 'missing'):8} {h}")
    passed = [h for h in hidden if res.get(h) == "passed"]

    failing = [b for b in base if res.get(b) != "passed"]
    flaky = []
    if failing and rerun and len(failing) <= 40:
        try:
            p = subprocess.run(rerun, cwd="/work", capture_output=True, text=True, timeout=1200)
            res2 = parse(p.stdout + "\n" + p.stderr)
        except Exception:
            res2 = {}
        flaky = [b for b in failing if res2.get(b) == "passed"]
        failing = [b for b in failing if res2.get(b) != "passed"]
    if failing:
        print(f"regressions ({len(failing)} of {len(base)} base-passing tests):")
        for b in failing[:20]:
            print(f"  {res.get(b, 'missing'):8} {b}")
    if flaky:
        print("failed once, passed on rerun (not counted):", " | ".join(f"{b} [{res.get(b, 'missing')}]" for b in flaky[:10]))

    detail = f"hidden {len(passed)}/{len(hidden)} passed; regressions {len(failing)}/{len(base)}"
    if flaky:
        detail += f"; {len(flaky)} flaky (passed on rerun)"
    solved = len(passed) == len(hidden) and not failing
    result(solved, len(passed), len(hidden), bool(failing), detail)


if __name__ == "__main__":
    main()
