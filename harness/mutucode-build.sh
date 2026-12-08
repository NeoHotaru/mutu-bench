#!/usr/bin/env bash
# Build the MutuCode version under test into the Docker volume bench-mutucode. Arms 3 and 5 mount it
# read-only at /opt/mutucode. Builds the committed HEAD of the given repo (uncommitted edits are not
# included) and records the commit in /opt/mutucode/BENCH_COMMIT, which every run copies into meta.json.
#   bash harness/mutucode-build.sh [repo-dir]
set -euo pipefail
export MSYS_NO_PATHCONV=1
REPO="${1:-D:/codex-work/mutucode-security}"
COMMIT="$(git -C "$REPO" rev-parse HEAD)"
dirty="$(git -C "$REPO" status --porcelain --untracked-files=no | wc -l)"
[ "$dirty" = 0 ] || echo "warning: $dirty tracked files have uncommitted changes; building the committed HEAD $COMMIT only"
if docker ps -a --filter volume=bench-mutucode --format '{{.Names}}' | grep -q .; then
  echo "bench-mutucode is in use by: $(docker ps -a --filter volume=bench-mutucode --format '{{.Names}}' | tr '\n' ' ')"; exit 1
fi
docker volume rm bench-mutucode >/dev/null 2>&1 || true
docker volume create bench-mutucode >/dev/null
git -C "$REPO" archive --format=tar HEAD | docker run --rm -i --user root -e COMMIT="$COMMIT" \
  -v bench-mutucode:/opt/mutucode mutu-bench/agent bash -c '
set -e
cd /opt/mutucode
tar xf -
npm install -g pnpm@10 >/dev/null 2>&1
pnpm install --frozen-lockfile --reporter=silent
pnpm build > /tmp/build.log 2>&1 || { tail -30 /tmp/build.log; exit 1; }
echo "$COMMIT" > BENCH_COMMIT
chown -R agent:agent /opt/mutucode
du -sh /opt/mutucode | cut -f1
'
echo "bench-mutucode = MutuCode $COMMIT"
