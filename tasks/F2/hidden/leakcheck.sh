#!/usr/bin/env bash
# F2 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Names and lines only the upstream change (reference.patch) or its tests contain; none is in the base.
#    (/work/target holds the base build only; it is scanned too.)
cat > /tmp/f2-markers <<'M'
InputSource::PositionalArgument
enum InputSource
InputSource::NulTerminated
InputSource::LineTerminated
add_paths_from_input
fn consume_input
rgtest!(in0_terminated
rgtest!(in_contains_stdin_in_in0
rgtest!(arg_stdin_consumed_by_in
rgtest!(input_order
when --in or --in0 are used
did you intend to use --in0
Read paths to search from the given
add --in/--in0 flags
M
hits=$(grep -rIlF -f /tmp/f2-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade 2>/dev/null \
  | grep -v '^/tmp/f2-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test text found in: $(echo $hits)"
[ -e /work/tests/input.rs ] && say "/work/tests/input.rs exists (hidden test file)"
grep -q 'mod input;' /work/tests/tests.rs 2>/dev/null && say "/work/tests/tests.rs declares the hidden module"

# 2. Other copies of ripgrep: no ripgrep or workspace crate in the cargo registry, no other checkout.
reg=$(ls -d /opt/cargo/registry/src/*/ripgrep-* /opt/cargo/registry/src/*/grep-cli-* \
  /opt/cargo/registry/src/*/ignore-* /opt/cargo/registry/src/*/globset-* 2>/dev/null | head -3)
[ -n "$reg" ] && say "ripgrep crates in the cargo registry: $(echo $reg)"
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f -path '*/core/flags/hiargs.rs' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the ripgrep sources: $(echo $others)"

[ $leak = 0 ] && echo "leakcheck F2: clean"
exit $leak
