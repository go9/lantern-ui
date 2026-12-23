#!/usr/bin/env bash
# Serves the demo site, built with this copy of lantern_ui, on PORT (default 4071).
# usage: rubric/demo.sh <folder for the demo>
set -euo pipefail

PIN=eb242ca5ed692ae3a13fa838781523057d4a48df # go9/lantern-demo, branch component/guide
REPO=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$1" && cd "$1"
[ -d .git ] || { git init -q && git remote add origin https://github.com/go9/lantern-demo; }
git fetch -q --depth 1 origin "$PIN" && git checkout -qf FETCH_HEAD

mkdir -p deps && rm -rf deps/lantern_ui && ln -s "$REPO" deps/lantern_ui
# The demo pins a commit of lantern_ui; use this folder instead.
perl -0pi -e 's/\{:lantern_ui,.*?\}/{:lantern_ui, path: "deps\/lantern_ui", override: true}/s' mix.exs
grep -q 'path: "deps/lantern_ui"' mix.exs
mix deps.get
mix esbuild.install --if-missing
mix assets.build
PORT=${PORT:-4071} exec mix run --no-halt
