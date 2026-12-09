#!/usr/bin/env bash
# Writes tasks/R075/reference.patch (adds /work/solution.cpp = one of our validation solutions in hidden/private/:
# reference.cpp by default, or baseline.cpp) so that harness/task-check.sh or harness/grade-patch.sh can grade it.
# The solutions are ours but kept out of git with the other private files (they must never reach an agent), so
# reference.patch is git-ignored too; delete it after the check.
#   bash tasks/R075/make_reference_patch.sh [reference|baseline] && bash harness/task-check.sh R075; rm tasks/R075/reference.patch
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/hidden/private/${1:-reference}.cpp"
[ -f "$SRC" ] || { echo "missing $SRC"; exit 1; }
n="$(wc -l < "$SRC" | tr -d ' ')"
{
  printf 'diff --git a/solution.cpp b/solution.cpp\nnew file mode 100644\n--- /dev/null\n+++ b/solution.cpp\n@@ -0,0 +1,%s @@\n' "$n"
  tr -d '\r' < "$SRC" | sed 's/^/+/'
} > "$HERE/reference.patch"
echo "wrote $HERE/reference.patch ($n lines, from $(basename "$SRC"))"
