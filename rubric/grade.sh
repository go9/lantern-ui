#!/bin/bash
# Prints every scriptable rubric item of one component file, with its evidence.
# usage: rubric/grade.sh <file stem> [demo URL]     for instance: rubric/grade.sh date_picker http://localhost:4001
# Needs `mix deps.get`, `npm ci` and a Chromium browser (CHROME_PATH). Screenshots go to SHOTS.
set -u
stem="${1:?usage: rubric/grade.sh <file stem> [demo URL]}"
demo="${2:-https://lantern-demo.flickercloud.com}"
cd "$(dirname "$0")/.." || exit 1

# The demo names a page after the component; four files are called something else.
case "$stem" in
  form) slug=input ;;
  layout) slug=app-shell ;;
  menu) slug=menubar ;;
  state_glyph) slug=status-glyph ;;
  *) slug="${stem//_/-}" ;;
esac

if [ -z "${CHROME_PATH:-}" ]; then
  for browser in "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
    "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser" /usr/bin/google-chrome /usr/bin/chromium; do
    [ -x "$browser" ] && export CHROME_PATH="$browser" && break
  done
fi

export MIX_ENV=test
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
shots="${SHOTS:-${TMPDIR:-/tmp}/lantern-rubric}"
mix compile > "$out/compile" 2>&1 || { cat "$out/compile"; exit 1; }

# run <part> <command>: keeps the output, and the errors only when the command fails
run() {
  local part="$1"
  shift
  "$@" > "$out/$part" 2> "$out/$part.err" || { echo "$part FAILED"; tail -15 "$out/$part.err"; } >> "$out/$part"
}

doc_examples() {
  mix test test/lantern_ui/doc_examples_test.exs > "$out/q4" 2>&1 || { cat "$out/q4"; return; }
  local known
  known="$(grep "^$stem\." test/known_failures/doc_examples.txt)"
  if [ -n "$known" ]; then
    echo "Q4 examples that do not compile -> no"
    echo "$known"
  else
    echo "Q4 doc_examples_test.exs compiles every example -> yes"
  fi
}

run shots node rubric/shots.mjs "${demo%/}" "$slug" "$shots" &
run check mix run rubric/check.exs "$stem" &
run measure mix run rubric/measure.exs "$stem" &
run doc_examples doc_examples &
wait
run facts mix run rubric/facts.exs "$stem"

dirty="$([ -z "$(git status --porcelain)" ] || echo " with uncommitted changes")"
echo "== $stem at $(git rev-parse --short HEAD)$dirty, $(date +%F), demo $demo"
cat "$out/check" "$out/doc_examples" "$out/measure" "$out/shots" "$out/facts"
echo "screenshots: $shots/$slug-*.png"
echo "By hand: the tests of G1 and G3, the code shown on the page for Q6, the screenshots for Q7"
