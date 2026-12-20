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
    @Published var qrStatusText = UIMessage("qr.wait")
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
    @Published var statusBanner: UIMessage?
    @Published var statusIsError: Bool = false
    @Published var logs: [AppLogEntry] = []
    @Published var bugReportNote: String = ""
    @Published var allowLogCollection: Bool = false
    @Published var language: AppLanguage = AppLanguage.systemDefault()

    private let logConsentKey = "AndroidCast.allowLogCollection"
    private let languageKey = "AndroidCast.language"

    var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.4.1"
    }

    func t(_ key: String, _ values: [String:String] = [:]) -> String {
        UIMessage(key, values).text(language)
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
        showBanner(toolPaths.isReady ? UIMessage("tools.found") : UIMessage("tools.invalid"), isError: !toolPaths.isReady)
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
            showBanner(UIMessage("logs.cleared"))
        } else {
            appendLog(UIMessage("logs.consent"), level: .info)
            showBanner(UIMessage("logs.enabled"))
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
                appendLog(UIMessage("adb.scanFail", ["detail": error.localizedDescription]), level: .error)
                showBanner(UIMessage("adb.scanFail", ["detail": error.localizedDescription]), isError: true)
            }
        }
    }

    func restartADBAndRefresh() async {
        refreshToolPaths()
        guard toolPaths.adbPath != nil else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        showBanner(UIMessage("adb.restart"))
        do {
            try await adbService.restartServer()
            await refreshDevices(silent: true)
            showBanner(devices.isEmpty ? UIMessage("adb.none") : UIMessage("adb.count", ["count":String(devices.count)]))
            appendLog(UIMessage("adb.done"), level: .success)
        } catch {
            showBanner(UIMessage("adb.fail", ["detail": error.localizedDescription]), isError: true)
            appendLog(UIMessage("adb.fail", ["detail": error.localizedDescription]), level: .error)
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
            appendLog(UIMessage("mirror.stopped", ["device": device.displayName]), level: .info)
            showBanner(UIMessage("mirror.stopped", ["device": device.displayName]))
            return
        }

        guard device.state.isReady else {
            showBanner(UIMessage(device.state.displayKey), isError: true)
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
                        self?.appendLog(UIMessage("", ["raw":"[scrcpy] \(line)"]), level: .info)
                    }
                },
                onTerminate: { [weak self] code in
                    Task { @MainActor [weak self] in
                        self?.activeMirrorSerials.remove(device.id)
                        if code != 0 && code != 15 {
                            self?.appendLog(UIMessage("mirror.exit", ["code": String(code)]), level: .warning)
                        } else {
                            self?.appendLog(UIMessage("mirror.closed", ["device": device.displayName]), level: .info)
                        }
                    }
                }
            )
            activeMirrorSerials.insert(device.id)
            if device.connectionType == .wifi {
                rememberDevice(name: device.displayName, address: device.id)
            }
            if let recordURL {
                showBanner(UIMessage("mirror.record", ["file": recordURL.lastPathComponent]))
            } else {
                showBanner(UIMessage("mirror.started", ["device": device.displayName]))
            }
            appendLog(UIMessage("mirror.log", ["device": device.displayName, "id": device.id]), level: .success)
        } catch {
            appendLog(UIMessage("mirror.fail", ["detail": error.localizedDescription]), level: .error)
            showBanner(UIMessage("mirror.fail", ["detail": error.localizedDescription]), isError: true)
        }
    }

    // MARK: - Wireless Connection

    func switchUSBDeviceToWiFi(_ device: AndroidDevice) async {
        guard device.connectionType == .usb, device.state.isReady else { return }
        do {
            appendLog(UIMessage("wifi.begin", ["device": device.displayName]), level: .info)
            _ = try await adbService.enableTCPIP(serial: device.id, port: 5555)
            var ip = device.ipAddress
            if ip == nil {
                ip = await adbService.getDeviceIP(serial: device.id)
            }
            guard let ip, !ip.isEmpty else {
                showBanner(UIMessage("wifi.noIP"), isError: true)
                return
            }
            // Wait briefly for adbd on phone to restart in tcpip mode
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            let addr = "\(ip):5555"
            let out = try await adbService.connect(address: addr)
            rememberDevice(name: device.displayName, address: addr)
            appendLog(UIMessage("wifi.out", ["detail": out]), level: .success)
            showBanner(UIMessage("wifi.unplug", ["address": addr]))
            await refreshDevices()
        } catch {
            appendLog(UIMessage("wifi.switchFail", ["detail": error.localizedDescription]), level: .error)
            showBanner(UIMessage("wifi.switchFail", ["detail": error.localizedDescription]), isError: true)
        }
    }

    func connectWiFi(address: String? = nil) async {
        let target = (address ?? connectAddress).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else {
            showBanner(UIMessage("wifi.ip"), isError: true)
            return
        }
        do {
            let out = try await adbService.connect(address: target)
            rememberDevice(name: target, address: target)
            appendLog(UIMessage("wifi.out", ["detail": out]), level: .success)
            showBanner(UIMessage("wifi.connected", ["address": target]))
            await refreshDevices()
        } catch {
            appendLog(UIMessage("wifi.fail", ["detail": error.localizedDescription]), level: .error)
            showBanner(UIMessage("wifi.fail", ["detail": error.localizedDescription]), isError: true)
        }
    }

    func pairWiFi() async {
        let addr = pairAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        let code = pairCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !addr.isEmpty, !code.isEmpty else {
            showBanner(UIMessage("wifi.pairInput"), isError: true)
            return
        }
        do {
            _ = try await adbService.pair(address: addr, code: code)
            appendLog(UIMessage("wifi.paired", ["detail": addr]), level: .success)
            showBanner(UIMessage("wifi.next"))
            pairCode = ""
        } catch {
            appendLog(UIMessage("wifi.pairFail", ["detail": addr]), level: .error)
            showBanner(UIMessage("wifi.pairFail", ["detail": addr]), isError: true)
        }
    }

    func disconnectWiFi(_ device: AndroidDevice) async {
        guard device.connectionType == .wifi else { return }
        scrcpyService.stopMirroring(serial: device.id)
        do {
            _ = try await adbService.disconnect(address: device.id)
            showBanner(UIMessage("wifi.disconnected", ["device": device.displayName]))
            await refreshDevices()
        } catch {
            showBanner(UIMessage("action.fail", ["detail": error.localizedDescription]), isError: true)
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
            appendLog(UIMessage("wifi.scanFail", ["detail": error.localizedDescription]), level: .warning)
        }
    }

    func startQRPairingSession() {
        stopQRPairingSession()
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        let suffix = String((0..<6).map { _ in chars.randomElement()! })
        let pass = String((0..<8).map { _ in chars.randomElement()! })
        qrSessionName = "ADB_WIFI_AndroidCast_\(suffix)"
        qrSessionPassword = pass
        qrStatusText = UIMessage("qr.scan")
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
                                self.qrStatusText = UIMessage("qr.pairing", ["address": match.address])
                            }
                            do {
                                _ = try await self.adbService.pair(address: match.address, code: self.qrSessionPassword)
                                pairedIP = match.ipOnly
                                await MainActor.run {
                                    self.qrStatusText = UIMessage("qr.connecting", ["address": match.ipOnly])
                                    self.appendLog(UIMessage("wifi.paired", ["detail": match.address]), level: .success)
                                }
                            } catch {
                                await MainActor.run {
                                    self.qrStatusText = UIMessage("qr.retry", ["detail": match.address])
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
                                self.qrStatusText = UIMessage("qr.done", ["address": conn.address])
                                self.isQRWatching = false
                                self.showBanner(UIMessage("qr.success"))
                                self.selectedTab = .mirror
                            }
                            await self.refreshDevices()
                            break
                        } catch {
                            await MainActor.run {
                                self.qrStatusText = UIMessage("qr.retryConnect", ["detail": error.localizedDescription])
                            }
                        }
                    }
                }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
            await MainActor.run {
                if self.isQRWatching {
                    self.isQRWatching = false
                    self.qrStatusText = UIMessage("qr.expired")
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
            showBanner(UIMessage("action.need"), isError: true)
            return
        }
        do {
            try await adbService.sendKeyEvent(serial: device.id, keyCode: keyCode)
            appendLog(UIMessage("action.key", ["key": label]), level: .info)
        } catch {
            showBanner(UIMessage("action.keyFail", ["detail": error.localizedDescription]), isError: true)
        }
    }

    func expandNotifications() async {
        guard let device = selectedDevice, device.state.isReady else { return }
        do {
            try await adbService.expandNotifications(serial: device.id)
        } catch {
            showBanner(UIMessage("action.fail", ["detail": error.localizedDescription]), isError: true)
        }
    }

    func sendMacClipboardToPhone() async {
        guard let device = selectedDevice, device.state.isReady else {
            showBanner(UIMessage("action.select"), isError: true)
            return
        }
        guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else {
            showBanner(UIMessage("clip.empty"), isError: true)
            return
        }
        do {
            try await adbService.inputText(serial: device.id, text: text)
            showBanner(UIMessage("clip.sent"))
            appendLog(UIMessage("clip.count", ["count": String(text.count)]), level: .success)
        } catch {
            showBanner(UIMessage("clip.fail", ["paste": "⌘V"]), isError: true)
        }
    }

    func takeScreenshot() async {
        guard let device = selectedDevice, device.state.isReady else {
            showBanner(UIMessage("action.select"), isError: true)
            return
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        let saveURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Pictures/AndroidCast/Screenshot_\(formatter.string(from: Date())).png")

        do {
            let url = try await adbService.takeScreenshot(serial: device.id, saveURL: saveURL)
            var copied = false
            if let image = NSImage(contentsOf: url) {
                NSPasteboard.general.clearContents()
                copied = NSPasteboard.general.writeObjects([image])
            }
            showBanner(UIMessage(copied ? "shot.copied" : "shot.saved", ["file":url.lastPathComponent]))
            appendLog(UIMessage("shot.saved", ["file": url.path]), level: .success)
        } catch {
            showBanner(UIMessage("shot.fail", ["detail": error.localizedDescription]), isError: true)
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
            showBanner(UIMessage("files.need"), isError: true)
            return
        }

        for url in urls {
            let item = TransferItem(fileName: url.lastPathComponent, direction: .toPhone, status: .inProgress)
            transfers.insert(item, at: 0)
            let itemID = item.id

            do {
                if url.pathExtension.lowercased() == "apk" {
                    _ = try await adbService.installAPK(serial: device.id, apkURL: url)
                    updateTransfer(id: itemID, status: .success(UIMessage("files.apk")))
                    appendLog(UIMessage("files.installLog", ["file": url.lastPathComponent]), level: .success)
                } else {
                    _ = try await adbService.pushFile(serial: device.id, localURL: url, remoteDir: "/sdcard/Download/")
                    updateTransfer(id: itemID, status: .success(UIMessage("files.sent")))
                    appendLog(UIMessage("files.sendLog", ["file": url.lastPathComponent]), level: .success)
                }
            } catch {
                updateTransfer(id: itemID, status: .failed(UIMessage("files.failed", ["detail": error.localizedDescription])))
                appendLog(UIMessage("files.failed", ["detail": error.localizedDescription]), level: .error)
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
            appendLog(UIMessage("files.readFail", ["detail": error.localizedDescription]), level: .error)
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
            updateTransfer(id: itemID, status: .success(UIMessage("files.saved")))
            showBanner(UIMessage("files.downloadLog", ["file": saved.lastPathComponent]))
        } catch {
            updateTransfer(id: itemID, status: .failed(UIMessage("files.pullFail", ["detail": error.localizedDescription])))
            showBanner(UIMessage("files.pullFail", ["detail": error.localizedDescription]), isError: true)
        }
    }

    private func updateTransfer(id: UUID, status: TransferStatus) {
        if let idx = transfers.firstIndex(where: { $0.id == id }) {
            transfers[idx].status = status
        }
    }

    // MARK: - Helpers

    func showBanner(_ message: UIMessage, isError: Bool = false) {
        statusBanner = message
        statusIsError = isError
    }

    func appendLog(_ message: UIMessage, level: LogLevel) {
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
            deviceSummary = "- " + t("nav.noDevice")
        } else {
            deviceSummary = devices.map { d in
                "- \(d.displayName) | serial=\(d.id) | type=\(d.connectionType.rawValue) | state=\(d.state.rawValue) | ip=\(d.ipAddress ?? "N/A") | mirroring=\(isMirroring(d))"
            }.joined(separator: "\n")
        }

        let logLines: String
        if logs.isEmpty {
            logLines = t("logs.empty")
        } else {
            logLines = logs.prefix(40).map { entry in
                "[\(dateFormatter.string(from: entry.timestamp))] [\(entry.level)] \(entry.message.text(language))"
            }.joined(separator: "\n")
        }

        let noteText = bugReportNote.trimmingCharacters(in: .whitespacesAndNewlines)
        let userProblem = noteText.isEmpty ? t("report.blank") : noteText

        return """
        # AndroidCast \(t("report.heading"))

        ## 1. \(t("report.description"))
        \(userProblem)

        ## 2. \(t("report.environment"))
        - **\(t("report.version"))**: AndroidCast for macOS v\(version)
        - **\(t("report.time"))**: \(nowStr)
        - **\(t("report.os"))**: macOS \(osVersion)
        - **\(t("report.path", ["tool":"ADB"]))**: \(toolPaths.adbPath ?? t("tools.absent"))
        - **\(t("report.path", ["tool":"scrcpy"]))**: \(toolPaths.scrcpyPath ?? t("tools.absent"))

        ## 3. \(t("report.devices"))
        \(deviceSummary)

        ## 4. \(t("report.settings"))
        - \(t("video.res")): \(settings.maxResolution.label(language))
        - \(t("video.codec")): \(settings.videoCodec.rawValue) | FPS: \(settings.maxFPS) | \(t("video.rate")): \(settings.bitRateMbps)
        - \(t("report.audio")): \(settings.enableAudio) | \(t("report.clip")): \(settings.autoSyncClipboard) | \(t("report.off")): \(settings.turnScreenOff)

        ## 5. \(t("report.logs"))
        ```text
        \(logLines)
        ```
        """
    }

    func copyDiagnosticReport() {
        guard allowLogCollection else {
            selectedTab = .settings
            showBanner(UIMessage("logs.required"), isError: true)
            return
        }
        let report = buildDiagnosticReport()
        NSPasteboard.general.clearContents()
        guard NSPasteboard.general.setString(report, forType: .string) else { showBanner(UIMessage("clip.failed"), isError: true); return }
        showBanner(UIMessage("report.copy"))
    }

    func sendDiagnosticReportEmail() {
        guard allowLogCollection else {
            selectedTab = .settings
            showBanner(UIMessage("logs.required"), isError: true)
            return
        }
        let report = buildDiagnosticReport()
        NSPasteboard.general.clearContents()
        guard NSPasteboard.general.setString(report, forType: .string) else { showBanner(UIMessage("clip.failed"), isError: true); return }

        let subject = t("report.subject", ["version":version, "platform":"macOS"])
        // Keep mailto body within safe URL length; full version is already copied to clipboard
        let truncatedBody = report.count > 1600
            ? String(report.prefix(1600)) + "\n\n" + t("report.truncate", ["paste":"⌘V"])
            : report

        var components = URLComponents()
        components.scheme = "mailto"
        components.path = "aajkshi@gmail.com"
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: truncatedBody)
        ]

        if let url = components.url, NSWorkspace.shared.open(url) {

            showBanner(UIMessage("report.open"))
        } else {
            showBanner(UIMessage("report.fallback", ["email": "aajkshi@gmail.com"]))
        }
    }
}
