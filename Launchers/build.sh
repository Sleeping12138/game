#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
projects="$(cd ../outputs && pwd -P)"
dest="${1:-$PWD/build}"
mkdir -p "$dest"
for version in Citadel OpenCitadel; do
    name="$(/usr/bin/plutil -extract CFBundleName raw -o - "$version.plist")"
    app="$dest/$name.app"
    test -r "$projects/$version/project.godot"
    if [[ -e "$app" || -L "$app" ]]; then
        echo "目标已存在，请选择新的构建目录 $app" >&2
        exit 1
    fi
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
    cp Game.icns "$app/Contents/Resources/"
    cp "$version.plist" "$app/Contents/Info.plist"
    /usr/bin/plutil -insert GameProject -string "$projects/$version" "$app/Contents/Info.plist"
    /usr/bin/xcrun clang -Oz -fobjc-arc -Wno-deprecated-declarations -framework Cocoa main.m -o "$app/Contents/MacOS/DuskKeep"
    /usr/bin/codesign --force --sign - "$app"
    /usr/bin/codesign --verify --strict --verbose "$app"
done
