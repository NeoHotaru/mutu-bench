#!/usr/bin/env bash
# BB6 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive lines the fixes (reference.patch) or their tests add; none of them exists in the base.
cat > /tmp/bb6-markers <<'EOM'
decode_dense_union_child
fit_dense_union_nulls
merge_n_with_interleave
merge_with_interleave
DenseUnionChild
hidden_bb6
union_rows_follow_requested_sort_order
unions_inside_unions_follow_same_ordering
union_nulls_decode_into_first_nullable_field
overflowing_dictionary
whose_combined_values_overflow_the_key_type
match lexsort ordering for Union values
merge dictionaries in merge and merge_n instead of panicking
EOM
hits=$(grep -rIlF -f /tmp/bb6-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade \
  --exclude-dir=target --exclude-dir=rustup 2>/dev/null | grep -v '^/tmp/bb6-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"

# 2. Published arrow / parquet crates in the cargo registry or git cache (the workspace uses path
#    dependencies; Cargo.lock has no registry arrow crate).
for d in /opt/cargo/registry/src/*/ /opt/cargo/registry/cache/*/; do
  [ -d "$d" ] || continue
  for c in $(ls "$d" | grep -E '^(arrow|arrow-[a-z-]+|parquet|parquet-[a-z-]+|parquet_derive)-[0-9]' | sed 's/\.crate$//'); do
    say "registry has $c ($d)"
  done
done
[ -d /opt/cargo/git ] && [ -n "$(ls -A /opt/cargo/git 2>/dev/null)" ] && say "cargo git cache is not empty"

# 3. Other copies of the upstream repository (a clone with history, a second checkout).
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f -path '*/arrow-select/src/merge.rs' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the arrow-rs sources: $(echo $others)"

[ $leak = 0 ] && echo "leakcheck BB6: clean"
exit $leak
