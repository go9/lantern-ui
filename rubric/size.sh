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
# A file and what it imports right away, each once. The rest loads on demand.
first() {
  local todo=("$1") seen=" " file
  while [ ${#todo[@]} -gt 0 ]; do
    file=${todo[0]}; todo=("${todo[@]:1}")
    [[ $seen == *" $file "* ]] && continue
    seen+="$file "; echo "$file"
    # All chunks are in one folder, and name each other as ./x.js.
    todo+=($(grep -oE '(from|import)"[^"]+"' "$file" | cut -d'"' -f2 | sed 's|^.*/|chunks/|'))
  done
}
check 28000 $(first lantern_ui_hooks.js)
check 59000 lantern_ui.css lantern_ui_theme.css
check 12000 $(first lantern_ui_agent.js)
check 30000 lantern_ui_agent.css
check 3000 lantern_ui_preset_beautiful.css
# More than the other preset: ember also shapes panels, tables and the bar. Only an app that asks for it loads it.
check 4100 lantern_ui_preset_ember.css
exit $status
