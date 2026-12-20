import Foundation

enum ConnectionType: String, Codable {
    case usb = "USB"
    case wifi = "Wi-Fi"

    var iconName: String {
        switch self {
        case .usb: return "cable.connector"
        case .wifi: return "wifi"
        }
    }
}

enum DeviceState: String, Codable {
    case device = "device"
    case unauthorized = "unauthorized"
    case offline = "offline"
    case unknown = "unknown"

    var displayKey: String {
        switch self {
        case .device: return "state.ready"
        case .unauthorized: return "state.auth"
        case .offline: return "state.offline"
        case .unknown: return "state.unknown"
        }
    }

    var isReady: Bool {
        self == .device
    }
}

struct AndroidDevice: Identifiable, Hashable {
    let id: String // ADB serial, e.g. "R58N12345" or "192.168.1.50:5555"
    var model: String
    var product: String
    var connectionType: ConnectionType
    var state: DeviceState
    var batteryLevel: Int?
    var ipAddress: String?

    var displayName: String {
        if !model.isEmpty {
            return model.replacingOccurrences(of: "_", with: " ")
        }
        return id
    }
}

struct SavedDevice: Identifiable, Codable, Hashable {
    let id: String // address e.g. "192.168.1.50:5555"
    var name: String
    var address: String
    var lastConnectedAt: Date
}

enum MDNSServiceKind: String {
    case connect = "_adb-tls-connect._tcp"
    case pairing = "_adb-tls-pairing._tcp"
}

struct MDNSServiceItem: Identifiable, Hashable {
    var id: String { "\(kind.rawValue)::\(address)" }
    let serviceName: String
    let kind: MDNSServiceKind
    let address: String // e.g. "192.168.1.50:41234"

    var ipOnly: String {
        address.components(separatedBy: ":").first ?? address
    }
}

enum VideoResolution: Int, CaseIterable, Codable, Identifiable {
    case original = 0
    case p1920 = 1920
    case p1280 = 1280
    case p1024 = 1024

    var id: Int { rawValue }
    func label(_ lang: AppLanguage) -> String {
        switch self {
        case .original: return L10n.t("video.original", lang)
        case .p1920: return "1080p (1920)"
        case .p1280: return "720p (1280)"
        case .p1024: return L10n.t("video.smooth", lang)
        }
    }
}

enum VideoCodec: String, CaseIterable, Codable, Identifiable {
    case h264 = "h264"
    case h265 = "h265"

    var id: String { rawValue }
    func label(_ lang: AppLanguage) -> String {
        switch self {
        case .h264: return L10n.t("video.h264", lang)
        case .h265: return L10n.t("video.h265", lang)
        }
    }
}

struct MirrorSettings: Codable, Equatable {
    var maxResolution: VideoResolution = .p1920
    var bitRateMbps: Int = 8
    var maxFPS: Int = 60
    var videoCodec: VideoCodec = .h264
    var enableAudio: Bool = true
    var stayAwake: Bool = true
    var turnScreenOff: Bool = false
    var alwaysOnTop: Bool = false
    var showTouches: Bool = false
    var autoSyncClipboard: Bool = true
    var recordVideo: Bool = false
}

enum TransferDirection: String {
    case toPhone = "Mac → 手機"
    case toMac = "手機 → Mac"
}

enum TransferStatus: Equatable {
    case inProgress
    case success(UIMessage)
    case failed(UIMessage)
}

struct TransferItem: Identifiable {
    let id = UUID()
    let fileName: String
    let direction: TransferDirection
    var status: TransferStatus
    let timestamp: Date = Date()
}

struct RemoteFileItem: Identifiable, Hashable {
    var id: String { path }
    let name: String
    let path: String
    let sizeText: String
    let isDirectory: Bool
}

enum LogLevel {
    case info
    case success
    case warning
    case error
}

struct AppLogEntry: Identifiable {
    let id = UUID()
    let timestamp: Date = Date()
    let message: UIMessage
    let level: LogLevel
}

enum SidebarTab: String, CaseIterable, Identifiable {
    case mirror = "投屏控制"
    case wireless = "無線連線"
    case files = "檔案互傳"
    case guide = "USB 偵錯教學"
    case settings = "設定與回報"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .mirror: return "display"
        case .wireless: return "wifi.circle"
        case .files: return "folder.badge.arrow.up.down"
        case .guide: return "book.pages"
        case .settings: return "gearshape"
        }
    }
}
