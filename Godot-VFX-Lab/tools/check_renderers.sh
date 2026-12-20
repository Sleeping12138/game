#!/bin/bash
# Run after the editor import. Keep real GPU surfaces available.
set -euo pipefail
LAB="$(cd "$(dirname "$0")/.." && pwd -P)"
cd "$LAB"
G="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
OUT="$(mktemp -d -t duskrender)"
E="$LAB/docs/evidence"
mkdir -p "$E"
render(){
    local key="$1" method="$2" mode="$3" q="$4" cam="$5" shape="$6"
    shift 6
    "$G" --audio-driver Dummy --fixed-fps 30 --resolution 800x450 --rendering-method "$method" --path "$LAB" -s tools/capture.gd -- "$OUT/$key" "$cam" "$mode" "$q" "$@" >"$E/$key.txt" 2>&1
    grep CAPTURE_DONE "$E/$key.txt"
    if grep -Ei 'script error|shader error|ERROR:' "$E/$key.txt"; then exit 1; fi
    ffmpeg -loglevel error -y -pattern_type glob -i "$OUT/$key/*/*.jpg" -vf "scale=480:-2,tile=${shape}:padding=2" -frames:v 1 -q:v 2 "$E/$key.jpg"
}
for method in gl_compatibility mobile forward_plus; do
  render "qa_$method" "$method" 1 1 check 3x4 01B 02B 03B 04B 05B 06B 07B 08B 09B 10B
done
for i in 0 2; do
  render "limits$i" gl_compatibility "$i" "$i" check 4x5 01A 01B 01C 02A 02B 02C 03B 04B 05B 06A 06B 06C 07B 08B 09B 10A 10B 10C
done
render "wide" gl_compatibility 1 1 game 3x4 01B 02B 03B 04B 05B 06B 07B 08B 09B 10B
echo "Review $E, original screenshots at $OUT"
