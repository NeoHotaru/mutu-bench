#!/usr/bin/env bash
# usage: run_case.sh <gleam binary> <case dir> <target>
# Builds the case as its own Gleam project (no dependencies) in /tmp and runs it on the target; the
# program prints one line "<check> <index> <result>" per checked value.
set -u
G="$1"; CASE="$2"; TARGET="$3"
name=$(basename "$CASE")
dir=/tmp/u05-cases/$TARGET/$name
rm -rf "$dir" && mkdir -p "$dir/src"
printf 'name = "%s"\nversion = "1.0.0"\n' "$name" > "$dir/gleam.toml"
shared=$(dirname "$CASE")
cp "$CASE/$name.gleam" "$shared/report.gleam" "$shared/u05_ffi.erl" "$shared/u05_ffi.mjs" "$dir/src/"
cd "$dir" && timeout 300 "$G" run --no-print-progress --target "$TARGET" 2> "$dir/stderr.txt"
