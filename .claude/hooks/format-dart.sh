#!/usr/bin/env bash
# PostToolUse(Edit|Write) — auto-format the edited Dart file with the pinned SDK.
set -euo pipefail
PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(pwd)}"

FILE="$(cat | (command -v jq >/dev/null 2>&1 \
  && jq -r '.tool_input.file_path // empty' \
  || python3 -c 'import sys,json;print(json.load(sys.stdin).get("tool_input",{}).get("file_path",""))' 2>/dev/null || true))"

[ -z "${FILE:-}" ] && exit 0
case "$FILE" in
  *.dart) ;;
  *) exit 0 ;;
esac
[ -f "$FILE" ] || exit 0

if command -v fvm >/dev/null 2>&1; then
  (cd "$PROJECT_DIR" && fvm dart format "$FILE" >/dev/null 2>&1) || true
else
  dart format "$FILE" >/dev/null 2>&1 || true
fi
exit 0
