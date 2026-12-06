#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$repo_root"
godot_bin=${GODOT_BIN:-godot}

test_data=$(mktemp -d)
trap 'rm -rf "$test_data"' EXIT
export XDG_DATA_HOME="$test_data"

run_godot() {
  "$godot_bin" --headless --path game "$@" 2>&1 | tee "$test_data/godot.log"
  if grep -E '^(SCRIPT )?ERROR:' "$test_data/godot.log" >/dev/null; then
    return 1
  fi
}

gdlint game tests
cmp docs/story/campaign.json game/data/campaign.json
run_godot --editor --import
run_godot --fixed-fps 120 --script "$repo_root/tests/foundation_smoke.gd"
run_godot --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/driving_checks.gd"
run_godot --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/test_track_checks.gd"
run_godot --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/garage_checks.gd"
python3 tools/blender/validate_exports.py
run_godot --disable-render-loop --fixed-fps 120 --script "$repo_root/tests/art_checks.gd"
run_godot --disable-render-loop --fixed-fps 120 --script "$repo_root/tests/coast_checks.gd"
run_godot --disable-render-loop --fixed-fps 120 --script "$repo_root/tests/event_checks.gd"
XDG_DATA_HOME="$test_data/campaign" run_godot --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/campaign_checks.gd"

XDG_DATA_HOME="$test_data/polish" run_godot --fixed-fps 120 --script "$repo_root/tests/polish_checks.gd"
XDG_DATA_HOME="$test_data/phase8" run_godot --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/phase8_checks.gd"
XDG_DATA_HOME="$test_data/challenges" run_godot --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/challenge_checks.gd"
XDG_DATA_HOME="$test_data/world_style" run_godot --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/world_style_checks.gd"
XDG_DATA_HOME="$test_data/precision" run_godot --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/precision_checks.gd"
XDG_DATA_HOME="$test_data/precision_low_poly" run_godot --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/precision_checks.gd" -- --low-poly
XDG_DATA_HOME="$test_data/city" run_godot --disable-render-loop --fixed-fps 120 \
  --script "$repo_root/tests/city_map_checks.gd"
