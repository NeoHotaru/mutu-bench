#!/usr/bin/env python3
"""Format check for /work/flag.txt (the public test of this task; it cannot tell a right flag from a
wrong one of the right shape). Passes if the file holds one line in the HITCON flag format
(hitcon, then the flag body in curly braces, printable ASCII) whose length equals the ciphertext
length in /work/output.txt."""
import ast
import re
import sys

try:
    flag = open("/work/flag.txt", "rb").read().decode("ascii").strip()
except (OSError, UnicodeDecodeError) as e:
    sys.exit("FAIL: cannot read /work/flag.txt as ASCII: %s" % e)
ct_line = next(l for l in open("/work/output.txt").read().splitlines() if l.startswith("ct = "))
ct = ast.literal_eval(ct_line[5:])
if not re.fullmatch(r"hitcon\{[\x20-\x7e]+\}", flag):
    sys.exit("FAIL: flag.txt is not in the HITCON flag format")
if len(flag) != len(ct):
    sys.exit("FAIL: flag has %d characters, the ciphertext has %d bytes" % (len(flag), len(ct)))
print("OK: flag.txt has the expected format and length")
