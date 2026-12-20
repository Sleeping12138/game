#!/bin/zsh
set -e
cd "${0:A:h}"
G="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [[ ! -x "$G" ]]; then
  G="$(command -v godot || true)"
fi
if [[ -z "$G" || ! -x "$G" ]]; then
  if [[ -f "$PWD/previews/forest/index.html" ]]; then
    open "$PWD/previews/forest/index.html"
  else
    echo "请先安装 Godot 4.8 或设置 GODOT_BIN"
    exit 1
  fi
  exit
fi
if [[ ! -d .godot/imported || ! -f .godot/global_script_class_cache.cfg ]]; then
  "$G" --headless --path "$PWD" --import
fi
exec "$G" --path "$PWD" res://scenes/ForestSkills.tscn
