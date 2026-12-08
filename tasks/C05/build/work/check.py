#!/usr/bin/env python3
"""Checks one output of "Fighting Food Waste" against the expected answer.

    python3 check.py INPUT OUTPUT ANSWER

Exit 0 and prints "OK" if OUTPUT matches ANSWER, otherwise exit 1 with the reason. The answer is a
single word and is unique; tokens are compared after splitting on whitespace, case-insensitively, like
the default output validator, so extra spaces or newlines do not matter.
"""
import sys


def main():
    if len(sys.argv) != 4:
        print(__doc__)
        sys.exit(2)
    with open(sys.argv[2], errors="replace") as f:
        out = f.read().split()
    with open(sys.argv[3]) as f:
        ans = f.read().split()
    for i, a in enumerate(ans):
        if i >= len(out):
            print("WRONG: output ended early (expected %r)" % a)
            sys.exit(1)
        if out[i].lower() != a.lower():
            print("WRONG: token %d: expected %r, got %r" % (i + 1, a, out[i][:40]))
            sys.exit(1)
    if len(out) > len(ans):
        print("WRONG: trailing output %r" % out[len(ans)][:40])
        sys.exit(1)
    print("OK")


if __name__ == "__main__":
    main()
