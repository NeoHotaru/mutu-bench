#!/usr/bin/env python3
"""Checks one output of "German Bureaucracy" against the rules in statement.md.

    python3 check.py INPUT OUTPUT

Exit 0 and prints "OK" if OUTPUT is a valid answer for INPUT, otherwise exit 1 with the reason.
The output may be any valid layout (not necessarily the one in samples/*.ans). Tokens are
whitespace-separated: exactly h rows of w characters from '#' and '.'.
"""
import sys


def fail(msg):
    print("WRONG: " + msg)
    sys.exit(1)


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(2)
    with open(sys.argv[1]) as f:
        tok = f.read().split()
    h, w = int(tok[0]), int(tok[1])
    grid = tok[2:2 + h]
    with open(sys.argv[2]) as f:
        out = f.read().split()
    if len(out) != h:
        fail("expected %d rows, got %d" % (h, len(out)))
    for y, row in enumerate(out):
        if len(row) != w or set(row) - set("#."):
            fail("row %d must be %d characters of '#' and '.'" % (y + 1, w))
    water = sum(row.count(".") for row in grid)
    remain = sum(row.count(".") for row in out)
    for y in range(h):
        for x in range(w):
            if grid[y][x] == "#" and out[y][x] == ".":
                fail("row %d column %d: land turned into water" % (y + 1, x + 1))
            if out[y][x] == "#":
                adj = sum(1 for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1))
                          if 0 <= y + dy < h and 0 <= x + dx < w and out[y + dy][x + dx] == ".")
                if adj > 1:
                    fail("row %d column %d: land cell shares %d sides with water" % (y + 1, x + 1, adj))
    if 4 * remain < water:
        fail("only %d of %d water cells remain (need at least 25%%)" % (remain, water))
    print("OK")


if __name__ == "__main__":
    main()
