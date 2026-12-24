#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-1.0.0}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/.build/DerivedData/Build/Products/Release"
DIST_DIR="$ROOT_DIR/dist"
STAGE_DIR="$DIST_DIR/stage"
DMG_PATH="$DIST_DIR/Chanchan-${VERSION}-macOS.dmg"

echo "==> Generating Xcode project..."
xcodegen generate --spec "$ROOT_DIR/project.yml"

echo "==> Building Chanchan.app (Release)..."
xcodebuild -project "$ROOT_DIR/Chanchan.xcodeproj" -scheme Chanchan -configuration Release -derivedDataPath "$ROOT_DIR/.build/DerivedData" build

echo "==> Building chanchan-cli (Release)..."
xcodebuild -project "$ROOT_DIR/Chanchan.xcodeproj" -scheme chanchan-cli -configuration Release -derivedDataPath "$ROOT_DIR/.build/DerivedData" build

echo "==> Staging DMG contents..."
rm -rf "$STAGE_DIR" "$DMG_PATH"
mkdir -p "$STAGE_DIR"
cp -R "$BUILD_DIR/Chanchan.app" "$STAGE_DIR/"
cp "$BUILD_DIR/chanchan-cli" "$STAGE_DIR/"
ln -s /Applications "$STAGE_DIR/Applications"

echo "==> Creating DMG at $DMG_PATH..."
hdiutil create -volname "Chanchan ${VERSION}" -srcfolder "$STAGE_DIR" -ov -format UDZO "$DMG_PATH"
rm -rf "$STAGE_DIR"

echo "==> Done:"
ls -lh "$DMG_PATH"
