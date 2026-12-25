#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
projects="$(cd ../outputs && pwd -P)"
dest="${1:-$PWD/build}"
mkdir -p "$dest"
version=OpenCitadel
name="$(/usr/bin/plutil -extract CFBundleName raw -o - "$version.plist")"
case "${2:-}" in
    --azure) name="幽蓝晶窟试玩" ;;
    --ember) name="赤焰熔都试玩" ;;
    --crimson) name="血泣神庭试玩" ;;
esac
app="$dest/$name.app"
test -r "$projects/$version/project.godot"
if [[ -e "$app" || -L "$app" ]]; then
    echo "目标已存在，请选择新的构建目录 $app" >&2
    exit 1
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Game.icns "$app/Contents/Resources/"
info="$app/Contents/Info.plist"
cp "$version.plist" "$info"
if [[ "$name" == "赤焰熔都试玩" || "$name" == "幽蓝晶窟试玩" || "$name" == "血泣神庭试玩" ]]; then
    /usr/bin/plutil -replace CFBundleName -string "$name" "$info"
    /usr/bin/plutil -replace CFBundleDisplayName -string "$name" "$info"
    if [[ "$name" == "赤焰熔都试玩" ]]; then
        /usr/bin/plutil -replace CFBundleIdentifier -string local.duskkeep.ember.desktop "$info"
        /usr/bin/plutil -insert EmberSeed -string 354 "$info"
    elif [[ "$name" == "血泣神庭试玩" ]]; then
        /usr/bin/plutil -replace CFBundleIdentifier -string local.duskkeep.crimson.desktop "$info"
        /usr/bin/plutil -insert CrimsonSeed -string 354 "$info"
    else
        /usr/bin/plutil -replace CFBundleIdentifier -string local.duskkeep.azure.desktop "$info"
        /usr/bin/plutil -insert AzureSeed -string 354 "$info"
    fi
fi
/usr/bin/plutil -insert GameProject -string "$projects/$version" "$app/Contents/Info.plist"
/usr/bin/xcrun clang -Oz -fobjc-arc -Wno-deprecated-declarations -framework Cocoa main.m -o "$app/Contents/MacOS/DuskKeep"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict --verbose "$app"
