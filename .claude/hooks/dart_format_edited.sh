#!/usr/bin/env bash
# PostToolUse hook: runs `dart format` on the .dart file Claude just edited or wrote.
#
# Most of this repo is not dart-format clean (1,333 of 1,468 files on 18 Dec 2026), and formatting one of those
# rewrites the whole file. So a file is formatted only when it is new (not in HEAD) or its committed version is
# already clean; then only the lines Claude changed can move. Otherwise Claude is told to match the style by hand.
# The hook never fails the edit: every problem just skips formatting.

input=$(cat)
if command -v jq >/dev/null 2>&1; then
  file=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty' 2>/dev/null)
else
  file=$(printf '%s' "$input" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("tool_input",{}).get("file_path",""))' 2>/dev/null)
fi

case "$file" in *.dart) ;; *) exit 0 ;; esac
case "$file" in *.g.dart | *.freezed.dart | *.gr.dart | *.mocks.dart) exit 0 ;; esac
[ -f "$file" ] || exit 0
command -v dart >/dev/null 2>&1 || exit 0

root="${CLAUDE_PROJECT_DIR:-$(git -C "$(dirname "$file")" rev-parse --show-toplevel 2>/dev/null)}"
[ -n "$root" ] && cd "$root" || exit 0
rel="${file#"$root"/}"

if git cat-file -e "HEAD:$rel" 2>/dev/null; then
  if ! git show "HEAD:$rel" | dart format --output=none --set-exit-if-changed --stdin-name="$rel" >/dev/null 2>&1; then
    msg="dart format skipped for $rel: its committed version is not dart-format clean, so formatting would rewrite the whole file. Match the surrounding style by hand."
    if command -v jq >/dev/null 2>&1; then
      jq -n --arg m "$msg" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $m}}'
    fi
    exit 0
  fi
fi

dart format "$file" >/dev/null 2>&1
exit 0
