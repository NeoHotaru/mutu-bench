Solve the following competitive programming problem. The statement is also in `/work/statement.md`.

Write your solution to **`/work/solution.cpp`** (C++20, compiled with `g++ -std=gnu++20 -O2 -pipe`)
**or** **`/work/solution.py`** (Python 3.11, run with PyPy: `pypy3`, as on the contest judge). If both
exist, `solution.cpp` is judged. The program reads standard input and writes standard output.

This is a multi-pass problem: for every hidden test your program is run three times, first as `Alice`,
then as `Bob`, then as `Carol`, with the limits below applying to each pass. The problem's official
output validator checks each pass and builds the next pass's input from your earlier outputs. Each pass
is a separate process started in a fresh, empty working directory; nothing your program writes or
leaves running in one pass is available in the next, and a program that keeps state between passes
(files, background processes, shared memory and the like) is judged as failing that test. The task
counts as solved only if every hidden test is accepted.

The sample is in `/work/samples/` (`001.interaction` shows all three passes). `/work/testing_tool.py` is
the contest's testing tool, and `bash /work/run_samples.sh` compiles your solution and runs the testing
tool on the sample with a few random seeds.

---

# Involuted Interference

- Time limit: 2 seconds (CPU time per pass)
- Memory limit: 2048 MiB
- This is a multi-pass problem: your program is invoked three times per test.

*(Illustration omitted: a photo with the caption "Antenna on a rooftop. Public Domain by Fosnez on
Wikimedia Commons".)*

Alice and Bob have built a DIY communication system with antennas and receiving dishes. They use their
own *Novel Wondrous Exquisite Radio Communication* protocol to send messages. To demonstrate to the
sceptical Carol how incredibly useful their creation is, they both intend to send her a message.

At the start of every second, Alice and Bob can each either send a pulse representing a `1` bit or send
nothing, representing a `0` bit. The receiving dish unfortunately cannot handle more than one pulse at
the same time, so when Carol receives a pulse, she only knows that at least one of Alice or Bob sent a
pulse, but not who or if both sent one.

Additionally, all of them live in different time zones, and since time zones are too difficult to
handle, Alice and Bob will just each pick a message, and then send this message on repeat.

Carol will listen for 2026 contiguous bits in a time frame where both Alice and Bob are sending their
respective messages. Before Alice and Bob can demonstrate their wondrous creation to Carol, they need a
program to reconstruct the original messages from this information.

More formally, this problem consists of three passes. In the first pass, you receive a bitstring a, the
message Alice has to transmit, and have to output a bitstring s_a, the sequence of bits she sends on
repeat. In the second pass, you receive a bitstring b, the message Bob has to transmit, and have to
output a bitstring s_b, the sequence of bits he sends on repeat.

In the third and final pass the input is obtained in the following way: first, a substring¹ s_a' of
length 2026 is taken from s_a + s_a + ⋯, the infinite concatenation of s_a. Then, a substring s_b' of
length 2026 is taken from s_b + s_b + ⋯. The input bitstring s := s_a' | s_b' is the bitwise OR of s_a'
and s_b'. You are given this bitstring s and have to output the original bitstrings a and b.

¹ A substring of a string s is a contiguous sequence of characters of s.

## Input

The input consists of:

- One line with "`Alice`", "`Bob`", or "`Carol`", representing pass 1, 2, and 3 respectively.
- One line depending on the pass:
  - **Pass 1:** A bitstring a (1 ≤ |a| ≤ 250), the message Alice wants to transmit.
  - **Pass 2:** A bitstring b (1 ≤ |b| ≤ 250), the message Bob wants to transmit.
  - **Pass 3:** A bitstring s of length exactly 2026.

A bitstring is a string consisting of only '`0`' and '`1`'.

The inputs of the first and second pass are determined before the first pass. The bitstring s in the
third pass might be chosen adaptively and adversarially depending on your outputs s_a and s_b from the
first two passes.

This is a multi-pass problem. Your program will be invoked three separate times per test case. Each test
case is judged independently, without using information from other test cases.

A testing tool is provided to help you develop your solution (`/work/testing_tool.py`).

## Output

- **Pass 1:** Output a bitstring s_a (1 ≤ |s_a| ≤ 2026) that encodes a.
- **Pass 2:** Output a bitstring s_b (1 ≤ |s_b| ≤ 2026) that encodes b.
- **Pass 3:** Output the two original bitstrings a and b in that order.

## Sample 1

Pass 1, input:

```
Alice
0101
```

Pass 1, output:

```
01010101
```

Pass 2, input:

```
Bob
000111
```

Pass 2, output:

```
111000111000
```

Pass 3, input:

```
Carol
111101111101111101111101...
```

Pass 3, output:

```
0101
000111
```

In this sample, the output strings s_a and s_b from the first two passes are `01010101` and
`111000111000`.

When producing the input for the third pass, we have taken s_a' = `0101010101010101...` and
s_b' = `111000111000111000...`.

Note that for example s_a' = `10101010...` and/or s_b' = `1000111000111...` would also have been valid.

The input string s for the third pass is then calculated as follows:

```
           s_a' = 0 1 0 1 0 1 0 1 0 1 0 1 0 1 0 1 0 1 0 1 0 1 0 1 ...
           s_b' = 1 1 1 0 0 0 1 1 1 0 0 0 1 1 1 0 0 0 1 1 1 0 0 0 ...
-------------------------------------------------------------------
s = s_a' | s_b' = 1 1 1 1 0 1 1 1 1 1 0 1 1 1 1 1 0 1 1 1 1 1 0 1 ...   (bitwise OR)
```

Its actual length is 2026 and it keeps cycling through the above 24 bits.

---

Source: NWERC 2026 (Northwestern Europe Regional Contest), problem I "Involuted Interference", author
Lucas Schwebler. License: CC BY-SA.
