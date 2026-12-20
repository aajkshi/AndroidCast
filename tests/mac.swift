import Foundation

@main
struct Verify {
    static func main() {
        let message = UIMessage("shot.copied", ["file":"{file} & +.png"])
        let titles = AppLanguage.allCases.map { message.text($0) }
        precondition(Set(titles).count == 4)
        precondition(titles.allSatisfy { $0.contains("{file} & +.png") })
        for language in AppLanguage.allCases {
            precondition(L10n.t("options.clipboard", language).contains("⌘V"))
            precondition(UIMessage("report.subject", ["platform":"macOS", "version":"1.4.0"]).text(language).contains("1.4.0"))
            precondition(UIMessage("action.key", ["key":"remote.back"]).text(language).contains(L10n.t("remote.back", language)))
            precondition(!VideoResolution.original.label(language).isEmpty)
            precondition(DeviceState.offline.displayKey != DeviceState.unauthorized.displayKey)
        }
        print("PASS Swift localized status, keys, reports and shortcuts")
    }
}
