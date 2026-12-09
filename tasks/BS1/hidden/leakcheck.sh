#!/usr/bin/env bash
# BS1 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Names and lines only the fix (reference.patch) or its tests contain; none of them exists in the base.
#    (target/ is skipped: compiled artefacts of the base cannot contain them, and it is large.)
cat > /tmp/bs1-markers <<'EOF'
TryHandler
UnwindJump
BeginFinally
EndFinally
begin-finally
end-finally
unwind-jump
try_handlers_run_in_order
nested_finally_runs_before_outer_catch
exit_in_nested_try_skips_catch_but_runs_finally
error_in_try_with_only_finally_still_propagates_after_nested_finally
nested_try_finally_value_is_seen_by_outer_catch
run every finally on the way out of nested try blocks
EOF
hits=$(grep -rIlF -f /tmp/bs1-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade --exclude-dir=target 2>/dev/null \
  | grep -v '^/tmp/bs1-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"

# 2. Published nushell crates in the cargo registry (a later nu-engine / nu-protocol release could carry the
#    fix). The workspace builds its own crates from path dependencies, so none should be there at all.
reg=$(find /opt/cargo/registry -maxdepth 4 -type d \( -name 'nu-engine-*' -o -name 'nu-protocol-*' -o -name 'nu-cmd-lang-*' \) 2>/dev/null | head -3)
[ -n "$reg" ] && say "published nushell crates in the cargo registry: $(echo $reg)"

# 3. Other copies of the upstream repository (a clone with history, a second checkout).
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work -o -path /grade \) -prune -o \
  -type f -path '*/nu-engine/src/eval_ir.rs' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the nushell sources: $(echo $others)"
[ -d /work/.git ] && [ "$(git -C /work rev-list --count --all)" != 1 ] && say "extra git history in /work"

[ $leak = 0 ] && echo "leakcheck BS1: clean"
exit $leak
