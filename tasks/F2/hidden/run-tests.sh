#!/usr/bin/env bash
# The F2 test run (used by grade.sh and for the flaky rerun): ripgrep's CLI integration tests (tests/, which run the
# rg binary) and the tests of the other workspace crates. Left out for every candidate: the unit tests inside the rg
# binary (crates/core), which use its private flag-parsing types (LowArgs, parse_low_raw, ...) that an
# implementation may legitimately change; and doctests (keyed by line numbers).
cd /work || exit 3
export CARGO_NET_OFFLINE=true CARGO_TERM_COLOR=never
cargo test --offline --no-fail-fast -p ripgrep --test integration 2>&1
cargo test --offline --no-fail-fast --workspace --exclude ripgrep --tests 2>&1
