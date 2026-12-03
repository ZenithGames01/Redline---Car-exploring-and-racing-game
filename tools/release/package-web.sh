#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$repo_root"
output=${1:-"$repo_root/build/release"}
mkdir -p "$output"
output=$(realpath "$output")
godot_bin=${GODOT_BIN:-godot}

package_web() {
  local preset=$1 directory=$2 archive=$3
  mkdir -p "$directory"
  "$godot_bin" --headless --path game --export-release "$preset"
  python3 tools/release/installable_web.py "$directory"
  cp LICENSE docs/{CREDITS,INSTALL}.md "$directory/"
  (
    cd "$directory"
    zip -q "$output/$archive" index.* icon-*.png redline.webmanifest install-web.js offline-worker.js \
      LICENSE CREDITS.md INSTALL.md
  )
}

package_web Web build/web redline-website.zip
if [[ -f game/assets/low_poly_supplied/street_vehicles.glb ]]; then
  package_web "Web Supplied" build/web-supplied redline-website-private.zip
fi
