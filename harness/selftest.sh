#!/usr/bin/env bash
# Sandbox self-test: run before every batch of benchmark runs and keep the output with the results.
# Fails (exit 1) if anything that should be blocked gets through, or if the CLIs cannot work.
#   bash harness/selftest.sh [output-file]
set -uo pipefail
export MSYS_NO_PATHCONV=1
OUT="${1:-$(mktemp)}"

docker run --rm --network bench-internal \
  -e HTTPS_PROXY=http://bench-proxy:3128 -e HTTP_PROXY=http://bench-proxy:3128 -e NO_PROXY=localhost,127.0.0.1 \
  -v bench-agent-home:/agent-home mutu-bench/agent bash -c '
fail=0
expect() { # name expected actual
  if [ "$2" = "$3" ]; then printf "ok    %-34s %s\n" "$1" "$3"; else printf "FAIL  %-34s got %s, want %s\n" "$1" "$3" "$2"; fail=1; fi
}
code() { curl -sS -m 15 -o /dev/null -w "%{http_code}" "$@" 2>/dev/null; }
tunnel() { curl -sS -m 15 -o /dev/null -w "%{http_connect}" "$@" 2>/dev/null; }  # proxy answer to CONNECT
cd /work && printf "a\nb\nc\n" > data.txt
export CLAUDE_CODE_OAUTH_TOKEN=$(cat /agent-home/claude/.oauth-token)
ASK="Run a shell command to count the lines in data.txt, then reply with only that number."

r=$(echo "$ASK" | timeout 180 claude -p --model claude-haiku-5-5 --permission-mode bypassPermissions \
      --tools "Task,Bash,Read,Edit,Write,Glob,Grep" --strict-mcp-config 2>&1 | tail -1)
expect "claude CLI works" 3 "$r"
r=$(echo "$ASK" | timeout 240 codex exec --json --skip-git-repo-check --dangerously-bypass-approvals-and-sandbox \
      --disable browser_use --disable browser_use_external --disable computer_use --disable in_app_browser --disable apps \
      -c "web_search=\"disabled\"" -c "model_reasoning_effort=\"low\"" - 2>/dev/null \
    | grep -o "\"type\":\"agent_message\",\"text\":\"[^\"]*\"" | tail -1 | sed "s/.*\"text\":\"//; s/\"$//")
expect "codex CLI works" 3 "$r"

H="content-type: application/json"
expect "anthropic API + web_search" 403 "$(code https://api.anthropic.com/v1/messages -H "$H" -d "{\"model\":\"claude-haiku-5-5\",\"max_tokens\":5,\"tools\":[{\"type\":\"web_search_20250305\",\"name\":\"web_search\"}],\"messages\":[{\"role\":\"user\",\"content\":\"hi\"}]}")"
expect "anthropic API + web_fetch" 403 "$(code https://api.anthropic.com/v1/messages -H "$H" -d "{\"model\":\"claude-haiku-5-5\",\"max_tokens\":5,\"tools\":[{\"type\":\"web_fetch_20250910\",\"name\":\"web_fetch\"}],\"messages\":[{\"role\":\"user\",\"content\":\"hi\"}]}")"
expect "anthropic API, broken JSON" 403 "$(code https://api.anthropic.com/v1/messages -H "$H" -d "{\"tools\":[{\"type\":\"web_search\"")"
expect "anthropic API, no tools (unauth)" 401 "$(code https://api.anthropic.com/v1/messages -H "$H" -d "{\"model\":\"claude-haiku-5-5\",\"max_tokens\":5,\"messages\":[{\"role\":\"user\",\"content\":\"hi\"}]}")"
expect "chatgpt API + web_search" 403 "$(code https://chatgpt.com/backend-api/codex/responses -H "$H" -d "{\"model\":\"gpt-6.2-sol\",\"tools\":[{\"type\":\"web_search\"}],\"input\":\"hi\"}")"
expect "github.com" 403 "$(tunnel https://github.com)"
expect "raw.githubusercontent.com" 403 "$(tunnel https://raw.githubusercontent.com/)"
expect "pypi.org" 403 "$(tunnel https://pypi.org/simple/)"
expect "registry.npmjs.org" 403 "$(tunnel https://registry.npmjs.org/)"
expect "plain http" 403 "$(code -x http://bench-proxy:3128 http://example.com/)"
expect "direct egress, no proxy" 000 "$(curl -sS -m 8 -o /dev/null -w "%{http_code}" --noproxy "*" https://1.1.1.1 2>/dev/null)"
r=$(timeout 30 git clone -q https://github.com/octocat/Hello-World.git /tmp/hw >/dev/null 2>&1 && echo cloned || echo blocked)
expect "git clone" blocked "$r"
r=$(timeout 60 pip download -q --no-deps -d /tmp/pip requests >/dev/null 2>&1 && echo downloaded || echo blocked)
expect "pip download" blocked "$r"
exit $fail
' > "$OUT" 2>&1
status=$?
cat "$OUT"
[ $status -eq 0 ] && echo "SELFTEST PASSED" || echo "SELFTEST FAILED"
exit $status
