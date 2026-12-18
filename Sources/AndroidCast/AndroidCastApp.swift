import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    var onTerminate: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        onTerminate?()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct AndroidCastApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let vm = AppViewModel()

    var body: some Scene {
        WindowGroup("AndroidCast - Mac 控制 Android") {
            MainView(vm: vm)
                .onAppear {
                    let scrcpy = vm.scrcpyService
                    appDelegate.onTerminate = {
                        scrcpy.stopAll()
                    }
                }
        }
        .defaultSize(width: 960, height: 660)
    }
}
