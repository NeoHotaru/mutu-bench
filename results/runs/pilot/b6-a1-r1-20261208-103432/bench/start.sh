export CLAUDE_CODE_OAUTH_TOKEN="$(cat /agent-home/claude/.oauth-token)"; rm -f /agent-home/claude/.oauth-token
cd /work
exec timeout --signal=TERM --kill-after=60 90m claude -p --model claude-opus-5-5 --effort high --output-format stream-json --verbose \
  --permission-mode bypassPermissions --tools "Task,Bash,PowerShell,Read,Edit,Write,Glob,Grep,NotebookEdit,TodoWrite" --strict-mcp-config < /bench/prompt.txt
