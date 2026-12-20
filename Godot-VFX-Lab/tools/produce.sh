#!/bin/bash
# Rebuild the labelled proof set from new 1080p Godot frames in a private temp dir.
set -euo pipefail
LAB="$(cd "$(dirname "$0")/.." && pwd -P)"
cd "$LAB"
G="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
OUT="${FRAMES:-$(mktemp -d -t duskkeepvfx)}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd -P)"
echo "Source sequence at $OUT"
"$G" --headless --path "$LAB" --import
"$G" --path "$LAB" --audio-driver Dummy --fixed-fps 30 --resolution 1920x1080 --rendering-method gl_compatibility -s tools/capture.gd -- "$OUT" all 1 1 01B 02B 03B 04B 05B 06B 07B 08B 09B 10B 01D 02D 06D 01A 01C 02A 02C 06A 06C
"$G" --path "$LAB" --audio-driver Dummy --fixed-fps 30 --resolution 1920x1080 --rendering-method gl_compatibility -s tools/capture.gd -- "$OUT/uniform" uniform 1 1 01B 02B 03B 04B 05B 06B 07B 08B 09B 10B
python3 tools/compose.py --source "$OUT"
python3 -B tools/gallery.py
