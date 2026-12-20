#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Sora"
BUILD_DIR="$ROOT_DIR/.build/xcode"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

echo "==> Building ${APP_NAME} (Release, arm64) with xcodebuild (includes MLX Metal shaders)..."
xcodebuild \
  -scheme "$APP_NAME" \
  -configuration Release \
  -destination "platform=macOS,arch=arm64" \
  -derivedDataPath "$BUILD_DIR" \
  build

PRODUCTS_DIR="$BUILD_DIR/Build/Products/Release"
BIN_PATH="$PRODUCTS_DIR/$APP_NAME"

if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: Built binary not found at $BIN_PATH"
  exit 1
fi

echo "==> Packaging ${APP_BUNDLE}..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

# Generate high-res macOS AppIcon.icns
ICONSET_DIR="$ROOT_DIR/.build/AppIcon.iconset"
swift "$ROOT_DIR/scripts/generate_icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

# Copy SwiftPM / MLX resource bundles (including mlx.metallib)
find "$PRODUCTS_DIR" -maxdepth 1 -name "*.bundle" -exec cp -R {} "$RESOURCES_DIR/" \;

# Copy embedded frameworks if any
if find "$PRODUCTS_DIR" -maxdepth 1 -name "*.framework" | grep -q .; then
  mkdir -p "$CONTENTS/Frameworks"
  find "$PRODUCTS_DIR" -maxdepth 1 -name "*.framework" -exec cp -R {} "$CONTENTS/Frameworks/" \;
fi

cat > "$CONTENTS/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>ko</string>
    <key>CFBundleExecutable</key>
    <string>Sora</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>app.sora.meeting</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Sora</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.1.0</string>
    <key>CFBundleVersion</key>
    <string>2</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSMicrophoneUsageDescription</key>
    <string>Sora는 회의실 대화를 100% 온디바이스로 녹음하고 전사하기 위해 마이크 접근 권한이 필요합니다.</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Audio File</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>public.audio</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
PLIST

# Ad-hoc sign so macOS can launch and grant microphone permissions locally
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Done! App bundle created at: $APP_BUNDLE"
