#!/usr/bin/env bash
set -euo pipefail
umask 022

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$repo_root"
output=${1:-"$repo_root/build/release"}
mkdir -p "$output" build/{linux,windows,macos,chromeos,web}
output=$(realpath "$output")
godot_bin=${GODOT_BIN:-godot}

"$godot_bin" --headless --path game --editor --import
for preset in Linux "Windows Desktop" macOS "ChromeOS ARM64" Web; do
  "$godot_bin" --headless --path game --export-release "$preset"
done

for platform in linux windows; do
  cp LICENSE docs/{CREDITS,INSTALL}.md "build/$platform/"
done

(cd build/linux && zip -q "$output/redline-linux-x86_64.zip" redline.x86_64 LICENSE CREDITS.md INSTALL.md)
(cd build/windows && zip -q "$output/redline-windows-x86_64.zip" redline.exe LICENSE CREDITS.md INSTALL.md)
cp build/macos/REDLINE.zip "$output/redline-macos-universal.zip"

version=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
for arch in amd64 arm64; do
  root="$scratch/$arch"
  mkdir -p "$root/DEBIAN" "$root/usr/"{games,share/applications,share/doc/redline,share/pixmaps}
  if [[ $arch == amd64 ]]; then
    executable=build/linux/redline.x86_64
  else
    executable=build/chromeos/redline.arm64
  fi
  install -m 0755 "$executable" "$root/usr/games/redline"
  install -m 0644 tools/release/redline.svg "$root/usr/share/pixmaps/redline.svg"
  install -m 0644 LICENSE "$root/usr/share/doc/redline/copyright"
  install -m 0644 docs/{CREDITS,INSTALL}.md "$root/usr/share/doc/redline/"
  cat >"$root/DEBIAN/control" <<CONTROL
Package: redline
Version: $version
Section: games
Priority: optional
Architecture: $arch
Depends: libc6, libgl1, libx11-6, libxcursor1, libxext6, libxi6, libxinerama1, libxrandr2, libxrender1
Maintainer: ZenithGames01
Description: REDLINE driving and exploration game
 Drive Cinder Coast, compete in offline events, and tune cars in the garage.
CONTROL
  cat >"$root/usr/share/applications/redline.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=REDLINE
Exec=/usr/games/redline
Icon=redline
Terminal=false
Categories=Game;Simulation;
DESKTOP
  dpkg-deb --root-owner-group --build "$root" "$output/redline-chromeos-$arch.deb"
done

cp LICENSE docs/{CREDITS,INSTALL}.md build/web/
(cd build/web && zip -q "$output/redline-website.zip" index.* LICENSE CREDITS.md INSTALL.md)

if [[ -f game/assets/low_poly_supplied/street_vehicles.glb ]]; then
  mkdir -p build/web-supplied
  "$godot_bin" --headless --path game --export-release "Web Supplied"
  cp LICENSE docs/{CREDITS,INSTALL}.md build/web-supplied/
  (cd build/web-supplied && zip -q "$output/redline-website-private.zip" index.* LICENSE CREDITS.md INSTALL.md)
fi
