cd /work
exec timeout --signal=TERM --kill-after=60 30m codex exec --json --skip-git-repo-check --dangerously-bypass-approvals-and-sandbox --disable browser_use --disable browser_use_external --disable computer_use --disable in_app_browser --disable apps -c 'web_search="disabled"' \
  -m gpt-6.2-sol -c 'model_reasoning_effort="xhigh"' -C /work - < /bench/prompt.txt
