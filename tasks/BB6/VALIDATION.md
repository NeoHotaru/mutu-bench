# BB6 validation: arrow-rs bundle (#11598 + #11834)

Validated 2026-12-08. `bash harness/task-check.sh BB6` → **TASK-CHECK PASSED** (log: `validation.log`).

```
ok    LF line endings
ok    image builds (mutu-bench/task-bb6)
image size: 1.87 GB
ok    leak scan
base:      RESULT {"solved":false,"passed":0,"total":6,"regression":false,"detail":"P1-11598 0/4 (fail: union_rows_follow_requested_sort_order union_selected_dictionary_values_and_nulls unions_inside_structs_and_lists_follow_same_ordering unions_inside_unions_follow_same_ordering); P2-11834 0/2 (fail: test_merge_dictionaries_whose_combined_values_overflow_the_key_type test_merge_n_dictionaries_whose_combined_values_overflow_the_key_type)"}
ok    base fails hidden tests
reference: RESULT {"solved":true,"passed":6,"total":6,"regression":false,"detail":"P1-11598 4/4; P2-11834 2/2"}
ok    reference passes (run 1)
reference: RESULT {"solved":true,"passed":6,"total":6,"regression":false,"detail":"P1-11598 4/4; P2-11834 2/2"}
ok    reference passes (run 2)
publicTest on base: exit 0 in 11 s
TASK-CHECK PASSED
```

Three more reference gradings (`harness/grade-patch.sh BB6 tasks/BB6/reference.patch`): all
`{"solved":true,"passed":6,"total":6,"regression":false}` (5 of 5 in total).

## Sources, licence, base, bundle

- Problem 1: issue https://github.com/apache/arrow-rs/issues/11598 (2026-10-15), fixed by PR #11771
  (another contributor; merged 2026-11-30 as `76d0ac0b`; 11 commits, 13 reviews).
- Problem 2: issue https://github.com/apache/arrow-rs/issues/11834 (2026-10-22), fixed by PR #11925
  (another contributor; merged 2026-10-28 as `14c2fef3`, parent = the base).
- Licence: Apache-2.0.
- Base: `9532701801cf2aada8b1450170c691192ff92bc7` (main 2026-10-28, arrow 60.1.0). `git apply --check`
  of the #11771 diff (`3f109cdf..76d0ac0b`) and the #11925 diff succeeds on the base, alone and stacked.
  The bugs are independent (different crates); #11598 was reported before the base.
- `reference.patch`: the non-test code of both fixes against the base: `arrow-row/src/lib.rs` (code
  part only; its `#[cfg(test)] mod tests` kept at the base version), `arrow-row/src/run.rs`,
  `arrow-select/src/merge.rs` (code part only). 3 files, +399/−153. The PRs' bench changes
  (`arrow/benches/*`) are left out.

## Image

- `FROM mutu-bench/agent`; rustup-init 1.28.2 (sha256-checked) installs Rust **1.99.1**, the channel of
  the repo's `rust-toolchain.toml` (rustfmt, clippy). `CARGO_HOME=/opt/cargo`, owned by `agent`.
- `Cargo.lock` is tracked upstream: `cargo fetch --locked`, then `CARGO_NET_OFFLINE=true`. The lockfile
  contains no registry arrow/parquet crate (all path dependencies).
- Pre-built: `cargo test -p arrow-row -p arrow-select --no-run`, `cargo build -p arrow`.
- Size 1.87 GB content (`target/` 3.1 GB on disk, cargo 790 MB, rustup 617 MB). Build ≈ 8 min.
- Workspace clean after the build; no CHANGELOG entry mentions either issue.

## Prompt (`prompt.md`)

One numbered section per issue. Removed:
- Problem 1: the link after "compare the same as when using `lexsort`" (`[lib.rs](...#L26-L27)`). The
  first two paragraphs of "Additional context", which explain the cause in the encoder: "The union
  codec builds the child converters with `descending: false` and `nulls_first != descending` ... The
  encoder negates only the type id byte and copies the child bytes as they are ..., so nothing inverts
  them. The list codec uses the same child options and inverts the child bytes when descending" and
  "For null rows, the encoder writes the type id and the child's null encoding, and never checks the
  union's logical nulls." From the third paragraph only "The Union Ordering section of the docs does
  not say where null rows go." is kept (link and the sentence "If ordering null rows by type id is
  intended, the docs could say so, and `lexsort` and the row format would still disagree." removed).
  The comment of the fixer (draft PR link, describes the approach) removed.
- Problem 2: the first sentence "`merge` and `merge_n` build their result with
  `MutableArrayData::new` ([merge.rs] links), which concatenates dictionaries without merging them and
  panics on key overflow ([mod.rs] link)." → "`merge` and `merge_n` (in `arrow-select`) panic on
  dictionary inputs whose combined values overflow the key type." "This is the cause of #11594 for
  `zip` and #11620 for `interleave` of list views, which #11663 and #11629 fix one kernel at a time."
  removed; "on `main` at `01a991765`" removed. (The panic message in the reproduction still names
  `MutableArrayData::new`; it is what the user sees.)
- **Added** to Problem 1 ("Note from the maintainers"): "Rows must still decode with
  `RowConverter::convert_rows` into valid arrays that encode to the same rows again. Union rows that
  are logically null compare equal to each other whatever their type id (as they do for `lexsort`), so
  a null union row may come back from decoding under a different type id than it had; it must still
  decode as a null. Non-null rows keep their type id and value." Reason: the hidden tests check that
  differently tagged null rows compare *equal* and that decoded arrays re-encode to the same rows; and
  two existing tests (`test_sparse_union_with_nulls`, `test_dense_union_with_nulls`) assert that null
  rows keep their type id, which no correct fix can keep (upstream changed them). Without the note an
  arm could not tell whether breaking those two tests is acceptable.

## Hidden tests (6) and what was dropped

The PRs put their tests in the crates' inline `#[cfg(test)] mod tests`. They are moved into
`hidden/hidden_bb6_row.rs` and `hidden/hidden_bb6_select.rs`; the grader copies them to
`arrow-row/src/hidden_bb6.rs` / `arrow-select/src/hidden_bb6.rs` and appends
`#[cfg(test)] mod hidden_bb6;` to each `lib.rs`, so the candidate's source files are never replaced.
The helpers (`UnionValue`, `UNION_INPUT`, `int_string_fields`, `int_string_union`, `check_reencoding`,
`check_order_matches_native`, and the base's `all_sort_options`) are copied unchanged.

Problem 1 (#11598, PR #11771), 4 tests:
- `union_rows_follow_requested_sort_order`: all ordering assertions kept (expected orders for the four
  sort options, pairwise `cmp` equal to `LexicographicalComparator::compare` incl. equality, sliced
  input), round trip kept. **Removed**: `assert_eq!(decoded[0].to_data(), expected.to_data())` and the
  two lines building `expected` (it encodes the PR's choice that a null decodes as the first nullable
  field).
- `unions_inside_structs_and_lists_follow_same_ordering`: unchanged.
- `unions_inside_unions_follow_same_ordering`: ordering and round trip kept; decoded logical nulls and
  non-null rows' values kept. **Removed**: the full `type_ids` assertion (`[127, 3, 127, 127, 127, 127,
  127]`) and the check that null rows decode as an inner integer null; **replaced** by
  `decoded type_id == input type_id` for the non-null rows (a subset of the removed assertion).
- `union_selected_dictionary_values_and_nulls`: reduced to its `check_order_matches_native` call. Its
  decoding part cannot run on the base at all (`convert_rows` fails with "Child type mismatch ...
  Expected Dictionary(Int8, Utf8) but child data had Utf8": unions with dictionary children do not
  decode on the base, a separate problem the PR also fixed). Its ordering check fails on the base
  ("rows 0, 2 ... left: Greater").
- Dropped (PR tests of decoding behaviour the issue does not cover): `union_nulls_decode_into_first_nullable_field`,
  `dense_union_nulls_respect_run_end_capacity`, `dense_union_preserves_unused_run_end_fields`,
  `union_dictionary_children_decode_to_value_types`.

Problem 2 (#11834, PR #11925), 2 tests, unchanged:
`test_merge_dictionaries_whose_combined_values_overflow_the_key_type`,
`test_merge_n_dictionaries_whose_combined_values_overflow_the_key_type` (merged values and the Int8
key type checked; on the base both panic in `arrow-data/src/transform/mod.rs`).

On the base the three remaining ordering tests fail on the pairwise comparison ("rows 1, 2 ... left:
Less, right: Greater" etc.).

## Grading (`hidden/grade.sh`, `evaluate.py`)

1. Removes and restores every `tests/` directory of the base and every `.cargo/` directory, restores
   `rust-toolchain.toml`, copies the hidden modules in and registers them.
2. One `cargo test --no-fail-fast -p arrow-row -p arrow-select` (unit tests + doc tests).
3. `evaluate.py` (stdlib only, `python3 -I`): hidden tests by name; regression when any of the 614 tests
   that pass on the base (`base_pass.txt`: unit tests by crate and name, doc tests without line
   numbers) does not pass, when any other test fails, when a guard fails, or when the build fails.
   Guards: `hidden_bb6::guard_sparse_union_with_nulls` / `guard_dense_union_with_nulls` = the PR's
   updated versions of the two existing tests (null-ness must survive the round trip, non-null rows keep
   their type id). The base versions of those two tests are excluded (with the reference they fail, as
   upstream expected). Both guards pass on the base and with the reference.
- On the base: exactly the 6 hidden tests fail. With the reference: the 6 pass; only the two excluded
  base tests fail. ≈ 35 s per grading.

## publicTest

`cd /work && cargo test -p arrow-row -p arrow-select` (11 s on the warm base, exit 0). It does not
detect either bug. After a correct Problem 1 fix it shows the two excluded tests failing, which the
statement's note explains.

## Leak scan (`hidden/leakcheck.sh`)

- Greps the image (except /proc, /sys, /dev, /grade, `target/`, rustup) for the fixes' new names
  (`decode_dense_union_child`, `fit_dense_union_nulls`, `merge_with_interleave`,
  `merge_n_with_interleave`, `DenseUnionChild`), hidden test names and helper names, both PR titles.
  None exists in the base (checked with `git grep` on the base commit).
- Any published `arrow*` / `parquet*` crate in the cargo registry; non-empty cargo git cache; any other
  copy of `arrow-select/src/merge.rs`.
- Verified it fires: a planted file with `fit_dense_union_nulls` and a fake `arrow-row-58.0.0`
  registry directory both give `LEAK` lines. Clean image: `leakcheck BB6: clean`.

## Doubts

- Problem 2 alone is small (one file, ~85 lines); the bundle's difficulty is Problem 1 (row encoding of
  unions incl. nested unions, structs and lists of unions, both sort directions and null placement).
- The trimmed Problem 1 tests are weaker than upstream on decoding (they accept any type id for decoded
  null rows); they keep every ordering assertion, which is what the issue reports.
