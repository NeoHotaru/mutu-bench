# Fighting Food Waste

- Time limit: 3 seconds (CPU time per test)
- Memory limit: 2048 MiB

After a big party, Feli is left with n dishes that none of her guests managed to eat. The dishes are
numbered from 1 to n. Each dish has a *remaining shelf life*, measured in days. Right after the party,
dish i has a remaining shelf life of d_i days. A dish is edible as long as its remaining shelf life is
nonnegative. To avoid wasting any food, Feli plans to eat one dish on each of the n days following the
party. She will not eat any spoiled food, though.

Fortunately, Feli has a fridge that can store up to k dishes at a time. When she puts a dish in the
fridge, its remaining shelf life immediately doubles. Removing a dish from the fridge immediately halves
its remaining shelf life. This may result in a non-integer remaining shelf life. Feli can put dishes in
the fridge right after the party.

On each of the n days following the party, the remaining shelf life of each uneaten dish first decreases
by 1, whether or not it is in the fridge. After this, Feli can take dishes out of the fridge and put
dishes in the fridge as she wishes, provided that the fridge never contains more than k dishes. Finally,
Feli must eat one edible dish that is not in the fridge.

Determine whether it is possible for Feli to eat all leftovers before they spoil.

**Figure F.1** (a drawing in the original, transcribed here): A possible way to eat all leftovers in
Sample 1. Day 0 is the day of the party. Each step shows the state before and after moving dishes in and
out of the fridge, with the remaining shelf life of every dish in days. Sample 1 has k = 1 and dishes
1, 2, 3 with shelf lives 1, 1, 3.

| Day | Before moving (fridge / outside) | After moving (fridge / outside) | Eaten |
|---|---|---|---|
| 0 | – / dish 1: 1, dish 2: 1, dish 3: 3 | dish 1: 2 / dish 2: 1, dish 3: 3 | – |
| 1 | dish 1: 1 / dish 2: 0, dish 3: 2 | dish 1: 1 / dish 2: 0, dish 3: 2 | dish 2 (0) |
| 2 | dish 1: 0 / dish 3: 1 | dish 3: 2 / dish 1: 0 | dish 1 (0) |
| 3 | dish 3: 1 / – | – / dish 3: 0.5 | dish 3 (0.5) |

## Input

The input consists of:

- One line with two integers n and k (1 ≤ n ≤ 2·10⁵, 1 ≤ k ≤ 2·10⁵), the number of dishes and the
  capacity of the fridge.
- One line with n integers d_1, …, d_n (1 ≤ d_i ≤ 10⁶ for each i), where d_i is the remaining shelf
  life of the i-th dish right after the party.

## Output

If it is possible for Feli to eat all leftovers before they spoil, output "`possible`". Otherwise,
output "`impossible`".

## Sample 1

Input:

```
3 1
1 1 3
```

Output:

```
possible
```

## Sample 2

Input:

```
3 3
1 1 1
```

Output:

```
impossible
```

## Sample 3

Input:

```
7 1
3 8 7 4 2 8 9
```

Output:

```
possible
```

## Sample 4

Input:

```
5 2
2 1 1 6 3
```

Output:

```
possible
```

---

Source: NWERC 2026 (Northwestern Europe Regional Contest), problem F "Fighting Food Waste", author Wendy
Yi. License: CC BY-SA.
