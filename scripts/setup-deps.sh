#!/usr/bin/env bash
set -euo pipefail

# 一鍵安裝 scrcpy + adb 到 ~/.android-cast/bin（免安裝 Homebrew）
INSTALL_DIR="$HOME/.android-cast/bin"
SCRCPY_VERSION="v3.1"

ARCH="$(uname -m)"
if [[ "$ARCH" == "arm64" ]]; then
  TAR_NAME="scrcpy-macos-aarch64-${SCRCPY_VERSION}.tar.gz"
else
  TAR_NAME="scrcpy-macos-x86_64-${SCRCPY_VERSION}.tar.gz"
fi

DOWNLOAD_URL="https://github.com/Genymobile/scrcpy/releases/download/${SCRCPY_VERSION}/${TAR_NAME}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo ">>> 偵測架構: $ARCH"
echo ">>> 正在下載官方 scrcpy（內含 adb）：$DOWNLOAD_URL"
curl -fL "$DOWNLOAD_URL" -o "$TMP_DIR/$TAR_NAME"

echo ">>> 解壓縮至 $INSTALL_DIR ..."
mkdir -p "$INSTALL_DIR"
tar -xzf "$TMP_DIR/$TAR_NAME" -C "$TMP_DIR"

EXTRACTED_DIR="$(find "$TMP_DIR" -maxdepth 1 -type d -name 'scrcpy-*' | head -n 1)"
cp -f "$EXTRACTED_DIR"/* "$INSTALL_DIR/"
chmod +x "$INSTALL_DIR/scrcpy" "$INSTALL_DIR/adb"

# 移除 macOS 隔離屬性避免 Gatekeeper 攔截
xattr -dr com.apple.quarantine "$INSTALL_DIR" 2>/dev/null || true

echo ""
echo "✅ 安裝完成！"
"$INSTALL_DIR/adb" version | head -n 1
"$INSTALL_DIR/scrcpy" --version | head -n 1
echo "安裝位置：$INSTALL_DIR"
