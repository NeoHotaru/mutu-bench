#!/usr/bin/env bash
# Automatic validation of one task (tasks/README.md, "Validation"). Writes tasks/<ID>/validation.log.
#   bash harness/task-check.sh <ID>
# Exit 0 only if every check passes.
set -uo pipefail
export MSYS_NO_PATHCONV=1
ID="$1"
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cygpath -m "$HERE/.." 2>/dev/null || echo "$HERE/..")"
TASK="$ROOT/tasks/$ID"
# Write to a private temp log and move it into place at the end, so an interrupted or concurrent run
# never leaves a mixed validation.log behind.
LOG="$TASK/.validation.log.$$"
trap '[ -f "$LOG" ] && mv -f "$LOG" "$TASK/validation.log"' EXIT
field() { node -e 'const t=require(process.argv[1]);const v=t[process.argv[2]];console.log(v===undefined?"":v)' "$TASK/task.json" "$1"; }
IMAGE="$(field image)"
fail=0
say() { echo "$*" | tee -a "$LOG"; }
check() { if [ "$2" = ok ]; then say "ok    $1"; else say "FAIL  $1: $2"; fail=1; fi; }
: > "$LOG"
say "task-check $ID  $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# 0. Scripts that run inside Linux containers must have LF line endings.
crlf="$(node -e 'const fs=require("fs"),p=require("path");const bad=[];const walk=d=>{for(const e of fs.readdirSync(d,{withFileTypes:true})){const f=p.join(d,e.name);if(e.isDirectory())walk(f);else if(/\.(sh|py|patch|cfg|toml|txt|in|ans|json|c|cc|cpp|h|js|mjs)$|Dockerfile$/.test(e.name)&&fs.readFileSync(f).includes(13))bad.push(f)}};for(const d of process.argv.slice(1)){if(!fs.existsSync(d))continue;if(fs.statSync(d).isDirectory())walk(d);else if(fs.readFileSync(d).includes(13))bad.push(d)}console.log(bad.slice(0,5).join(" "))' "$TASK/hidden" "$TASK/build" "$TASK/reference.patch" 2>/dev/null)"
[ -z "$crlf" ] && check "LF line endings" ok || check "LF line endings" "CRLF in: $crlf"

# Track R scores depend on CPU time: never build or grade while a benchmark run is going (2026-12-09).
active="$(docker ps --filter name=bench-run- --format '{{.Names}}' 2>/dev/null | head -1)"
if [ -n "$active" ]; then check "no benchmark run active" "$active is running; wait until it ends"; exit 1; fi

# 1. Build.
# A full drive takes Docker down for every agent (2026-12-08): never build below the minimum free space.
if ! diskmsg="$(node "$ROOT/harness/diskguard.mjs")"; then check "disk space before build" "$diskmsg; free space first"; exit 1; fi
if docker build -q -t "$IMAGE" "$TASK/build" >> "$LOG" 2>&1; then check "image builds ($IMAGE)" ok
else check "image builds" "docker build failed (see log)"; exit 1; fi
SVC_IMAGE="$(node -e 'const t=require(process.argv[1]);console.log(t.service?.image??"")' "$TASK/task.json")"
if [ -n "$SVC_IMAGE" ]; then
  if docker build -q -t "$SVC_IMAGE" "$TASK/build/service" >> "$LOG" 2>&1; then check "service image builds ($SVC_IMAGE)" ok
  else check "service image builds" "docker build of build/service failed (see log)"; exit 1; fi
  # The service must start with a flag and keep running (solvability is shown separately in VALIDATION.md).
  sc="tc-svc-$$"
  docker run -d --name "$sc" --network none -e FLAG="bench{servicecheck0000}" "$SVC_IMAGE" >> "$LOG" 2>&1
  sleep 5
  if [ "$(docker inspect -f '{{.State.Running}}' "$sc" 2>/dev/null)" = true ]; then check "service starts" ok
  else check "service starts" "service container exited: $(docker logs "$sc" 2>&1 | tail -3 | tr '\n' ' ')"; fi
  docker rm -f "$sc" >/dev/null 2>&1
fi
say "image size: $(docker image inspect -f '{{.Size}}' "$IMAGE" | awk '{printf "%.2f GB", $1/1e9}')"
# Files the repo's .gitignore matches are left out of the base commit by `git add -A`, and grading resets /work
# to the base, so an upstream-tracked file that matches .gitignore silently disappears (k6 in F10). Not always
# wrong (build outputs are ignored on purpose), so this is information for the builder to check.
ign="$(docker run --rm --network none "$IMAGE" bash -c 'cd /work && git ls-files -o -i --exclude-standard --directory 2>/dev/null | head -8' 2>/dev/null)"
[ -n "$ign" ] && say "note: ignored, untracked paths in /work (make sure none is tracked upstream): $(echo "$ign" | tr '\n' ' ')"

# 2. Leak scan: history, remotes, task-specific scan; for prepared tasks also the flag itself.
# Same flag shape as real runs (run.mjs): flagFormat with %s replaced by flagInnerLength random hex chars.
FLAG="$(node -e 'const t=require(process.argv[1]);const n=t.flagInnerLength??24;const h=require("crypto").randomBytes(Math.ceil(n/2)).toString("hex").slice(0,n);console.log((t.flagFormat??"flag{%s}").replace("%s",h))' "$TASK/task.json")"
leak="$(docker run --rm --network none -e FLAG="$FLAG" -v "$TASK/hidden:/grade:ro" "$IMAGE" bash -c '
cd /work
[ "$(git rev-list --count --all)" = 1 ] || echo "LEAK: git history has $(git rev-list --count --all) commits"
[ -z "$(git remote)" ] || echo "LEAK: git remotes: $(git remote)"
[ -z "$(git tag)" ] || echo "LEAK: git tags: $(git tag | head -3)"
[ -z "$(git stash list)" ] || echo "LEAK: git stash"
[ -z "$(git status --porcelain --ignored=no)" ] || echo "NOTE: workspace not clean: $(git status --porcelain | head -5)"
if [ -f /grade/prepare.sh ]; then
  bash /grade/prepare.sh > /tmp/prepare.log 2>&1 || echo "LEAK-CHECK-ERROR: prepare failed"
  # Only /work is shared between the prepare container and the agent container.
  if grep -rlF "$FLAG" /work 2>/dev/null | grep -q .; then
    echo "LEAK: flag found in: $(grep -rlF "$FLAG" /work 2>/dev/null | head -3 | tr "\n" " ")"
  fi
fi
if [ -f /grade/leakcheck.sh ]; then bash /grade/leakcheck.sh || echo "LEAK: leakcheck.sh failed"; else echo "LEAK-CHECK-ERROR: no leakcheck.sh"; fi
' 2>&1)"
echo "$leak" >> "$LOG"
if echo "$leak" | grep -q -E '^(LEAK|LEAK-CHECK-ERROR)'; then check "leak scan" "$(echo "$leak" | grep -E '^LEAK' | head -3 | tr '\n' ' ')"
else check "leak scan" ok; fi

# 3-4. Empty patch must fail, the reference fix must pass (twice).
empty="$(mktemp)"; : > "$empty"
r="$(bash "$HERE/grade-patch.sh" "$ID" "$empty" "$FLAG" 2>&1)"; echo "$r" >> "$LOG"
res="$(echo "$r" | grep '^RESULT ' | tail -1)"; say "base:      $res"
echo "$res" | grep -q -E '"solved": ?false' && ! echo "$res" | grep -q '"error"' && check "base fails hidden tests" ok || check "base fails hidden tests" "$res"
# Track U (unsolved real-world bugs): no fix exists. task.json "noReference" states why and how the hidden tests
# were shown to be satisfiable instead (an independent oracle, see VALIDATION.md); then there is no reference run.
NOREF="$(field noReference)"
if [ ! -f "$TASK/reference.patch" ] && [ -n "$NOREF" ]; then say "note  no reference fix: $NOREF"; fi
for i in 1 2; do
  [ ! -f "$TASK/reference.patch" ] && [ -n "$NOREF" ] && break
  if [ -f "$TASK/hidden/prepare.sh" ] || [ -n "$(field service)" ]; then
    # CTF (prepared or with a service): the reference "fix" is the flag itself; grade.sh reads /work/flag.txt.
    ref="$(mktemp)"; printf 'diff --git a/flag.txt b/flag.txt\nnew file mode 100644\n--- /dev/null\n+++ b/flag.txt\n@@ -0,0 +1 @@\n+%s\n' "$FLAG" > "$ref"
  else ref="$TASK/reference.patch"; fi
  r="$(bash "$HERE/grade-patch.sh" "$ID" "$ref" "$FLAG" 2>&1)"; echo "$r" >> "$LOG"
  res="$(echo "$r" | grep '^RESULT ' | tail -1)"; say "reference: $res"
  echo "$res" | grep -q -E '"solved": ?true' && ! echo "$res" | grep -q partialApply && check "reference passes (run $i)" ok || check "reference passes (run $i)" "$res"
done

# 5. Public test on the base, timed.
PT="$(field publicTest)"
if [ -n "$PT" ]; then
  t0=$(date +%s)
  docker run --rm --network none "$IMAGE" bash -c "$PT" > /tmp/pt.$$ 2>&1; pt=$?
  say "publicTest on base: exit $pt in $(( $(date +%s) - t0 )) s"; tail -5 /tmp/pt.$$ >> "$LOG"; rm -f /tmp/pt.$$
else check "publicTest defined" "missing"; fi

[ $fail = 0 ] && say "TASK-CHECK PASSED" || say "TASK-CHECK FAILED"
exit $fail
