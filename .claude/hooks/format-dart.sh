#!/usr/bin/env bash
# PostToolUse hook: auto-format the .dart file Claude just wrote/edited.
# Receives the tool call JSON on stdin; extracts tool_input.file_path.
# Formats ONLY that file (never the whole tree). Always exits 0.
#
# Works without jq (common on fresh Windows machines): falls back to a grep
# extraction of "file_path" and un-escapes JSON backslashes.

set +e

input=$(cat)

if command -v jq >/dev/null 2>&1; then
  file=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty' 2>/dev/null)
else
  # File paths never contain a double quote, so a plain [^"]* match is enough.
  file=$(printf '%s' "$input" \
    | tr -d '\n' \
    | grep -o '"file_path"[[:space:]]*:[[:space:]]*"[^"]*"' \
    | head -1 \
    | sed -e 's/^"file_path"[[:space:]]*:[[:space:]]*"//' -e 's/"$//' -e 's/\\\\/\\/g')
fi

[ -z "$file" ] && exit 0

case "$file" in
  *.dart)
    if command -v dart >/dev/null 2>&1; then
      dart format "$file" >/dev/null 2>&1
    fi
    ;;
esac

exit 0
