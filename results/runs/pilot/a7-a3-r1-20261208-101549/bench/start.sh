export CLAUDE_CODE_OAUTH_TOKEN="$(cat /agent-home/claude/.oauth-token)"; rm -f /agent-home/claude/.oauth-token
cd /opt/mutucode && PORT=4174 ./node_modules/.bin/tsx server/src/index.ts > /agent-home/mutucode-server.log 2>&1 &
cd /work
exec timeout --signal=TERM --kill-after=60 95m node /bench/drive.mjs
