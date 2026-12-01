#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$repo_root"
godot_bin=${GODOT_BIN:-godot}

gdlint game tests
"$godot_bin" --headless --path game --editor --import
"$godot_bin" --headless --path game --fixed-fps 120 --script "$repo_root/tests/foundation_smoke.gd"
"$godot_bin" --headless --path game --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/driving_checks.gd"
"$godot_bin" --headless --path game --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/test_track_checks.gd"
