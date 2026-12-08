#!/usr/bin/env bash
# The F1 test run (grade.sh, and the flaky rerun): the hidden tests/unit/bitroar.tcl and the units around bitmaps,
# strings and the command table, 6 test clients. --durable: a failing or crashing test does not abort the run.
# --timeout 600: a test that makes no progress for 10 minutes (e.g. a bit-by-bit scan of a 2^63-bit range) ends it.
cd /work || exit 3
./runtest --clients 6 --durable --timeout 600 \
  --single unit/bitroar --single unit/bitops --single unit/bitfield --single unit/type/string \
  --single unit/introspection --single unit/introspection-2 --single unit/acl --single unit/info-command \
  --single unit/keyspace 2>&1
