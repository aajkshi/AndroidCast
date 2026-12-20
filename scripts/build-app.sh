#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="AndroidCast"
APP_BUNDLE="$PROJECT_DIR/dist/${APP_NAME}.app"
ICONSET_DIR="$PROJECT_DIR/dist/AppIcon.iconset"
BASE_PNG="$PROJECT_DIR/dist/icon_1024.png"

cd "$PROJECT_DIR"

echo ">>> 1/4 編譯 SwiftUI macOS App (Release)..."
swift build -c release --disable-sandbox
BIN_PATH="$(swift build -c release --disable-sandbox --show-bin-path)/${APP_NAME}"

echo ">>> 2/4 產生專屬 App 圖示 (AppIcon.icns)..."
mkdir -p "$PROJECT_DIR/dist"
cp "$PROJECT_DIR/windows/renderer/AndroidCast.png" "$BASE_PNG"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"
for sz in 16 32 128 256 512; do
  sips -z "$sz" "$sz" "$BASE_PNG" --out "$ICONSET_DIR/icon_${sz}x${sz}.png" >/dev/null
  double=$((sz * 2))
  sips -z "$double" "$double" "$BASE_PNG" --out "$ICONSET_DIR/icon_${sz}x${sz}@2x.png" >/dev/null
done

echo ">>> 3/4 封裝獨立版 ${APP_BUNDLE} ..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources/bin"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"
chmod +x "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"

python3 - "$ICONSET_DIR" "$APP_BUNDLE/Contents/Resources/AppIcon.icns" <<'PY'
import struct, sys, os
iconset, out_path = sys.argv[1], sys.argv[2]
mapping = [
    (b'icp4', 'icon_16x16.png'),
    (b'icp5', 'icon_32x32.png'),
    (b'ic07', 'icon_128x128.png'),
    (b'ic08', 'icon_256x256.png'),
    (b'ic09', 'icon_512x512.png'),
    (b'ic10', 'icon_512x512@2x.png'),
]
chunks = []
for ostype, fname in mapping:
    data = open(os.path.join(iconset, fname), 'rb').read()
    chunks.append(ostype + struct.pack('>I', len(data) + 8) + data)
body = b''.join(chunks)
with open(out_path, 'wb') as f:
    f.write(b'icns' + struct.pack('>I', len(body) + 8) + body)
PY
rm -rf "$ICONSET_DIR" "$BASE_PNG"

# 若已安裝 adb / scrcpy，一併內嵌進 App，讓 AndroidCast.app 可獨立運作
if [[ -d "$HOME/.android-cast/bin" ]]; then
  echo ">>> 內嵌 adb 與 scrcpy 至 App Bundle..."
  cp -f "$HOME/.android-cast/bin/"* "$APP_BUNDLE/Contents/Resources/bin/"
  chmod +x "$APP_BUNDLE/Contents/Resources/bin/adb" "$APP_BUNDLE/Contents/Resources/bin/scrcpy" 2>/dev/null || true
fi

cat > "$APP_BUNDLE/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_TW</string>
    <key>CFBundleExecutable</key>
    <string>AndroidCast</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.androidcast</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>AndroidCast</string>
    <key>CFBundleDisplayName</key>
    <string>AndroidCast</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.4.0</string>
    <key>CFBundleVersion</key>
    <string>7</string>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 阿樂 (aajkshi@gmail.com)</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

echo ">>> 4/4 Ad-hoc 簽章 App Bundle..."
codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true

echo "✅ 獨立版 App 打包完成：$APP_BUNDLE"
