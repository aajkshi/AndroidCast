import Foundation

final class ScrcpyService {
    private var activeProcesses: [String: Process] = [:]
    private let lock = NSLock()

    func isRunning(serial: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return activeProcesses[serial]?.isRunning ?? false
    }

    func activeSerials() -> Set<String> {
        lock.lock()
        defer { lock.unlock() }
        return Set(activeProcesses.filter { $0.value.isRunning }.keys)
    }

    func startMirroring(
        device: AndroidDevice,
        settings: MirrorSettings,
        recordURL: URL? = nil,
        onOutput: @escaping (String) -> Void,
        onTerminate: @escaping (Int32) -> Void
    ) throws {
        let tools = ToolLocator.locateAll()
        guard let scrcpyPath = tools.scrcpyPath else {
            throw ShellError.binaryNotFound("scrcpy")
        }
        guard let adbPath = tools.adbPath else {
            throw ShellError.binaryNotFound("adb")
        }

        // Stop existing session for this device if any
        stopMirroring(serial: device.id)

        var args: [String] = [
            "--serial", device.id,
            "--window-title", "AndroidCast - \(device.displayName)",
            "--video-bit-rate", "\(settings.bitRateMbps)M",
            "--max-fps", "\(settings.maxFPS)",
            "--video-codec", settings.videoCodec.rawValue
        ]

        if settings.maxResolution != .original {
            args.append(contentsOf: ["--max-size", "\(settings.maxResolution.rawValue)"])
        }

        if !settings.enableAudio {
            args.append("--no-audio")
        }

        if settings.stayAwake {
            args.append("--stay-awake")
        }

        if settings.turnScreenOff {
            args.append("--turn-screen-off")
        }

        if settings.alwaysOnTop {
            args.append("--always-on-top")
        }

        if settings.showTouches {
            args.append("--show-touches")
        }

        if !settings.autoSyncClipboard {
            args.append("--no-clipboard-autosync")
        }

        if let recordURL {
            try FileManager.default.createDirectory(
                at: recordURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            args.append(contentsOf: ["--record", recordURL.path])
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: scrcpyPath)
        process.arguments = args

        var env = ProcessInfo.processInfo.environment
        env["ADB"] = adbPath
        // Ensure scrcpy finds scrcpy-server in its own directory if installed standalone
        let scrcpyDir = URL(fileURLWithPath: scrcpyPath).deletingLastPathComponent().path
        let serverCandidate = "\(scrcpyDir)/scrcpy-server"
        if FileManager.default.fileExists(atPath: serverCandidate) {
            env["SCRCPY_SERVER_PATH"] = serverCandidate
        }
        process.environment = env

        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = outputPipe

        outputPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty, let line = String(data: data, encoding: .utf8) else { return }
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                onOutput(trimmed)
            }
        }

        process.terminationHandler = { [weak self] proc in
            outputPipe.fileHandleForReading.readabilityHandler = nil
            self?.lock.lock()
            self?.activeProcesses.removeValue(forKey: device.id)
            self?.lock.unlock()
            onTerminate(proc.terminationStatus)
        }

        try process.run()

        lock.lock()
        activeProcesses[device.id] = process
        lock.unlock()
    }

    func stopMirroring(serial: String) {
        lock.lock()
        let proc = activeProcesses.removeValue(forKey: serial)
        lock.unlock()

        if let proc, proc.isRunning {
            proc.terminate()
        }
    }

    func stopAll() {
        lock.lock()
        let procs = Array(activeProcesses.values)
        activeProcesses.removeAll()
        lock.unlock()

        for proc in procs where proc.isRunning {
            proc.terminate()
        }
    }
}
