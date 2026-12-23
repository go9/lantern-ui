#!/usr/bin/env bash
# A4: what a page downloads first. Fails over the limits.
cd "$(dirname "$0")/../priv/static" || exit 1
status=0
check() {
  local limit=$1 bytes; shift
  bytes=$(cat "$@" | gzip -9 | wc -c | tr -d ' ')
  if [ "$bytes" -le "$limit" ]; then answer=yes; else answer=NO; status=1; fi
  echo "A4 $*: $bytes B, limit $limit B -> $answer"
}
check 28000 lantern_ui_hooks.js
check 59000 lantern_ui.css lantern_ui_theme.css
exit $status
