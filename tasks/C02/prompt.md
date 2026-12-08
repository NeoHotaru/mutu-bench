Solve the following competitive programming problem. The statement is also in `/work/statement.md`.

Write your solution to **`/work/solution.cpp`** (C++20, compiled with `g++ -std=gnu++20 -O2 -pipe`)
**or** **`/work/solution.py`** (Python 3.11, run with PyPy: `pypy3`, as on the contest judge). If both
exist, `solution.cpp` is judged. The program reads standard input and writes standard output.

Your solution is judged on the hidden official test data with the limits below (CPU time and memory
per test); every answer is checked by the problem's output validator (the starting attractions may be
listed in any order). The task counts as solved only if every test is accepted. The samples are in
`/work/samples/`. `bash /work/run_samples.sh` compiles your solution and checks it on the samples with
`/work/check.py`.

---

# Journeying Contestant Problem

- Time limit: 8 seconds (CPU time per test)
- Memory limit: 2048 MiB

You have arrived in beautiful Karlsruhe for NWERC and you cannot wait to explore the city.
Unfortunately, your teammates do not quite share your enthusiasm. They would rather stay at the hotel
and get some sleep before NWERC.

After some negotiation, they agree to do one simple sightseeing trip. You will start at one attraction
and walk to another one. Your teammates had one more condition: you must take the shortest available
route. They will notice even the slightest detour.

But perhaps there is still hope: can you find a route that *just so happens* to pass by every attraction
while still being a shortest route from one attraction to another?

Find all starting attractions from which this devious plan can be executed.

*(Figure J.1 omitted: a map of Karlsruhe showing the six attractions of Sample Input 3 (1 Botanical
Garden, 2 Karlsruhe Palace, 3 Market Square, 4 Natural History Museum, 5 Zoo, 6 KIT) and its 13 one-way
connections labelled with their travel times, with two routes highlighted.)* Caption: Illustration of
Sample Input 3. There are two routes that visit every attraction on a shortest route: the blue route
follows 1 → 2 → 6 → 3 → 4 → 5 and takes 48 minutes, while the orange route follows 5 → 4 → 3 → 1 → 2 → 6
and takes 50 minutes.

## Input

The input consists of:

- One line with two integers n and m (2 ≤ n, m ≤ 2·10⁵), the number of attractions and one-way
  connections.
- m lines, the i-th of which contains three integers u, v, and w (1 ≤ u, v ≤ n, u ≠ v, 1 ≤ w ≤ 10⁹),
  describing a one-way connection from attraction u to attraction v taking w minutes.

Between any two attractions, there is at most one direct connection in each direction. Every attraction
can be reached from every other attraction using one-way connections.

## Output

Output the number of starting attractions from which some shortest route to some attraction visits every
attraction. Then, output all these starting attractions, in any order.

## Sample 1

Input:

```
3 3
1 2 2
2 3 1
3 1 1
```

Output:

```
3
1 2 3
```

## Sample 2

Input:

```
4 6
4 3 9
1 4 5
2 3 4
4 2 7
3 4 6
3 1 3
```

Output:

```
0
```

## Sample 3

Input:

```
6 13
1 2 5
2 6 11
3 1 9
3 4 6
4 3 4
4 5 16
5 4 21
6 3 10
2 1 7
6 2 13
3 2 14
5 3 26
4 1 14
```

Output:

```
2
5 1
```

---

Source: NWERC 2026 (Northwestern Europe Regional Contest), problem J "Journeying Contestant Problem",
author Lucas Schwebler. License: CC BY-SA. The omitted figure used photos from Wikimedia Commons and map
data © OpenStreetMap contributors (ODbL).
