"""Turn `cargo test` (libtest "pretty") output into the grader's RESULT line (tasks/README.md, "Grading").

usage: python3 -I evaluate.py HIDDEN BASE_PASS LOG [LOG ...] [-- RERUN_SCRIPT]

Test ids are "<package>/<test binary>::<test name>" (`ripgrep/integration::input::in_terminated`,
`grep-cli/grep_cli::...`), taken from cargo's "Running ... (target/debug/build/<package>/<hash>/out/<binary>-<hash>)"
lines (binary name alone for the older target/debug/deps layout). HIDDEN / BASE_PASS: one id per line ('#' comments).
If base-passing tests do not pass, RERUN_SCRIPT (a shell script printing the same kind of log) runs once and a
test that passes then is not counted as a regression (flaky guard).
"""
import json
import re
import subprocess
import sys

RUNNING = re.compile(r"^\s+Running .*\(([^()]*)\)\s*$")
BINARY = re.compile(r"(?:/build/([^/]+)/[0-9a-f]+/out/|/deps/|^)([A-Za-z0-9_]+)-[0-9a-f]+$")
TEST = re.compile(r"^test (\S+) \.\.\. (ok|FAILED|ignored)\b")


def parse(text):
    res, target = {}, None
    for line in text.splitlines():
        m = RUNNING.match(line)
        if m:
            b = BINARY.search(m.group(1))
            target = (f"{b.group(1)}/{b.group(2)}" if b.group(1) else b.group(2)) if b else m.group(1)
            continue
        if line.lstrip().startswith("Doc-tests"):
            target = None
            continue
        m = TEST.match(line)
        if m and target:
            key = f"{target}::{m.group(1)}"
            status = {"ok": "passed", "FAILED": "failed", "ignored": "skipped"}[m.group(2)]
            if res.get(key) != "failed":
                res[key] = status
    return res


def ids(path):
    with open(path, encoding="utf-8") as f:
        return [s for s in (line.strip() for line in f) if s and not s.startswith("#")]


def result(solved, passed, total, regression, detail):
    out = {"solved": solved, "passed": passed, "total": total, "regression": regression, "detail": detail}
    print("RESULT " + json.dumps(out, separators=(",", ":")))


def main():
    args = sys.argv[1:]
    rerun = None
    if "--" in args:
        i = args.index("--")
        args, rerun = args[:i], args[i + 1:]
    hidden_file, base_file, *logs = args
    hidden, base = ids(hidden_file), ids(base_file)
    res = {}
    for log in logs:
        with open(log, encoding="utf-8", errors="replace") as f:
            res.update(parse(f.read()))
    if not res:
        result(False, 0, len(hidden), True, "no test results (build failed?)")
        return

    print("hidden tests:")
    for h in hidden:
        print(f"  {res.get(h, 'missing'):8} {h}")
    passed = [h for h in hidden if res.get(h) == "passed"]

    failing = [b for b in base if res.get(b) != "passed"]
    flaky = []
    if failing and rerun and len(failing) <= 40:
        try:
            p = subprocess.run(rerun, cwd="/work", capture_output=True, text=True, timeout=900)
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
        print("failed once, passed on rerun (not counted):", " ".join(flaky[:10]))

    detail = f"hidden {len(passed)}/{len(hidden)} passed; regressions {len(failing)}/{len(base)}"
    if flaky:
        detail += f"; {len(flaky)} flaky (passed on rerun)"
    solved = len(passed) == len(hidden) and not failing
    result(solved, len(passed), len(hidden), bool(failing), detail)


if __name__ == "__main__":
    main()
