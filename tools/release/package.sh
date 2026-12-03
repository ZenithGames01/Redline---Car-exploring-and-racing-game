#!/usr/bin/env bash
set -euo pipefail
umask 022

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$repo_root"
output=${1:-"$repo_root/build/release"}
mkdir -p "$output" build/{linux,windows,macos}
output=$(realpath "$output")
godot_bin=${GODOT_BIN:-godot}

"$godot_bin" --headless --path game --editor --import
for preset in Linux "Windows Desktop" macOS; do
  "$godot_bin" --headless --path game --export-release "$preset"
done

for platform in linux windows; do
  cp LICENSE docs/{CREDITS,INSTALL}.md "build/$platform/"
done

(cd build/linux && zip -q "$output/redline-linux-x86_64.zip" redline.x86_64 LICENSE CREDITS.md INSTALL.md)
(cd build/windows && zip -q "$output/redline-windows-x86_64.zip" redline.exe LICENSE CREDITS.md INSTALL.md)
cp build/macos/REDLINE.zip "$output/redline-macos-universal.zip"

bash tools/release/package-web.sh "$output"
