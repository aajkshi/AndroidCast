# AndroidCast v1.4.0

> Lightweight, free, ad-free, ultra-low-latency desktop app to **mirror and control your Android phone from macOS & Windows**.  
> 輕量、免費、無廣告、超低延遲的跨平台 **電腦控制 Android 手機** 桌面工具（支援 **macOS 原生 SwiftUI** 與 **Windows Electron**）。

**Author / 作者**：阿樂 (`aajkshi@gmail.com`)  
**Languages / 支援語言**：繁體中文 · English · 简体中文 · 日本語（Instant in-app switching / 介面即時切換）

---

## Download / 立即下載

Go to **[Releases](https://github.com/aajkshi/AndroidCast/releases)** to download the latest standalone builds (no extra dependencies required — `adb` and `scrcpy` are bundled):
- **macOS (Apple Silicon)**: `AndroidCast-1.4.0-macOS-arm64.zip` → Unzip and drag `AndroidCast.app` into `/Applications`
- **Windows (x64 Portable)**: `AndroidCast-1.4.0-win.zip` → Unzip and double-click `AndroidCast.exe`

---

## Features / 核心特色

- **Low-Latency Mirroring & Mouse/Keyboard Control / 超低延遲投屏與鍵鼠控制**  
  Powered by `adb` + `scrcpy 3.1`. Supports 1080p/60fps, Android 11+ audio forwarding, two-way clipboard sync, stay awake, and turn-screen-off privacy mode.
- **Effortless Wireless Connection / 超簡單無線連線（免查 IP、免打 Port）**  
  - **QR Code Instant Pairing**: Scan the on-screen QR code with Android 11+ Wireless Debugging to auto-pair & connect.
  - **Nearby Auto-Discovery (`adb mdns`)**: Automatically finds phones on the same Wi-Fi for one-click connection.
  - **USB-to-Wi-Fi Switch**: Switch any USB device to wireless and unplug the cable.
- **Quick Remote & Capture / 快捷遙控與擷取**  
  Back, Home, Recents, Volume +/-, Mute, Power, Notification Shade, 1-click PNG Screenshot (auto-copied to clipboard), and MP4 Screen Recording.
- **Drag & Drop File Transfer & APK Installer / 拖曳傳檔與 APK 安裝**  
  Drop any file to send to `/sdcard/Download`, or drop `.apk` files to auto-install.
- **Built-in USB Debugging Guide & Privacy-First Logs / 內建 USB 偵錯教學與隱私日誌開關**  
  Step-by-step setup guide for universal Android + realme/OPPO/Xiaomi/Samsung. Local diagnostic logging is **OFF by default** and never uploaded automatically.

---

## Build from Source / 從原始碼建置

### macOS (SwiftUI)
```bash
bash scripts/setup-deps.sh
bash scripts/build-app.sh
```

### Windows (Electron)
See [windows/README-Windows.md](windows/README-Windows.md).

---

## Author & License / 作者與授權
- **Author**: 阿樂 ([aajkshi@gmail.com](mailto:aajkshi@gmail.com))
- **License**: [MIT License](LICENSE)
