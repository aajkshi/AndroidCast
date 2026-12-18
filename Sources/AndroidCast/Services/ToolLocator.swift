import Foundation

struct ToolPaths {
    var adbPath: String?
    var scrcpyPath: String?

    var isReady: Bool {
        adbPath != nil && scrcpyPath != nil
    }
}

enum ToolLocator {
    static let customADBKey = "AndroidCast.customADBPath"
    static let customScrcpyKey = "AndroidCast.customScrcpyPath"

    static func locateAll() -> ToolPaths {
        let customADB = UserDefaults.standard.string(forKey: customADBKey)
        let customScrcpy = UserDefaults.standard.string(forKey: customScrcpyKey)

        let adb = findBinary(named: "adb", customPath: customADB)
        let scrcpy = findBinary(named: "scrcpy", customPath: customScrcpy)
        return ToolPaths(adbPath: adb, scrcpyPath: scrcpy)
    }

    static func findBinary(named name: String, customPath: String? = nil) -> String? {
        let fm = FileManager.default

        if let custom = customPath, !custom.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           fm.isExecutableFile(atPath: custom) {
            return custom
        }

        let home = fm.homeDirectoryForCurrentUser.path
        var candidates: [String] = []

        // 1. Bundled inside .app/Contents/Resources/bin
        if let resourcePath = Bundle.main.resourcePath {
            candidates.append("\(resourcePath)/bin/\(name)")
        }

        // 2. AndroidCast managed bin directory (~/.android-cast/bin)
        candidates.append("\(home)/.android-cast/bin/\(name)")

        // 3. Common Homebrew & macOS paths
        candidates.append(contentsOf: [
            "/opt/homebrew/bin/\(name)",
            "/usr/local/bin/\(name)",
            "\(home)/Library/Android/sdk/platform-tools/\(name)",
            "\(home)/.local/bin/\(name)"
        ])

        // 4. Current process PATH
        if let pathEnv = ProcessInfo.processInfo.environment["PATH"] {
            for dir in pathEnv.split(separator: ":") {
                candidates.append("\(dir)/\(name)")
            }
        }

        for path in candidates {
            if fm.isExecutableFile(atPath: path) {
                return path
            }
        }
        return nil
    }
}
