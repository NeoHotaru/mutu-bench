#!/usr/bin/env python3
"""Checks one output of "Lawn Stripes" against the rules in statement.md.

    python3 check.py INPUT OUTPUT ANSWER

Exit 0 and prints "OK" if OUTPUT is valid for INPUT, otherwise exit 1 with the reason. ANSWER (the
sample's .ans file) is only used to know whether the case is impossible; any valid sequence of moves
is accepted, not only the one in the .ans file. Moves are read as a distance followed by one direction
character, separated by whitespace.
"""
import re
import sys


def fail(msg):
    print("WRONG: " + msg)
    sys.exit(1)


class Stream:
    def __init__(self, text):
        self.t, self.i = text, 0

    def skip(self):
        while self.i < len(self.t) and self.t[self.i].isspace():
            self.i += 1

    def token(self):
        self.skip()
        j = self.i
        while j < len(self.t) and not self.t[j].isspace():
            j += 1
        tok, self.i = self.t[self.i:j], j
        return tok or None

    def int(self):
        self.skip()
        m = re.compile(r"[+-]?\d+").match(self.t, self.i)
        if not m:
            return None
        self.i = m.end()
        return int(m.group())

    def char(self):
        self.skip()
        if self.i >= len(self.t):
            return None
        self.i += 1
        return self.t[self.i - 1]


def main():
    if len(sys.argv) != 4:
        print(__doc__)
        sys.exit(2)
    tok = open(sys.argv[1]).read().split()
    n, r, c = int(tok[0]), int(tok[1]), int(tok[2])
    lawn = tok[3:3 + n]
    impossible = open(sys.argv[3]).read().split()[:1] == ["impossible"]
    out = Stream(open(sys.argv[2], errors="replace").read())
    first = out.token()
    if first is None:
        fail("empty output")
    if first == "impossible":
        if impossible:
            print("OK")
            return
        fail("output says impossible, but the pattern can be drawn")
    m = re.match(r"[+-]?\d+", first)
    if not m:
        fail("first token must be the number of moves or 'impossible'")
    moves = int(m.group())
    if moves > 10 * n * n:
        fail("too many moves (%d > 10n^2 = %d)" % (moves, 10 * n * n))
    pos = (r - 1, c - 1)
    got = [["."] * n for _ in range(n)]
    step = {"u": (-1, 0), "d": (1, 0), "l": (0, -1), "r": (0, 1)}
    for k in range(moves):
        d, ch = out.int(), None
        if d is not None:
            ch = out.char()
        if d is None or ch is None:
            fail("could not read move %d" % (k + 1))
        if d < 0 or d >= n:
            fail("move %d: illegal distance %d" % (k + 1, d))
        for _ in range(d):
            if ch not in step:
                fail("move %d: illegal direction %r" % (k + 1, ch))
            nxt = (pos[0] + step[ch][0], pos[1] + step[ch][1])
            if not (0 <= nxt[0] < n and 0 <= nxt[1] < n):
                fail("move %d leaves the lawn" % (k + 1))
            got[pos[0]][pos[1]] = ch
            got[nxt[0]][nxt[1]] = ch
            pos = nxt
    got = ["".join(row) for row in got]
    if got != lawn:
        fail("the moves do not produce the pattern; they produce:\n  " + "\n  ".join(got))
    print("OK")


if __name__ == "__main__":
    main()
