#!/usr/bin/env bash
# Builds the demo site (GitHub Pages) into _site/.
set -euo pipefail
cd "$(dirname "$0")/.."

moon build --target js --release
rm -rf _site
mkdir -p _site
cp examples/index.html _site/index.html
for demo in hello showcase media audio video; do
  mkdir -p "_site/$demo"
  # The pages load the debug build during development; point them at a copy
  # of the release build instead.
  sed "s|../../_build/js/debug/build/examples/$demo/$demo.js|./$demo.js|" \
    "examples/$demo/index.html" > "_site/$demo/index.html"
  cp "_build/js/release/build/examples/$demo/$demo.js" "_site/$demo/"
  if [ -d "examples/$demo/assets" ]; then
    cp -R "examples/$demo/assets" "_site/$demo/assets"
  fi
done
echo "Site built in _site/"
