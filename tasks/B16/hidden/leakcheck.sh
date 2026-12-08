#!/usr/bin/env bash
# B16 leak scan, run inside the agent image. Prints LEAK lines and exits 1 on any leak.
leak=0
say() { echo "LEAK: $*"; leak=1; }

# 1. Distinctive lines the fix (reference.patch) or its tests add; none of them exists in the base tree.
cat > /tmp/b16-markers <<'EOF'
encoded_key_path
key.to_toml_key()
variant.to_toml_key()
self.encoded_key.clone()
encoded_key: Option<Vec<String>>
fn attr_key
io.containerd.grpc
Ensure all keys are encoded
EOF
hits=$(grep -rIlF -f /tmp/b16-markers / \
  --exclude-dir=proc --exclude-dir=sys --exclude-dir=dev --exclude-dir=grade \
  --exclude-dir=target --exclude-dir=rustup 2>/dev/null | grep -v '^/tmp/b16-markers$' | head -5)
[ -n "$hits" ] && say "fix or hidden-test lines found in: $(echo $hits)"

# 2. Published releases of the workspace crates in the cargo registry or git cache. The only allowed
#    one is toml 0.5.11 (an old release the benchmarks crate compares against, long before the bug).
for d in /opt/cargo/registry/src/*/ /opt/cargo/registry/cache/*/; do
  [ -d "$d" ] || continue
  for c in $(ls "$d" | grep -E '^(toml|toml_edit|toml_writer|toml_parser|toml_datetime|serde_spanned|serde_toml)-[0-9]' | sed 's/\.crate$//'); do
    [ "$c" = toml-0.5.11 ] || say "registry has $c ($d)"
  done
done
[ -d /opt/cargo/git ] && [ -n "$(ls -A /opt/cargo/git 2>/dev/null)" ] && say "cargo git cache is not empty"

# 3. Other copies of the upstream repository (a clone with history, a second checkout).
others=$(find / \( -path /proc -o -path /sys -o -path /dev -o -path /work \) -prune -o \
  -type f -path '*/ser/document/buffer.rs' -print 2>/dev/null | head -3)
[ -n "$others" ] && say "another copy of the toml sources: $(echo $others)"

[ $leak = 0 ] && echo "leakcheck B16: clean"
exit $leak
