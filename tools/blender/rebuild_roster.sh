#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$repo_root"

"${BLENDER_BIN:-blender}" --background --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python tools/blender/build_roster.py -- "$@"
python3 tools/blender/validate_exports.py
"${GODOT_BIN:-godot}" --headless --path game --editor --import
