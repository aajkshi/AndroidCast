import Foundation

final class ADBService {
    private var adbPath: String? {
        ToolLocator.locateAll().adbPath
    }

    private func requireADB() throws -> String {
        guard let path = adbPath else {
            throw ShellError.binaryNotFound("adb")
        }
        return path
    }

    func restartServer() async throws {
        let adb = try requireADB()
        _ = try? await ShellRunner.run(executablePath: adb, arguments: ["kill-server"])
        let res = try await ShellRunner.run(executablePath: adb, arguments: ["start-server"])
        if !res.isSuccess {
            throw ShellError.executionFailed(res.stderr.isEmpty ? res.stdout : res.stderr)
        }
    }

    func listDevices() async throws -> [AndroidDevice] {
        let adb = try requireADB()
        let result = try await ShellRunner.run(executablePath: adb, arguments: ["devices", "-l"])
        guard result.isSuccess else {
            throw ShellError.executionFailed(result.stderr.isEmpty ? result.stdout : result.stderr)
        }

        var devices: [AndroidDevice] = []
        let lines = result.stdout.components(separatedBy: .newlines)

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("List of devices") || trimmed.hasPrefix("*") {
                continue
            }

            let parts = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
            guard parts.count >= 2 else { continue }

            let serial = parts[0]
            let rawState = parts[1]
            let state = DeviceState(rawValue: rawState) ?? .unknown

            var model = ""
            var product = ""
            for token in parts.dropFirst(2) {
                if token.hasPrefix("model:") {
                    model = String(token.dropFirst("model:".count))
                } else if token.hasPrefix("product:") {
                    product = String(token.dropFirst("product:".count))
                }
            }

            let isWifi = serial.contains(":") || serial.contains("_adb-tls-connect")
            let device = AndroidDevice(
                id: serial,
                model: model,
                product: product,
                connectionType: isWifi ? .wifi : .usb,
                state: state,
                batteryLevel: nil,
                ipAddress: isWifi ? serial.components(separatedBy: ":").first : nil
            )
            devices.append(device)
        }

        // Enrich ready devices with battery level and IP
        for index in devices.indices where devices[index].state.isReady {
            let serial = devices[index].id
            devices[index].batteryLevel = await getBatteryLevel(serial: serial)
            if devices[index].ipAddress == nil {
                devices[index].ipAddress = await getDeviceIP(serial: serial)
            }
        }

        return devices
    }

    func getBatteryLevel(serial: String) async -> Int? {
        guard let adb = adbPath else { return nil }
        guard let res = try? await ShellRunner.run(
            executablePath: adb,
            arguments: ["-s", serial, "shell", "dumpsys", "battery"]
        ), res.isSuccess else { return nil }

        for line in res.stdout.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("level:") {
                let val = trimmed.replacingOccurrences(of: "level:", with: "")
                    .trimmingCharacters(in: .whitespaces)
                return Int(val)
            }
        }
        return nil
    }

    func getDeviceIP(serial: String) async -> String? {
        guard let adb = adbPath else { return nil }
        guard let res = try? await ShellRunner.run(
            executablePath: adb,
            arguments: ["-s", serial, "shell", "ip", "route"]
        ), res.isSuccess else { return nil }

        // Typical line: "192.168.1.0/24 dev wlan0 proto kernel scope link src 192.168.1.50"
        for line in res.stdout.components(separatedBy: .newlines) {
            if line.contains("wlan0"), let range = line.range(of: "src ") {
                let rest = line[range.upperBound...]
                if let ip = rest.split(separator: " ").first {
                    return String(ip)
                }
            }
        }
        return nil
    }

    func enableTCPIP(serial: String, port: Int = 5555) async throws -> String {
        let adb = try requireADB()
        let res = try await ShellRunner.run(executablePath: adb, arguments: ["-s", serial, "tcpip", "\(port)"])
        if !res.isSuccess {
            throw ShellError.executionFailed(res.stderr.isEmpty ? res.stdout : res.stderr)
        }
        return res.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func connect(address: String) async throws -> String {
        let adb = try requireADB()
        let normalized = address.contains(":") ? address : "\(address):5555"
        let res = try await ShellRunner.run(executablePath: adb, arguments: ["connect", normalized])
        let output = (res.stdout + " " + res.stderr).trimmingCharacters(in: .whitespacesAndNewlines)
        if !res.isSuccess || output.lowercased().contains("failed") || output.lowercased().contains("cannot") {
            throw ShellError.executionFailed(output.isEmpty ? "adb connect" : output)
        }
        return output
    }

    func disconnect(address: String) async throws -> String {
        let adb = try requireADB()
        let res = try await ShellRunner.run(executablePath: adb, arguments: ["disconnect", address])
        return res.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func pair(address: String, code: String) async throws -> String {
        let adb = try requireADB()
        let res = try await ShellRunner.run(executablePath: adb, arguments: ["pair", address, code])
        let output = (res.stdout + " " + res.stderr).trimmingCharacters(in: .whitespacesAndNewlines)
        if !res.isSuccess || output.lowercased().contains("failed") {
            throw ShellError.executionFailed(output.isEmpty ? "adb pair" : output)
        }
        return output
    }

    func listMDNSServices() async throws -> [MDNSServiceItem] {
        let adb = try requireADB()
        let res = try await ShellRunner.run(executablePath: adb, arguments: ["mdns", "services"])
        guard res.isSuccess else { return [] }

        var items: [MDNSServiceItem] = []
        // Format: <instance>\t<service_type>\t<ip>:<port>
        // e.g. adb-2A222949-xyz\t_adb-tls-connect._tcp\t192.168.1.50:41234
        for line in res.stdout.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.hasPrefix("List of discovered") { continue }
            let parts = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
            guard parts.count >= 3 else { continue }
            let name = parts[0]
            let typeStr = parts[1].trimmingCharacters(in: CharacterSet(charactersIn: "."))
            let addr = parts[2]
            if typeStr.contains("_adb-tls-connect") {
                items.append(MDNSServiceItem(serviceName: name, kind: .connect, address: addr))
            } else if typeStr.contains("_adb-tls-pairing") {
                items.append(MDNSServiceItem(serviceName: name, kind: .pairing, address: addr))
            }
        }
        return items
    }

    func sendKeyEvent(serial: String, keyCode: Int) async throws {
        let adb = try requireADB()
        let res = try await ShellRunner.run(
            executablePath: adb,
            arguments: ["-s", serial, "shell", "input", "keyevent", "\(keyCode)"]
        )
        if !res.isSuccess {
            throw ShellError.executionFailed(res.stderr)
        }
    }

    func expandNotifications(serial: String) async throws {
        let adb = try requireADB()
        _ = try await ShellRunner.run(
            executablePath: adb,
            arguments: ["-s", serial, "shell", "cmd", "statusbar", "expand-notifications"]
        )
    }

    func inputText(serial: String, text: String) async throws {
        let adb = try requireADB()
        // Escape spaces and shell meta characters for adb shell input text
        let escaped = text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: " ", with: "%s")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "&", with: "\\&")
            .replacingOccurrences(of: "(", with: "\\(")
            .replacingOccurrences(of: ")", with: "\\)")
        let res = try await ShellRunner.run(
            executablePath: adb,
            arguments: ["-s", serial, "shell", "input", "text", escaped]
        )
        if !res.isSuccess {
            throw ShellError.executionFailed(res.stderr)
        }
    }

    func takeScreenshot(serial: String, saveURL: URL) async throws -> URL {
        let adb = try requireADB()
        let res = try await ShellRunner.runData(
            executablePath: adb,
            arguments: ["-s", serial, "exec-out", "screencap", "-p"]
        )
        guard res.exitCode == 0, !res.data.isEmpty else {
            throw ShellError.executionFailed(res.stderr.isEmpty ? "adb screencap" : res.stderr)
        }
        try FileManager.default.createDirectory(
            at: saveURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try res.data.write(to: saveURL)
        return saveURL
    }

    func pushFile(serial: String, localURL: URL, remoteDir: String = "/sdcard/Download/") async throws -> String {
        let adb = try requireADB()
        let res = try await ShellRunner.run(
            executablePath: adb,
            arguments: ["-s", serial, "push", localURL.path, remoteDir]
        )
        if !res.isSuccess {
            throw ShellError.executionFailed(res.stderr.isEmpty ? res.stdout : res.stderr)
        }
        return res.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func installAPK(serial: String, apkURL: URL) async throws -> String {
        let adb = try requireADB()
        let res = try await ShellRunner.run(
            executablePath: adb,
            arguments: ["-s", serial, "install", "-r", apkURL.path]
        )
        let output = (res.stdout + " " + res.stderr).trimmingCharacters(in: .whitespacesAndNewlines)
        if !res.isSuccess || output.contains("Failure") {
            throw ShellError.executionFailed(output)
        }
        return output
    }

    func listRemoteFiles(serial: String, remoteDir: String) async throws -> [RemoteFileItem] {
        let adb = try requireADB()
        let res = try await ShellRunner.run(
            executablePath: adb,
            arguments: ["-s", serial, "shell", "ls", "-la", remoteDir]
        )
        guard res.isSuccess else {
            throw ShellError.executionFailed(res.stderr)
        }

        var items: [RemoteFileItem] = []
        let cleanDir = remoteDir.hasSuffix("/") ? remoteDir : remoteDir + "/"

        for line in res.stdout.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("total") { continue }
            // Typical Android toybox ls -la:
            // -rw-rw---- 1 u0_a123 media_rw 123456 2026-12-18 11:00 photo.jpg
            let parts = trimmed.split(maxSplits: 7, omittingEmptySubsequences: true, whereSeparator: \.isWhitespace)
            guard parts.count >= 8 else { continue }
            let perms = String(parts[0])
            let sizeBytes = Int64(parts[4]) ?? 0
            let name = String(parts[7])
            if name == "." || name == ".." { continue }

            let isDir = perms.hasPrefix("d")
            let sizeText = isDir ? "" : ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
            items.append(RemoteFileItem(
                name: name,
                path: cleanDir + name,
                sizeText: sizeText,
                isDirectory: isDir
            ))
        }
        return items.sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    func pullFile(serial: String, remotePath: String, localDir: URL) async throws -> URL {
        let adb = try requireADB()
        try FileManager.default.createDirectory(at: localDir, withIntermediateDirectories: true)
        let res = try await ShellRunner.run(
            executablePath: adb,
            arguments: ["-s", serial, "pull", remotePath, localDir.path]
        )
        if !res.isSuccess {
            throw ShellError.executionFailed(res.stderr.isEmpty ? res.stdout : res.stderr)
        }
        let fileName = URL(fileURLWithPath: remotePath).lastPathComponent
        return localDir.appendingPathComponent(fileName)
    }
}
