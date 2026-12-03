#!/usr/bin/env bash
set -euo pipefail

# Linux x86_64 editor and optional release export templates from Godot's releases.
version=4.7.2
base="https://github.com/godotengine/godot-builds/releases/download/$version-stable"
editor="Godot_v$version-stable_linux.x86_64"
templates="Godot_v$version-stable_export_templates.tpz"
install_dir=${1:?Supply the absolute editor install directory}
temp_dir=$(mktemp -d)
trap 'rm -rf "$temp_dir"' EXIT

cd "$temp_dir"
curl --fail --silent --show-error --location --retry 3 "$base/$editor.zip" -o "$editor.zip"
printf '%s  %s\n' cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4 "$editor.zip" |
  sha256sum --check
mkdir -p "$install_dir"
unzip -o -q "$editor.zip" -d "$install_dir"
ln -sfn "$editor" "$install_dir/godot"

if [[ ${2:-} == --templates ]]; then
  curl --fail --silent --show-error --location --retry 3 "$base/$templates" -o "$templates"
  printf '%s  %s\n' f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011 "$templates" |
    sha256sum --check
  template_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$version.stable"
  mkdir -p "$template_dir"
  unzip -j -o -q "$templates" 'templates/linux_release.x86_64' \
    'templates/windows_release_x86_64.exe' -d "$template_dir"
  if [[ ${3:-} == --all-platforms ]]; then
    unzip -j -o -q "$templates" 'templates/linux_release.arm64' 'templates/macos.zip' \
      'templates/web_nothreads_release.zip' -d "$template_dir"
  fi
fi
