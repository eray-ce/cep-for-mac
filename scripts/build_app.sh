#!/usr/bin/env zsh
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="CEpim"
BUNDLE_ID="com.erayce.cepim"
BUILD_CONFIG="${1:-release}"
ICON_MODE="${2:-auto}"
APP_BUNDLE="$PROJECT_DIR/build/${APP_NAME}.app"
CACHE_DIR="$PROJECT_DIR/.build/clang-cache"
OUT_BIN="$PROJECT_DIR/.build/${BUILD_CONFIG}/${APP_NAME}"
ICON_GEN_BIN="$PROJECT_DIR/.build/generate_icon"

mkdir -p "$CACHE_DIR" "$PROJECT_DIR/.build/${BUILD_CONFIG}"

SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
if [[ ! -d "$SDK_PATH" ]]; then
    SDK_PATH="$(xcrun --show-sdk-path)"
fi

OPT_FLAGS=(-Onone -g)
if [[ "$BUILD_CONFIG" == "release" ]]; then
    OPT_FLAGS=(-O -whole-module-optimization)
fi

SWIFT_FILES=(${(f)"$(find "$PROJECT_DIR/Sources/CEpim" -name '*.swift' | sort)"})

echo "→ CEpim derleniyor ($BUILD_CONFIG, SDK: $(basename "$SDK_PATH"))..."
swiftc \
    -sdk "$SDK_PATH" \
    -target arm64-apple-macosx14.0 \
    -module-cache-path "$CACHE_DIR" \
    -Xcc -fmodules-cache-path="$CACHE_DIR" \
    -parse-as-library \
    -framework AppKit \
    -framework SwiftUI \
    -framework Carbon \
    -framework ApplicationServices \
    -framework CryptoKit \
    -framework ServiceManagement \
    -framework Vision \
    -framework ScreenCaptureKit \
    -framework CoreGraphics \
    -lsqlite3 \
    "${OPT_FLAGS[@]}" \
    "${SWIFT_FILES[@]}" \
    -o "$OUT_BIN"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$OUT_BIN" "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"

echo "→ İkon üretiliyor (mod: $ICON_MODE)..."
swiftc \
    -sdk "$SDK_PATH" \
    -target arm64-apple-macosx14.0 \
    -module-cache-path "$CACHE_DIR" \
    -Xcc -fmodules-cache-path="$CACHE_DIR" \
    -framework AppKit \
    -framework CoreGraphics \
    "$PROJECT_DIR/scripts/generate_icon.swift" \
    -o "$ICON_GEN_BIN"

if [[ "$ICON_MODE" == "public" ]] || [[ ! -f "$PROJECT_DIR/logoce.png" ]]; then
    "$ICON_GEN_BIN" --pocket \
        "$APP_BUNDLE/Contents/Resources/AppIcon.icns" \
        "$APP_BUNDLE/Contents/Resources/MenuBarLogo.png" \
        "$PROJECT_DIR/.build/cep-logo-preview.png"
else
    "$ICON_GEN_BIN" "$PROJECT_DIR/logoce.png" \
        "$APP_BUNDLE/Contents/Resources/AppIcon.icns" \
        "$APP_BUNDLE/Contents/Resources/MenuBarLogo.png"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>tr</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>CEp for Mac</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.3.0</string>
    <key>CFBundleVersion</key>
    <string>4</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

codesign --force --deep --sign - --identifier "$BUNDLE_ID" "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "✓ Hazır ($BUILD_CONFIG): $APP_BUNDLE"
ls -lh "$APP_BUNDLE/Contents/MacOS/${APP_NAME}" "$APP_BUNDLE/Contents/Resources/"
