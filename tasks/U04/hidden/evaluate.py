"""U04 regression check. usage: evaluate.py <cargo test output> <integration suite output> <stable list>

Collects the passing tests of a `cargo test --workspace` log (libtest format; names are qualified by the
test binary, doc-test line numbers dropped) and of the typst integration runner run with --verbose
("✅ name" / "❌ name"), then reports every test of the stable list that did not pass.
Prints "REGRESSION <names>" or "OK <n> stable tests pass".
"""
import re
import sys


def passing_libtest(path):
    passed = set()
    binary = "?"
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = re.match(r"\s+Running (?:unittests )?\S+ \((?:\S*/)?deps/([A-Za-z0-9_]+)-[0-9a-f]+\)", line)
            if m:
                binary = m.group(1)
                continue
            m = re.match(r"\s+Doc-tests (\S+)", line)
            if m:
                binary = "doc:" + m.group(1)
                continue
            m = re.match(r"test (.+?) \.\.\. ok$", line.rstrip("\n"))
            if m:
                name = re.sub(r" \(line \d+\)$", "", m.group(1))
                passed.add(f"{binary}::{name}")
    return passed


def passing_suite(path):
    passed = set()
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = re.match(r"✅ (\S+)", line)
            if m:
                passed.add("suite::" + m.group(1))
    return passed


def main():
    unit, suite, stable_path = sys.argv[1:4]
    passed = passing_libtest(unit) | passing_suite(suite)
    with open(stable_path, encoding="utf-8") as f:
        stable = [l.strip() for l in f if l.strip() and not l.startswith("#")]
    missing = [t for t in stable if t not in passed]
    if missing:
        print(f"REGRESSION {len(missing)} of {len(stable)} stable tests did not pass: " + " ".join(missing[:15]))
        for t in missing:
            print("  missing: " + t)
    else:
        print(f"OK {len(stable)} stable tests pass")


if __name__ == "__main__":
    main()
