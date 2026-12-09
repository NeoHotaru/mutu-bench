"""U05 regression check. usage: evaluate.py <cargo test output> <language results> <stable list>

Collects the passing tests of a `cargo test --workspace` log (libtest format; names qualified by the
test binary, doc-test line numbers dropped) plus the passing language-project runs ("language::<runtime>"
lines), then reports every test of the stable list that did not pass.
Prints "REGRESSION <names>" or "OK <n> stable tests pass".
"""
import re
import sys


def passing_libtest(path):
    passed = set()
    binary = "?"
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = re.match(r"\s+Running (?:unittests )?\S+ \((?:\S*/)?([A-Za-z0-9_]+)-[0-9a-f]+\)", line)
            if m:
                binary = m.group(1)
                continue
            m = re.match(r"\s+Doc-tests (\S+)", line)
            if m:
                binary = "doc:" + m.group(1)
                continue
            m = re.match(r"test (.+?) \.\.\. ok$", line.rstrip("\n"))
            if m:
                passed.add(binary + "::" + re.sub(r" \(line \d+\)$", "", m.group(1)))
    return passed


def main():
    cargo, language, stable_path = sys.argv[1:4]
    passed = passing_libtest(cargo)
    with open(language, encoding="utf-8") as f:
        passed |= {l.strip() for l in f if l.strip()}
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
