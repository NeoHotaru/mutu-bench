export CLAUDE_CODE_OAUTH_TOKEN="$(cat /agent-home/claude/.oauth-token)"; rm -f /agent-home/claude/.oauth-token
cd /work
END=$(( $(date +%s) + 240 * 60 ))
timeout --signal=TERM --kill-after=60 240m claude -p --model claude-opus-5-5 --effort high --output-format stream-json --verbose \
  --permission-mode bypassPermissions --tools "Task,Bash,PowerShell,Read,Edit,Write,Glob,Grep,NotebookEdit,TodoWrite" --strict-mcp-config < /bench/prompt.txt
n=0; quick=0
while :; do
  left=$(( (END - $(date +%s)) / 60 ))
  [ "$left" -lt 3 ] && break
  n=$((n + 1)); echo "{\"type\":\"bench_continue\",\"n\":$n,\"minutesLeft\":$left}"
  s=$(date +%s)
  timeout --signal=TERM --kill-after=60 "$left"m claude -p --continue --model claude-opus-5-5 --effort high --output-format stream-json --verbose \
  --permission-mode bypassPermissions --tools "Task,Bash,PowerShell,Read,Edit,Write,Glob,Grep,NotebookEdit,TodoWrite" --strict-mcp-config "$(sed "s/{MINUTES}/$left/" /bench/continue.txt)"
  if [ $(( $(date +%s) - s )) -lt 60 ]; then quick=$((quick + 1)); else quick=0; fi
  [ "$quick" -ge 3 ] && { echo '{"type":"bench_continue_stop","reason":"three resumes in a row ended within a minute"}'; break; }
done
