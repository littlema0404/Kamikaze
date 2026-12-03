#!/bin/zsh
# 建置 release binary 並包成 build/PonyBar.app
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/build/PonyBar.app"

cd "$ROOT_DIR"
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BIN_DIR/PonyBar" "$APP_DIR/Contents/MacOS/PonyBar"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
# 圖示素材由 scripts/generate-assets.swift 產生
cp "$ROOT_DIR/Resources/AppIcon.icns" \
   "$ROOT_DIR/Resources/MenuBarIcon.png" \
   "$ROOT_DIR/Resources/MenuBarIcon@2x.png" \
   "$APP_DIR/Contents/Resources/"
# 語系檔
cp -R "$ROOT_DIR"/Resources/*.lproj "$APP_DIR/Contents/Resources/"

codesign --force --sign - "$APP_DIR"

echo "Built $APP_DIR"
