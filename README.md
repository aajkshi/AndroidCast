# AndroidCast v1.3.1

> 輕量、免費、無廣告、超低延遲的跨平台 **電腦控制 Android 手機** 桌面工具（支援 **macOS 原生 SwiftUI** 與 **Windows Electron**）。

**作者**：阿樂 (`aajkshi@gmail.com`)

---

## 核心特色

- **超低延遲畫面鏡像 & 鍵鼠控制**：基於 `adb` + `scrcpy 3.1`，支援 1080p / 60fps、音訊同步（Android 11+）、投屏關閉手機螢幕省電、視窗置頂
- **超簡單無線連線（免查 IP、免打 Port）**：
  - **QR Code 掃碼秒連**：Android 11+ 手機掃一下螢幕 QR Code 自動配對並連線
  - **區網自動掃描 (`adb mdns`)**：自動發現同 Wi-Fi 下開啟無線偵錯的手機，一鍵連線
  - **USB 一鍵轉 Wi-Fi**：拔線也能繼續控
- **快捷遙控與擷取面板**：返回、首頁、多工、音量加減、靜音、電源、通知欄、一鍵螢幕截圖（自動存檔並複製剪貼簿）、MP4 錄影、雙向剪貼簿同步
- **拖曳傳檔 & APK 安裝**：拖曳檔案直接傳送到 `/sdcard/Download`，拖入 `.apk` 自動安裝
- **內建 USB 偵錯圖文教學**：涵蓋通用步驟與 realme / OPPO / 小米 / 三星等品牌必開設定
- **隱私優先的一鍵錯誤回報 (LOG)**：日誌收集**預設關閉**，僅於使用者主動同意開啟後於本機暫存，絕不自動上傳；可一鍵寄給作者 `aajkshi@gmail.com` 快速排錯

---

## 快速建置與打包

### macOS 版（SwiftUI 原生 App）
```bash
# 1. 安裝官方 scrcpy + adb 至 ~/.android-cast/bin
bash scripts/setup-deps.sh

# 2. 編譯並打包獨立版 dist/AndroidCast.app（含圖示與內嵌引擎）
bash scripts/build-app.sh
```

### Windows 版（Electron 桌面 App）
請參考 [windows/README-Windows.md](windows/README-Windows.md)，或在 Windows 電腦依序執行：
1. `1-安裝核心工具.bat`
2. `2-啟動-AndroidCast.bat`
3. `3-打包成獨立EXE.bat`

---

## 聯絡作者與授權
- **作者**：阿樂
- **Email**：[aajkshi@gmail.com](mailto:aajkshi@gmail.com)
- **授權**：[MIT License](LICENSE)
