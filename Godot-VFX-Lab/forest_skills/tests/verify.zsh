#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/../.."
G="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
log="$PWD/docs/evidence/forest"
dst="$PWD/previews/forest"
mkdir -p "$log" "$dst"
touch "$dst/.gdignore"
check_forest_log() {
  if grep -Ei 'ERROR|WARNING' "$1"; then exit 1; fi
  tail -1 "$1"
}
"$G" --headless --path "$PWD" -s res://forest_skills/tests/audit.gd >"$log/audit.log" 2>&1
check_forest_log "$log/audit.log"
for backend in gl_compatibility mobile forward_plus; do
  "$G" --path "$PWD" --rendering-method "$backend" --audio-driver Dummy --fixed-fps 30 --disable-vsync --resolution 1440x900 --quit-after 180 res://scenes/ForestSkills.tscn -- --forest-ui "$log/$backend.png" > "$log/$backend.log" 2>&1
  check_forest_log "$log/$backend.log"
  grep -q "VIEWER OK" "$log/$backend.log"
done
cp "$log/gl_compatibility.png" "$dst/Viewer.png"
for arg in overview all; do
  extra=()
  if [[ "$arg" == all ]]; then extra=(all); fi
  "$G" --path "$PWD" --audio-driver Dummy --fixed-fps 30 --resolution 320x180 --disable-vsync -s res://forest_skills/tests/board.gd -- "$dst/$arg.png" "${extra[@]}" >"$log/$arg.log" 2>&1
  check_forest_log "$log/$arg.log"
done
