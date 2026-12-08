#!/usr/bin/env python3
"""Checks one output of "Journeying Contestant Problem" against a sample answer.

    python3 check.py INPUT OUTPUT ANSWER

Exit 0 and prints "OK" if OUTPUT is correct, otherwise exit 1 with the reason. As the statement says,
the starting attractions may be printed in any order: OUTPUT must contain the same count as ANSWER,
followed by the same set of attractions (each once, between 1 and n), and nothing else. Tokens are
separated by any whitespace.
"""
import re
import sys

INT = re.compile(r"[+-]?\d+\Z")


def fail(msg):
    print("WRONG: " + msg)
    sys.exit(1)


def main():
    if len(sys.argv) != 4:
        print(__doc__)
        sys.exit(2)
    n = int(open(sys.argv[1]).read().split()[0])
    ans = [int(x) for x in open(sys.argv[3]).read().split()]
    k, want = ans[0], sorted(ans[1:1 + ans[0]])
    out = open(sys.argv[2], errors="replace").read().split()
    if not out:
        fail("empty output")
    if not INT.match(out[0]):
        fail("first token %r is not an integer" % out[0][:20])
    got_k = int(out[0])
    if got_k != k:
        fail("count is %d, expected %d" % (got_k, k))
    if len(out) < 1 + k:
        fail("expected %d attractions, found %d" % (k, len(out) - 1))
    if len(out) > 1 + k:
        fail("extra output after the %d attractions: %r" % (k, " ".join(out[1 + k:1 + k + 3])[:40]))
    got = []
    for t in out[1:]:
        if not INT.match(t):
            fail("token %r is not an integer" % t[:20])
        v = int(t)
        if not 1 <= v <= n:
            fail("attraction %d out of range 1..%d" % (v, n))
        got.append(v)
    if len(set(got)) != len(got):
        fail("an attraction is listed twice")
    if sorted(got) != want:
        fail("wrong set of starting attractions: got %s, expected %s" % (sorted(got), want))
    print("OK")


if __name__ == "__main__":
    main()
