#!/usr/bin/env bash
# One-time setup of the benchmark sandbox. Safe to run again: every step checks what already exists.
# Run from Git Bash on the host:  bash harness/setup.sh
#
#   bench-internal     internal Docker network: containers on it have no route out
#   bench-proxy        the only way out. mitmproxy with guard.py: model API hosts only, decrypts them and
#                      refuses requests that declare web/browser tools (fail closed), logs every decision
#   bench-mitm-certs   the proxy's CA (private key never leaves this volume)
#   bench-agent-home   CLI logins only (Claude token, Codex auth.json); see LOGIN below
#   mutu-bench/agent   base image for every arm (agent/Dockerfile), trusts the proxy CA
set -euo pipefail
export MSYS_NO_PATHCONV=1

HERE="$(cygpath -m "$(cd "$(dirname "$0")" && pwd)" 2>/dev/null || (cd "$(dirname "$0")" && pwd))"
DATA="${BENCH_DATA:-F:/mutu-bench-data}"
# mitmproxy 12.3.1, pinned by digest so the frozen plan always runs the same proxy.
MITM_IMAGE="mitmproxy/mitmproxy@sha256:2711066c855659b5af8b1dbb84494ed3eff69b42ece439c60b4fe09a2db829d4"
ALLOW_HOSTS="api.anthropic.com,chatgpt.com,auth.openai.com"

mkdir -p "$DATA/logs"
docker network inspect bench-internal >/dev/null 2>&1 || docker network create --internal bench-internal
docker volume create bench-agent-home >/dev/null
docker volume create bench-mitm-certs >/dev/null

# Proxy CA: generated once inside the volume, owned by the proxy's user (uid 1000).
if ! docker run --rm --user root --entrypoint sh -v bench-mitm-certs:/certs "$MITM_IMAGE" -c 'test -f /certs/mitmproxy-ca.pem'; then
  docker run --rm --user root --entrypoint sh -v bench-mitm-certs:/certs "$MITM_IMAGE" -c \
    'chown 1000:1000 /certs && su mitmproxy -s /bin/sh -c "timeout 8 mitmdump --set confdir=/certs -q" || true'
fi
docker run --rm --user root --entrypoint sh -v bench-mitm-certs:/certs "$MITM_IMAGE" -c \
  'chown -R 1000:1000 /certs && chmod 600 /certs/mitmproxy-ca.pem /certs/mitmproxy-ca.p12'
docker run --rm --user root --entrypoint cat -v bench-mitm-certs:/certs "$MITM_IMAGE" /certs/mitmproxy-ca-cert.pem \
  > "$HERE/agent/bench-mitm-ca.crt"

# The proxy writes its log as uid 1000; a log file left by an older root-run proxy would block that.
if [ -f "$DATA/logs/proxy.jsonl" ] && ! docker run --rm --entrypoint sh -v "$DATA/logs:/logs" "$MITM_IMAGE" -c 'test -w /logs/proxy.jsonl'; then
  mv "$DATA/logs/proxy.jsonl" "$DATA/logs/proxy.$(date +%Y%m%d-%H%M%S).jsonl"
fi

if ! docker container inspect bench-proxy >/dev/null 2>&1; then
  docker run -d --name bench-proxy --restart unless-stopped \
    -e ALLOW_HOSTS="$ALLOW_HOSTS" \
    -v bench-mitm-certs:/certs -v "$DATA/logs:/logs" -v "$HERE/mitm:/addon:ro" \
    "$MITM_IMAGE" mitmdump --listen-port 3128 --set confdir=/certs --set block_global=false \
      --set connection_strategy=lazy -q -s /addon/guard.py >/dev/null
  docker network connect bench-internal bench-proxy
fi

docker build -q -t mutu-bench/agent "$HERE/agent" >/dev/null
echo "Sandbox ready. Check it with: bash harness/selftest.sh"

# LOGIN (once, interactive; the credentials stay in the bench-agent-home volume):
#   Claude: run `claude setup-token` in a container on the bridge network, save the token to
#           /agent-home/claude/.oauth-token (mode 600). Runs pass it as CLAUDE_CODE_OAUTH_TOKEN.
#   Codex:  `codex login --device-auth` in a container (device-code login must be enabled in the
#           ChatGPT account's security settings first).
