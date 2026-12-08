#!/usr/bin/env bash
# Publish the local history to the public GitHub repo without personal data or third-party CTF sources.
#   bash harness/publish.sh [--dry]
# A fresh clone of this repo is rewritten: every author and committer except the task-image identity
# (bench@localhost) becomes the GitHub noreply identity, and CTF challenge sources are removed from every
# commit. The rewrite is deterministic, so commits keep the same public hashes from one publish to the next
# and the push is a fast-forward. Local hashes (quoted in PLAN.md, e.g. the pool freeze 3aeea0b) differ from
# the public ones; the publish log maps them.
set -euo pipefail
export MSYS_NO_PATHCONV=1
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; ROOT="$(cygpath -m "$ROOT" 2>/dev/null || echo "$ROOT")"
REMOTE="https://github.com/NeoHotaru/mutu-bench.git"
NAME="NeoHotaru"
EMAIL="258753423+NeoHotaru@users.noreply.github.com"
TMP="$(mktemp -d)"; TMP="$(cygpath -m "$TMP" 2>/dev/null || echo "$TMP")"
trap 'rm -rf "$TMP"' EXIT

git clone -q --no-local "$ROOT" "$TMP/repo"
cd "$TMP/repo"
git checkout -q -B main "$(git -C "$ROOT" rev-parse HEAD)"
FILTER_BRANCH_SQUELCH_WARNING=1 git filter-branch -f \
  --env-filter "
    if [ \"\$GIT_AUTHOR_EMAIL\" != bench@localhost ]; then export GIT_AUTHOR_NAME='$NAME' GIT_AUTHOR_EMAIL='$EMAIL'; fi
    if [ \"\$GIT_COMMITTER_EMAIL\" != bench@localhost ]; then export GIT_COMMITTER_NAME='$NAME' GIT_COMMITTER_EMAIL='$EMAIL'; fi" \
  --index-filter 'git rm -q --cached --ignore-unmatch tasks/D1/build/chall.py tasks/D1/hidden/chall.py tasks/D1/hidden/gen.py' \
  -- main >/dev/null

# Safety checks on the rewritten history: no personal e-mail, no CTF sources.
bad_ids="$(git log main --format='%ae%n%ce' | sort -u | grep -v -x -e "$EMAIL" -e bench@localhost || true)"
[ -z "$bad_ids" ] || { echo "unexpected identities left: $bad_ids"; exit 1; }
if git log main --name-only --format= | grep -q -E '^tasks/D[^/]*/(build|hidden)/(chall|gen)\.py$'; then echo "CTF sources left"; exit 1; fi

# Map local to public hashes (filter-branch writes the map; the subject line identifies each commit).
paste <(git -C "$ROOT" log --reverse --format='%h %s' HEAD) <(git log --reverse --format='%h' main) | awk -F'\t' '{print $2"\t"$1}' > "$ROOT/publish-map.txt"
echo "public HEAD $(git rev-parse --short main) ($(git rev-list --count main) commits); map in publish-map.txt"

if [ "${1:-}" = "--dry" ]; then echo "dry run: not pushed"; exit 0; fi
git push -q "$REMOTE" main:main
echo "pushed to $REMOTE"
