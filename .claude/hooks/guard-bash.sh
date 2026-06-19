#!/usr/bin/env bash
# PreToolUse(Bash) guard — blocks dangerous commands and credential leaks.
# Exit 2 = block the tool call (stderr is shown to Claude). Exit 0 = allow.
set -euo pipefail

CMD="$(cat | (command -v jq >/dev/null 2>&1 \
  && jq -r '.tool_input.command // empty' \
  || python3 -c 'import sys,json;print(json.load(sys.stdin).get("tool_input",{}).get("command",""))' 2>/dev/null || true))"

block() { echo "BLOCKED by guard-bash: $1" >&2; exit 2; }

# 1) Never echo/commit a GitHub token (PAT was found in .git/config — see CODING_STANDARDS.md F1)
if printf '%s' "$CMD" | grep -Eq 'ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}'; then
  block "command contains a GitHub token. Revoke + rotate it; never paste tokens into commands."
fi

# 2) Catastrophic deletes
if printf '%s' "$CMD" | grep -Eq 'rm[[:space:]]+-rf?[[:space:]]+(/|~|\$HOME)([[:space:]]|$)'; then
  block "refusing 'rm -rf' on a root/home path."
fi

# 3) Force-push to main/master
if printf '%s' "$CMD" | grep -Eq 'git[[:space:]]+push.*(--force|-f)\b' \
   && printf '%s' "$CMD" | grep -Eq '\b(main|master)\b'; then
  block "force-push to main/master. Push to a feature branch and open a PR instead."
fi

# 4) Bare 'flutter' (this repo is FVM-pinned to 3.35.7 — use 'fvm flutter')
if printf '%s' "$CMD" | grep -Eq '(^|[;&|][[:space:]]*)flutter[[:space:]]'; then
  echo "WARN guard-bash: use 'fvm flutter' (repo is pinned to 3.35.7 via FVM)." >&2
fi

exit 0
