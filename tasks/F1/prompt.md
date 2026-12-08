The following feature was requested for Redis, whose repository is checked out in `/work`. Implement it.

---

# Add BITRANGEINTARRAY for native bitmap enumeration

## Bitmap enumeration

Add `BITRANGEINTARRAY key start end [BYTE|BIT] [LIMIT count] [ZEROS]`, which returns the offsets of the set bits in
a range, or of the clear bits with `ZEROS`, as an ascending integer array. Offsets are numbered as in
`GETBIT`/`SETBIT`: bit 0 is the most significant bit of the first byte.

```
> SETBIT k 1 1 / SETBIT k 7 1 / SETBIT k 9 1 / SETBIT k 30 1
> BITRANGEINTARRAY k 0 -1                -> 1 7 9 30
> BITRANGEINTARRAY k 1 -1                -> 9 30      (bytes 1..end)
> BITRANGEINTARRAY k 5 10 BIT            -> 7 9
> BITRANGEINTARRAY k 24 31 BIT ZEROS     -> 24 25 26 27 28 29 31
> BITRANGEINTARRAY k 30 100 BIT ZEROS    -> 31        (clamped to the value)
> BITRANGEINTARRAY k 0 -1 BIT LIMIT 1    -> 1
> BITRANGEINTARRAY k 2 -1 BIT LIMIT 2    -> 7 9       (next page)
> BITRANGEINTARRAY k 0 -1 LIMIT 1        -> 1 7       (BYTE: completes byte 0)
```

### Command behavior

- Read-only. Works on string values and native bitmaps under either `bitmap-default-roaring` setting. Strings are
  read in place, so their bytes, type, encoding and expiration are unchanged.
- `start` and `end` are required and follow `BITCOUNT` range semantics: inclusive, `BYTE` by default or `BIT`,
  negative indexes count from the end, out-of-range ends are clamped, and a reversed range is empty. Without
  `LIMIT`, the reply length equals `BITCOUNT key start end [unit]` for set bits; with `ZEROS` it is the number of
  bits in the range minus that count. `0 -1` covers the whole value.
- `ZEROS` returns the clear bits instead of the set bits. The range never extends past the end of the value: unlike
  `BITPOS key 0`, which reports the first bit past the end of an all-ones value, `ZEROS` returns only clear bits
  inside the value.
- `LIMIT count` returns the lowest `count` offsets in the range and stops the scan once they are found. `LIMIT 0`
  returns an empty array and a negative count is an error (`ERR LIMIT can't be negative`, as for other commands'
  `LIMIT`). To page:
  - `BIT`: the reply stops at `count`; pass the last returned offset + 1 as the next `start`. A reply with fewer
    than `count` offsets ends the scan.
  - `BYTE`: the reply also completes the byte holding the last offset, so it can hold up to 7 more; pass that byte
    + 1 (last offset / 8 + 1) as the next `start`. For an unchanged value, pages never repeat or skip offsets.
    Separate calls do not share a snapshot.
- `BYTE`/`BIT`, `LIMIT` and `ZEROS` follow the range in any order. A repeated option takes its last value.
- Missing keys and empty values return an empty array, and other types return `WRONGTYPE`. There is no fixed
  result-count cap; client output-buffer limits still apply, and enumeration stops once an output-buffer limit
  schedules the client to close.

### Scale

Native bitmaps can be very large and sparse (offsets up to just below 2^63) or hold billions of set bits in long
runs. The command must stay fast on them: a call must return well within a second even when the requested range
starts near 2^63 or covers billions of set bits, so its cost cannot grow with the position or length of the range.

Your work is checked with hidden tests (the Tcl test suite), and the existing tests must keep passing.
