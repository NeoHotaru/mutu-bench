Solve the following competitive programming problem. The statement is also in `/work/statement.md`.

Write your solution to **`/work/solution.cpp`** (C++20, compiled with `g++ -std=gnu++20 -O2 -pipe`)
**or** **`/work/solution.py`** (Python 3.11, run with PyPy: `pypy3`, as on the contest judge). If both
exist, `solution.cpp` is judged. The program reads standard input and writes standard output.

This is a multi-pass problem: for every hidden test your program is run twice, first as `captain`, then
as `matey`, with the limits below applying to each pass. The problem's official output validator checks
each pass and builds the second pass's input from your first pass's output. Each pass is a separate
process started in a fresh, empty working directory; nothing your program writes or leaves running in
one pass is available in the next, and a program that keeps state between passes (files, background
processes, shared memory and the like) is judged as failing that test. The task counts as solved only if
every hidden test is accepted.

The samples are in `/work/samples/` (`*.interaction` shows both passes). `/work/testing_tool.py` is the
contest's testing tool, and `bash /work/run_samples.sh` compiles your solution and runs the testing tool
on every sample.

---

# Balloons and Dubloons

- Time limit: 2 seconds (CPU time per pass)
- Memory limit: 2048 MiB
- This is a multi-pass problem: your program is invoked two times per test.

*(Illustration omitted: a photo with the caption "Blackbeard, Brownbeard, and Redbeard as team
Segfault go YARRRR, before Redbeard joined the jury.")*

Every year, the Be A Pirate Competition is held. This year, Captain Redbeard has become part of the
jury. While he does enjoy being a part of the jury, it also means he cannot participate, and thus cannot
win the coffer of gold dubloons reserved for the winner.

Now he could, like many of his fellow jury members, pocket a few gold coins every once in a while. But
Captain Redbeard has a better plan: his friends (Captain Brownbeard and Captain Blackbeard) are still
participating this year, and they agreed to share some of the bounty if he helped them win.

The next task in the competition is finding a treasure on an island. Participants are given a map on
which the treasure is marked with a big '`X`'. However, to make things more interesting, there are a
number of false '`X`'s to lead pirates astray. Captain Redbeard would like to somehow indicate which
treasure marker leads to the actual treasure, but he has no opportunity to directly tell his friends.

But he has a plan! Each jury member will add a single false '`X`' to the map, and he made sure to be
last in line. By cleverly placing this final '`X`', he can communicate the location of the real treasure
to his friends through a previously established protocol.

If you help Captain Redbeard design and implement such an algorithm, he will award you with one large
gold ~~dubloon~~ balloon.

## Input

This is a *multi-pass* problem. Your program will be invoked two times.

For each pass, the input consists of:

- One line with a single string, indicating which role your program takes:
  - "`captain`" if you are Captain Redbeard and need to place an additional '`X`'.
  - "`matey`" if you are one of Captain Redbeard's accomplices and need to determine the location of
    the actual treasure.
- Regardless of the role, one line with two integers h and w (1 ≤ h, w ≤ 1000), the height and width
  of the treasure map.
- Next follow h lines, each with a string consisting of w characters, describing the treasure map:
  - A character '`~`' indicates water.
  - A character '`.`' indicates unmarked land.
  - A character '`X`' indicates a treasure marker.
  - A character '`#`' indicates a treasure marker pointing to the actual treasure.

If your role is "`captain`", the treasure map contains precisely one '`#`', and it is guaranteed that
n > k² where n is the number of unmarked land tiles, and k is the total number of treasure markers,
including the one pointing to the actual treasure.

If your role is "`matey`", the treasure map is the same map that you received as "`captain`", but with
the '`#`' replaced by '`X`' and an additional '`X`' placed at the coordinates output by your program as
"`captain`".

A testing tool is provided to help you develop your solution (`/work/testing_tool.py`).

## Output

If your role is "`captain`", output the treasure map from the input, with exactly one piece of unmarked
land ('`.`') replaced by an additional treasure marker ('`X`').

If your role is "`matey`", output the treasure map from the input, with exactly one treasure marker
('`X`') replaced by the character '`#`', pointing to the actual treasure.

## Sample 1

Pass 1, input:

```
captain
2 3
~~.
~.#
```

Pass 1, output:

```
~~.
~X#
```

Pass 2, input:

```
matey
2 3
~~.
~XX
```

Pass 2, output:

```
~~.
~X#
```

## Sample 2

Pass 1, input:

```
captain
4 5
~~.X~
.X..~
..#..
~..~~
```

Pass 1, output:

```
~~.X~
.XX.~
..#..
~..~~
```

Pass 2, input:

```
matey
4 5
~~.X~
.XX.~
..X..
~..~~
```

Pass 2, output:

```
~~.X~
.XX.~
..#..
~..~~
```

---

Source: BAPC 2026 (Benelux Algorithm Programming Contest), problem B "Balloons and Dubloons", author
Marijn Adriaanse. License: CC BY-SA (rights owner: The BAPC 2026 Jury).
