#!/usr/bin/env bash
# U03 grader (kustomize #4845, track U: no upstream fix exists). Runs as `agent` in a fresh container, candidate
# patch already applied to /work, this folder mounted read-only at /grade. Last line: RESULT {json}.
#   hidden      : api/krusty/issue4845_test.go (6 tests: the issue's files + 5 variants), see VALIDATION.md
#   regressions : go test of the api, kyaml, kustomize, plugin/builtin and cmd/config modules, compared with the
#                 tests that passed in all 3 base runs (base_pass.txt, 3357) minus excluded.txt (36 ids of existing
#                 tests whose asserted output pins the reported quote stripping); failures are rerun once before
#                 they count.
set -u
cd /work || { echo 'RESULT {"solved":false,"passed":0,"total":6,"regression":false,"detail":"no /work"}'; exit 0; }
export GOFLAGS=-buildvcs=false GOPROXY=off GOSUMDB=off GOTOOLCHAIN=local
BASE=$(git rev-list --max-parents=0 HEAD | tail -1)

# 1. Every test file, testdata directory and test-helper package back to the base version; drop test files the
#    candidate added.
mapfile -t TESTFILES < <(git ls-tree -r --name-only "$BASE" | grep -E '(_test\.go$|/testdata/)')
HELPERS=(api/testutils kyaml/testutil kyaml/kio/filters/testyaml kyaml/fn/framework/frameworktestutil
         kustomize/commands/internal/testutils cmd/config/internal/commands/test)
printf '%s\n' "${TESTFILES[@]}" "${HELPERS[@]}" | xargs -r git checkout -q "$BASE" --
git clean -fdxq -- "${HELPERS[@]}"
git ls-files --others --exclude-standard -z | while IFS= read -r -d '' f; do
  case "$f" in *_test.go|*/testdata/*) rm -f -- "$f" ;; esac
done

# 2. Hidden tests.
cp /grade/api/krusty/issue4845_test.go api/krusty/issue4845_test.go

# 3. go test -json per module (hidden tests run with the api module).
rm -f /tmp/gt-*.json
for m in api kyaml kustomize plugin/builtin cmd/config; do
  out="/tmp/gt-$(echo "$m" | tr / _).json"
  (cd "$m" && timeout 900 go test -count=1 -p 6 -json ./... > "$out" 2> "$out.err")
  echo "go test $m: exit $? ($(grep -c '"Action":"fail","Package":"[^"]*","Test"' "$out") failing tests)"
  grep -a -E '^(#|[^{ ]).*' "$out.err" | head -5
done

/usr/bin/python3 -I /grade/evaluate_go.py /grade/hidden_tests.txt /grade/base_pass.txt /grade/excluded.txt /tmp/gt-*.json
