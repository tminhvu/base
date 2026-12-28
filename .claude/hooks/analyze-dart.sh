#!/usr/bin/env bash
# PostToolUse hook: run `dart analyze` on the changed .dart file and surface
# issues back to Claude. DISABLED by default — enable per machine in
# .claude/settings.local.json (see .claude/rules/dart/hooks.md).
#
# Exit 2 + stderr = the output is fed back to Claude as context (a plain
# exit 0 with stderr is only shown in the transcript, Claude never sees it).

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
  *.dart) ;;
  *) exit 0 ;;
esac

command -v dart >/dev/null 2>&1 || exit 0

# Walk up to the nearest pubspec.yaml. Stop when dirname stops changing —
# on Windows `dirname C:` returns `C:` forever, so a `!= "/"` check loops.
dir=$(dirname "$file")
while [ ! -f "$dir/pubspec.yaml" ]; do
  parent=$(dirname "$dir")
  [ "$parent" = "$dir" ] && exit 0
  dir=$parent
done

output=$(cd "$dir" && timeout 60 dart analyze "$file" 2>&1)
status=$?
if [ $status -ne 0 ] && [ $status -ne 124 ]; then
  printf '[analyze-dart] %s\n' "$output" >&2
  exit 2
fi

exit 0
