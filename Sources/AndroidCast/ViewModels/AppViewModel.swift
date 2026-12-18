import AppKit
import Foundation
import SwiftUI

@MainActor
final class AppViewModel: ObservableObject {
    @Published var devices: [AndroidDevice] = []
    @Published var selectedDeviceID: String?
    @Published var activeMirrorSerials: Set<String> = []
    @Published var savedDevices: [SavedDevice] = []
    @Published var settings: MirrorSettings = MirrorSettings()
    @Published var selectedTab: SidebarTab = .mirror
    @Published var toolPaths: ToolPaths = ToolLocator.locateAll()

    // Wireless form inputs
    @Published var connectAddress: String = ""
    @Published var pairAddress: String = ""
    @Published var pairCode: String = ""
    @Published var mdnsServices: [MDNSServiceItem] = []
    @Published var isScanningMDNS: Bool = false
    @Published var qrSessionName: String = ""
    @Published var qrSessionPassword: String = ""
    @Published var qrStatusText: String = "等待手機掃描 QR Code..."
    @Published var isQRWatching: Bool = false
    private var qrWatchTask: Task<Void, Never>?

    var qrPayload: String {
        "WIFI:T:ADB;S:\(qrSessionName);P:\(qrSessionPassword);;"
    }

    // File transfer & remote browser
    @Published var transfers: [TransferItem] = []
    @Published var remotePath: String = "/sdcard/Download"
    @Published var remoteFiles: [RemoteFileItem] = []
    @Published var isLoadingFiles: Bool = false
    @Published var isDropTargeted: Bool = false

    // Status & logs
    @Published var isRefreshing: Bool = false
    @Published var statusBanner: String?
    @Published var statusIsError: Bool = false
    @Published var logs: [AppLogEntry] = []
    @Published var bugReportNote: String = ""
    @Published var allowLogCollection: Bool = false
    @Published var language: AppLanguage = AppLanguage.systemDefault()

    private let logConsentKey = "AndroidCast.allowLogCollection"
    private let languageKey = "AndroidCast.language"

    func t(_ key: String) -> String {
        L10n.t(key, language)
    }

    func setLanguage(_ lang: AppLanguage) {
        language = lang
        UserDefaults.standard.set(lang.rawValue, forKey: languageKey)
    }

    // Custom paths
    @Published var customADBPath: String = UserDefaults.standard.string(forKey: ToolLocator.customADBKey) ?? ""
    @Published var customScrcpyPath: String = UserDefaults.standard.string(forKey: ToolLocator.customScrcpyKey) ?? ""

    let adbService = ADBService()
    let scrcpyService = ScrcpyService()

    private var refreshTimer: Timer?
    private let savedDevicesKey = "AndroidCast.savedDevices"
    private let settingsKey = "AndroidCast.mirrorSettings"

    var selectedDevice: AndroidDevice? {
        if let id = selectedDeviceID, let found = devices.first(where: { $0.id == id }) {
            return found
        }
        return devices.first
    }

    init() {
        loadPersistedState()
        refreshToolPaths()
        Task {
            await refreshDevices()
        }
        startAutoRefresh()
    }

    deinit {
        refreshTimer?.invalidate()
    }

    func startAutoRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 3.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.toolPaths.adbPath != nil else { return }
                await self.refreshDevices(silent: true)
            }
        }
    }

    func refreshToolPaths() {
        toolPaths = ToolLocator.locateAll()
    }

    func saveCustomToolPaths() {
        UserDefaults.standard.set(customADBPath, forKey: ToolLocator.customADBKey)
        UserDefaults.standard.set(customScrcpyPath, forKey: ToolLocator.customScrcpyKey)
        refreshToolPaths()
        showBanner(toolPaths.isReady ? "已成功偵測 ADB 與 scrcpy" : "尚未偵測到完整工具路徑，請確認路徑設定", isError: !toolPaths.isReady)
    }

    func persistSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }

    private func loadPersistedState() {
        if let data = UserDefaults.standard.data(forKey: savedDevicesKey),
           let decoded = try? JSONDecoder().decode([SavedDevice].self, from: data) {
            savedDevices = decoded
        }
        if let data = UserDefaults.standard.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(MirrorSettings.self, from: data) {
            settings = decoded
        }
        // Default OFF unless user explicitly opts in
        allowLogCollection = UserDefaults.standard.bool(forKey: logConsentKey)
        if let savedLang = UserDefaults.standard.string(forKey: languageKey),
           let parsed = AppLanguage(rawValue: savedLang) {
            language = parsed
        }
    }

    func setLogCollectionConsent(_ allowed: Bool) {
        allowLogCollection = allowed
        UserDefaults.standard.set(allowed, forKey: logConsentKey)
        if !allowed {
            logs.removeAll()
            showBanner("已關閉日誌收集並清空本機暫存日誌")
        } else {
            appendLog("使用者已同意開啟本機錯誤診斷日誌收集", level: .info)
            showBanner("已開啟本機錯誤診斷日誌收集（僅本機暫存，不會自動上傳）")
        }
    }

    private func persistSavedDevices() {
        if let data = try? JSONEncoder().encode(savedDevices) {
            UserDefaults.standard.set(data, forKey: savedDevicesKey)
        }
    }

    func rememberDevice(name: String, address: String) {
        let normalized = address.contains(":") ? address : "\(address):5555"
        if let idx = savedDevices.firstIndex(where: { $0.address == normalized }) {
            savedDevices[idx].name = name.isEmpty ? savedDevices[idx].name : name
            savedDevices[idx].lastConnectedAt = Date()
        } else {
            savedDevices.insert(SavedDevice(
                id: normalized,
                name: name.isEmpty ? normalized : name,
                address: normalized,
                lastConnectedAt: Date()
            ), at: 0)
        }
        persistSavedDevices()
    }

    func removeSavedDevice(_ device: SavedDevice) {
        savedDevices.removeAll { $0.id == device.id }
        persistSavedDevices()
    }

    // MARK: - Device Discovery

    func refreshDevices(silent: Bool = false) async {
        refreshToolPaths()
        guard toolPaths.adbPath != nil else { return }

        if !silent { isRefreshing = true }
        defer { if !silent { isRefreshing = false } }

        do {
            let list = try await adbService.listDevices()
            devices = list
            if selectedDeviceID == nil || !list.contains(where: { $0.id == selectedDeviceID }) {
                selectedDeviceID = list.first?.id
            }
            activeMirrorSerials = scrcpyService.activeSerials()
        } catch {
            if !silent {
                appendLog("掃描裝置失敗：\(error.localizedDescription)", level: .error)
                showBanner(error.localizedDescription, isError: true)
            }
        }
    }

    func restartADBAndRefresh() async {
        refreshToolPaths()
        guard toolPaths.adbPath != nil else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        showBanner("正在重啟 ADB 連線服務...")
        do {
            try await adbService.restartServer()
            await refreshDevices(silent: true)
            showBanner(devices.isEmpty ? "ADB 已重啟（若手機仍未出現，請確認已開啟 USB 偵錯並切為傳輸檔案）" : "ADB 已重啟並偵測到 \(devices.count) 台裝置！")
            appendLog("已重啟 ADB 服務", level: .success)
        } catch {
            showBanner("重啟 ADB 失敗：\(error.localizedDescription)", isError: true)
            appendLog("重啟 ADB 失敗：\(error.localizedDescription)", level: .error)
        }
    }

    // MARK: - Mirroring

    func isMirroring(_ device: AndroidDevice) -> Bool {
        activeMirrorSerials.contains(device.id)
    }

    func toggleMirroring(for device: AndroidDevice) {
        if isMirroring(device) {
            scrcpyService.stopMirroring(serial: device.id)
            activeMirrorSerials.remove(device.id)
            appendLog("已停止投屏：\(device.displayName)", level: .info)
            showBanner("已停止 \(device.displayName) 的畫面投屏")
            return
        }

        guard device.state.isReady else {
            showBanner("裝置尚未授權，請在手機上點選「允許 USB 偵錯」", isError: true)
            return
        }

        persistSettings()

        var recordURL: URL?
        if settings.recordVideo {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyyMMdd_HHmmss"
            let fileName = "AndroidCast_\(formatter.string(from: Date())).mp4"
            let moviesDir = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Movies/AndroidCast")
            recordURL = moviesDir.appendingPathComponent(fileName)
        }

        do {
            try scrcpyService.startMirroring(
                device: device,
                settings: settings,
                recordURL: recordURL,
                onOutput: { [weak self] line in
                    Task { @MainActor [weak self] in
                        self?.appendLog("[scrcpy] \(line)", level: .info)
                    }
                },
                onTerminate: { [weak self] code in
                    Task { @MainActor [weak self] in
                        self?.activeMirrorSerials.remove(device.id)
                        if code != 0 && code != 15 {
                            self?.appendLog("投屏視窗已結束 (code \(code))", level: .warning)
                        } else {
                            self?.appendLog("投屏視窗已關閉：\(device.displayName)", level: .info)
                        }
                    }
                }
            )
            activeMirrorSerials.insert(device.id)
            if device.connectionType == .wifi {
                rememberDevice(name: device.displayName, address: device.id)
            }
            if let recordURL {
                showBanner("已啟動投屏並開始錄影：\(recordURL.lastPathComponent)")
            } else {
                showBanner("已啟動 \(device.displayName) 投屏控制！")
            }
            appendLog("啟動投屏：\(device.displayName) (\(device.id))", level: .success)
        } catch {
            appendLog("啟動投屏失敗：\(error.localizedDescription)", level: .error)
            showBanner(error.localizedDescription, isError: true)
        }
    }

    // MARK: - Wireless Connection

    func switchUSBDeviceToWiFi(_ device: AndroidDevice) async {
        guard device.connectionType == .usb, device.state.isReady else { return }
        do {
            appendLog("正在將 \(device.displayName) 切換為無線模式 (TCP/IP 5555)...", level: .info)
            _ = try await adbService.enableTCPIP(serial: device.id, port: 5555)
            var ip = device.ipAddress
            if ip == nil {
                ip = await adbService.getDeviceIP(serial: device.id)
            }
            guard let ip, !ip.isEmpty else {
                showBanner("已開啟 TCP/IP 5555，但無法自動偵測手機 Wi-Fi IP，請手動輸入 IP 連線", isError: true)
                return
            }
            // Wait briefly for adbd on phone to restart in tcpip mode
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            let addr = "\(ip):5555"
            let out = try await adbService.connect(address: addr)
            rememberDevice(name: device.displayName, address: addr)
            appendLog("無線連線成功：\(out)", level: .success)
            showBanner("已無線連線至 \(addr)，現在可以拔掉 USB 線囉！")
            await refreshDevices()
        } catch {
            appendLog("切換無線連線失敗：\(error.localizedDescription)", level: .error)
            showBanner(error.localizedDescription, isError: true)
        }
    }

    func connectWiFi(address: String? = nil) async {
        let target = (address ?? connectAddress).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else {
            showBanner("請輸入手機 IP 位址（例如 192.168.1.50:5555）", isError: true)
            return
        }
        do {
            let out = try await adbService.connect(address: target)
            rememberDevice(name: target, address: target)
            appendLog("Wi-Fi 連線成功：\(out)", level: .success)
            showBanner("已連線至 \(target)")
            await refreshDevices()
        } catch {
            appendLog("Wi-Fi 連線失敗：\(error.localizedDescription)", level: .error)
            showBanner(error.localizedDescription, isError: true)
        }
    }

    func pairWiFi() async {
        let addr = pairAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        let code = pairCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !addr.isEmpty, !code.isEmpty else {
            showBanner("請輸入配對用的 IP:Port 與 6 位數配對碼", isError: true)
            return
        }
        do {
            let out = try await adbService.pair(address: addr, code: code)
            appendLog("無線配對成功：\(out)", level: .success)
            showBanner("配對成功！請接著使用手機畫面顯示的「IP 位址與連接埠」進行連線")
            pairCode = ""
        } catch {
            appendLog("無線配對失敗：\(error.localizedDescription)", level: .error)
            showBanner(error.localizedDescription, isError: true)
        }
    }

    func disconnectWiFi(_ device: AndroidDevice) async {
        guard device.connectionType == .wifi else { return }
        scrcpyService.stopMirroring(serial: device.id)
        do {
            _ = try await adbService.disconnect(address: device.id)
            showBanner("已中斷無線連線：\(device.displayName)")
            await refreshDevices()
        } catch {
            showBanner(error.localizedDescription, isError: true)
        }
    }

    // MARK: - mDNS Nearby Wi-Fi Discovery & QR Code Auto-Pairing

    func scanMDNSServices() async {
        guard toolPaths.adbPath != nil else { return }
        isScanningMDNS = true
        defer { isScanningMDNS = false }
        do {
            mdnsServices = try await adbService.listMDNSServices()
        } catch {
            appendLog("掃描附近 Wi-Fi 手機失敗：\(error.localizedDescription)", level: .warning)
        }
    }

    func startQRPairingSession() {
        stopQRPairingSession()
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        let suffix = String((0..<6).map { _ in chars.randomElement()! })
        let pass = String((0..<8).map { _ in chars.randomElement()! })
        qrSessionName = "ADB_WIFI_AndroidCast_\(suffix)"
        qrSessionPassword = pass
        qrStatusText = "請在手機開啟「無線偵錯 → 使用 QR 圖碼配對裝置」掃描右側圖碼..."
        isQRWatching = true

        qrWatchTask = Task { [weak self] in
            guard let self else { return }
            var pairedIP: String?
            for _ in 0..<120 { // watch up to ~3 minutes
                if Task.isCancelled { break }
                if let list = try? await self.adbService.listMDNSServices() {
                    await MainActor.run {
                        self.mdnsServices = list
                    }

                    // 1. Look for pairing service matching our QR session name
                    if pairedIP == nil {
                        if let match = list.first(where: {
                            $0.kind == .pairing && $0.serviceName == self.qrSessionName
                        }) {
                            await MainActor.run {
                                self.qrStatusText = "偵測到手機掃碼（\(match.address)），正在自動配對..."
                            }
                            do {
                                _ = try await self.adbService.pair(address: match.address, code: self.qrSessionPassword)
                                pairedIP = match.ipOnly
                                await MainActor.run {
                                    self.qrStatusText = "配對成功！正在自動連線至 \(match.ipOnly)..."
                                    self.appendLog("QR Code 配對成功：\(match.address)", level: .success)
                                }
                            } catch {
                                await MainActor.run {
                                    self.qrStatusText = "配對重試中：\(error.localizedDescription)"
                                }
                            }
                        }
                    }

                    // 2. Once paired, auto-connect to the device's _adb-tls-connect._tcp endpoint
                    if let targetIP = pairedIP,
                       let conn = list.first(where: { $0.kind == .connect && $0.ipOnly == targetIP }) {
                        do {
                            _ = try await self.adbService.connect(address: conn.address)
                            await MainActor.run {
                                self.rememberDevice(name: conn.serviceName, address: conn.address)
                                self.qrStatusText = "✅ 已成功無線連線至 \(conn.address)！"
                                self.isQRWatching = false
                                self.showBanner("QR Code 掃碼連線成功！點「開始控制手機」就能操作囉")
                                self.selectedTab = .mirror
                            }
                            await self.refreshDevices()
                            break
                        } catch {
                            await MainActor.run {
                                self.qrStatusText = "連線重試中：\(error.localizedDescription)"
                            }
                        }
                    }
                }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
            await MainActor.run {
                if self.isQRWatching {
                    self.isQRWatching = false
                    self.qrStatusText = "QR Code 等待逾時，請點「重新產生」再試一次"
                }
            }
        }
    }

    func stopQRPairingSession() {
        qrWatchTask?.cancel()
        qrWatchTask = nil
        isQRWatching = false
    }

    // MARK: - Quick Remote Controls

    func sendKey(_ keyCode: Int, label: String) async {
        guard let device = selectedDevice, device.state.isReady else {
            showBanner("請先連接並選擇一台已授權的 Android 手機", isError: true)
            return
        }
        do {
            try await adbService.sendKeyEvent(serial: device.id, keyCode: keyCode)
            appendLog("送出按鍵：\(label)", level: .info)
        } catch {
            showBanner("按鍵送出失敗：\(error.localizedDescription)", isError: true)
        }
    }

    func expandNotifications() async {
        guard let device = selectedDevice, device.state.isReady else { return }
        do {
            try await adbService.expandNotifications(serial: device.id)
        } catch {
            showBanner(error.localizedDescription, isError: true)
        }
    }

    func sendMacClipboardToPhone() async {
        guard let device = selectedDevice, device.state.isReady else {
            showBanner("請先選擇已連線的裝置", isError: true)
            return
        }
        guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else {
            showBanner("Mac 剪貼簿目前沒有文字內容", isError: true)
            return
        }
        do {
            try await adbService.inputText(serial: device.id, text: text)
            showBanner("已將 Mac 剪貼簿文字送至手機輸入框")
            appendLog("送出剪貼簿文字（\(text.count) 字元）", level: .success)
        } catch {
            showBanner("文字送出失敗（若含中文建議直接在投屏視窗使用 ⌘V 貼上）", isError: true)
        }
    }

    func takeScreenshot() async {
        guard let device = selectedDevice, device.state.isReady else {
            showBanner("請先選擇已連線的裝置", isError: true)
            return
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        let saveURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Pictures/AndroidCast/Screenshot_\(formatter.string(from: Date())).png")

        do {
            let url = try await adbService.takeScreenshot(serial: device.id, saveURL: saveURL)
            if let image = NSImage(contentsOf: url) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.writeObjects([image])
            }
            showBanner("截圖已儲存並複製到剪貼簿：\(url.lastPathComponent)")
            appendLog("截圖成功：\(url.path)", level: .success)
        } catch {
            showBanner("截圖失敗：\(error.localizedDescription)", isError: true)
        }
    }

    func openFolder(_ subPath: String) {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(subPath)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        NSWorkspace.shared.open(url)
    }

    // MARK: - File Transfer

    func pushFiles(_ urls: [URL]) async {
        guard let device = selectedDevice, device.state.isReady else {
            showBanner("請先連接 Android 手機再拖曳檔案", isError: true)
            return
        }

        for url in urls {
            let item = TransferItem(fileName: url.lastPathComponent, direction: .toPhone, status: .inProgress)
            transfers.insert(item, at: 0)
            let itemID = item.id

            do {
                if url.pathExtension.lowercased() == "apk" {
                    _ = try await adbService.installAPK(serial: device.id, apkURL: url)
                    updateTransfer(id: itemID, status: .success("已安裝 APK"))
                    appendLog("APK 安裝成功：\(url.lastPathComponent)", level: .success)
                } else {
                    _ = try await adbService.pushFile(serial: device.id, localURL: url, remoteDir: "/sdcard/Download/")
                    updateTransfer(id: itemID, status: .success("已傳至 /sdcard/Download"))
                    appendLog("檔案傳送成功：\(url.lastPathComponent)", level: .success)
                }
            } catch {
                updateTransfer(id: itemID, status: .failed(error.localizedDescription))
                appendLog("檔案傳送失敗：\(error.localizedDescription)", level: .error)
            }
        }
        await loadRemoteFiles()
    }

    func loadRemoteFiles(path: String? = nil) async {
        guard let device = selectedDevice, device.state.isReady else { return }
        if let path { remotePath = path }
        isLoadingFiles = true
        defer { isLoadingFiles = false }

        do {
            remoteFiles = try await adbService.listRemoteFiles(serial: device.id, remoteDir: remotePath)
        } catch {
            appendLog("讀取手機資料夾失敗：\(error.localizedDescription)", level: .error)
        }
    }

    func pullRemoteFile(_ file: RemoteFileItem) async {
        guard let device = selectedDevice, device.state.isReady else { return }
        if file.isDirectory {
            await loadRemoteFiles(path: file.path)
            return
        }

        let item = TransferItem(fileName: file.name, direction: .toMac, status: .inProgress)
        transfers.insert(item, at: 0)
        let itemID = item.id
        let localDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads/AndroidCast")

        do {
            let saved = try await adbService.pullFile(serial: device.id, remotePath: file.path, localDir: localDir)
            updateTransfer(id: itemID, status: .success("已下載至 ~/Downloads/AndroidCast"))
            showBanner("已下載檔案：\(saved.lastPathComponent)")
        } catch {
            updateTransfer(id: itemID, status: .failed(error.localizedDescription))
            showBanner("下載失敗：\(error.localizedDescription)", isError: true)
        }
    }

    private func updateTransfer(id: UUID, status: TransferStatus) {
        if let idx = transfers.firstIndex(where: { $0.id == id }) {
            transfers[idx].status = status
        }
    }

    // MARK: - Helpers

    func showBanner(_ message: String, isError: Bool = false) {
        statusBanner = message
        statusIsError = isError
    }

    func appendLog(_ message: String, level: LogLevel) {
        guard allowLogCollection else { return }
        logs.insert(AppLogEntry(message: message, level: level), at: 0)
        if logs.count > 100 {
            logs.removeLast(logs.count - 100)
        }
    }

    // MARK: - Diagnostic Bug Report Generator

    func buildDiagnosticReport() -> String {
        let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let nowStr = dateFormatter.string(from: Date())

        let deviceSummary: String
        if devices.isEmpty {
            deviceSummary = "- 目前未偵測到任何裝置"
        } else {
            deviceSummary = devices.map { d in
                "- \(d.displayName) | serial=\(d.id) | type=\(d.connectionType.rawValue) | state=\(d.state.rawValue) | ip=\(d.ipAddress ?? "N/A") | mirroring=\(isMirroring(d))"
            }.joined(separator: "\n")
        }

        let logLines: String
        if logs.isEmpty {
            logLines = "(尚無系統日誌)"
        } else {
            logLines = logs.prefix(40).map { entry in
                "[\(dateFormatter.string(from: entry.timestamp))] [\(entry.level)] \(entry.message)"
            }.joined(separator: "\n")
        }

        let noteText = bugReportNote.trimmingCharacters(in: .whitespacesAndNewlines)
        let userProblem = noteText.isEmpty ? "（請在此簡述你遇到的狀況，例如：插線沒反應 / 無法點擊 / 投屏黑畫面）" : noteText

        return """
        # AndroidCast 問題回報與診斷日誌

        ## 1. 問題描述
        \(userProblem)

        ## 2. 環境資訊
        - **App 版本**：AndroidCast for macOS v1.3.0
        - **回報時間**：\(nowStr)
        - **作業系統**：macOS \(osVersion)
        - **ADB 路徑**：\(toolPaths.adbPath ?? "未偵測到")
        - **scrcpy 路徑**：\(toolPaths.scrcpyPath ?? "未偵測到")

        ## 3. 裝置狀態
        \(deviceSummary)

        ## 4. 目前投屏設定
        - 解析度上限：\(settings.maxResolution.label)
        - 編碼：\(settings.videoCodec.rawValue) | FPS：\(settings.maxFPS) | 位元率：\(settings.bitRateMbps)M
        - 音訊同步：\(settings.enableAudio) | 剪貼簿同步：\(settings.autoSyncClipboard) | 關閉手機螢幕：\(settings.turnScreenOff)

        ## 5. 最近系統與錯誤日誌 (Logs)
        ```text
        \(logLines)
        ```
        """
    }

    func copyDiagnosticReport() {
        guard allowLogCollection else {
            selectedTab = .settings
            showBanner("目前未同意收集診斷日誌（預設關閉），請先開啟同意開關後再複製回報", isError: true)
            return
        }
        let report = buildDiagnosticReport()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report, forType: .string)
        showBanner("已複製完整錯誤診斷日誌到剪貼簿！")
    }

    func sendDiagnosticReportEmail() {
        guard allowLogCollection else {
            selectedTab = .settings
            showBanner("目前未同意收集診斷日誌（預設關閉），請先至「設定與回報」開啟同意開關", isError: true)
            return
        }
        let report = buildDiagnosticReport()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report, forType: .string)

        let subject = "[AndroidCast v1.3.1 macOS] 錯誤回報 LOG"
        // Keep mailto body within safe URL length; full version is already copied to clipboard
        let truncatedBody = report.count > 1600
            ? String(report.prefix(1600)) + "\n\n...(完整日誌已自動複製到剪貼簿，直接按 ⌘V 即可貼上全部內容)"
            : report

        var components = URLComponents()
        components.scheme = "mailto"
        components.path = "aajkshi@gmail.com"
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: truncatedBody)
        ]

        if let url = components.url {
            NSWorkspace.shared.open(url)
            showBanner("已開啟寄信視窗並將完整診斷日誌複製到剪貼簿！")
        } else {
            showBanner("已複製完整診斷日誌到剪貼簿，請直接寄到 aajkshi@gmail.com")
        }
    }
}
