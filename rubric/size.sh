#!/usr/bin/env bash
# A4: what a page downloads first. Fails over the limits.
cd "$(dirname "$0")/../priv/static" || exit 1
status=0
check() {
  local limit=$1 bytes=0; shift
  for file in "$@"; do bytes=$((bytes + $(gzip -9c "$file" | wc -c))); done
  if [ "$bytes" -le "$limit" ]; then answer=yes; else answer=NO; status=1; fi
  echo "A4 $*: $bytes B, limit $limit B -> $answer"
}
check 28000 lantern_ui_hooks.js
check 59000 lantern_ui.css lantern_ui_theme.css
# With the chunks it imports right away. The components load on demand.
# 13500: the prompt bar, the search and the sidebar are in the first file on this line, and 4 KB of it is there with lantern_ui_hooks.js.
check 13500 lantern_ui_agent.js $(grep -oE 'import[^(]{0,200}"\./chunks/[^"]+"' lantern_ui_agent.js | grep -oE 'chunks/[^"]+')
check 30000 lantern_ui_agent.css
exit $status
