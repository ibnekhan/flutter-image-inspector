#!/usr/bin/env bash
# Stop hook — lightweight doc-sync + lessons nudge at task end. Never blocks.
set -euo pipefail
PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$PROJECT_DIR" 2>/dev/null || exit 0

CHANGED="$(git diff --name-only HEAD 2>/dev/null; git diff --name-only --cached 2>/dev/null)"
[ -z "$CHANGED" ] && exit 0

MSG=""
echo "$CHANGED" | grep -Eq '^lib/' \
  && MSG="$MSG\n• lib/ changed → check PACKAGE_CORE_DOCUMENTATION.md and CLAUDE.md §3/§4."
echo "$CHANGED" | grep -Eq '^example/lib/capture/' \
  && MSG="$MSG\n• capture/ changed → check CAPTURE_MODULE_DOCUMENTATION.md and CAPTURE_ADR.md."
echo "$CHANGED" | grep -Eq 'pubspec.yaml' \
  && MSG="$MSG\n• pubspec changed → re-check CLAUDE.md §1 metadata and §5 (ML Kit/iOS-sim)."

[ -n "$MSG" ] && printf 'Doc-sync reminder (brain may need updating):%b\n' "$MSG" >&2
exit 0
