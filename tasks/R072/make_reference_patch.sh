#!/usr/bin/env bash
# Writes tasks/R072/reference.patch (adds /work/solution.cpp = the validation baseline from
# hidden/private/baseline.cpp) so that harness/task-check.sh can grade it. The baseline is ours but kept out of
# git with the other private files, so reference.patch must not be committed either: delete it after the check
# (or add tasks/R*/reference.patch to .gitignore).
#   bash tasks/R072/make_reference_patch.sh && bash harness/task-check.sh R072; rm tasks/R072/reference.patch
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/hidden/private/baseline.cpp"
[ -f "$SRC" ] || { echo "missing $SRC"; exit 1; }
n="$(wc -l < "$SRC" | tr -d ' ')"
{
  printf 'diff --git a/solution.cpp b/solution.cpp\nnew file mode 100644\n--- /dev/null\n+++ b/solution.cpp\n@@ -0,0 +1,%s @@\n' "$n"
  tr -d '\r' < "$SRC" | sed 's/^/+/'
} > "$HERE/reference.patch"
echo "wrote $HERE/reference.patch ($n lines)"
