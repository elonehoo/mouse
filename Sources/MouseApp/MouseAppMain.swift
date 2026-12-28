import AppKit
import MouseCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        if let bundleID = Bundle.main.bundleIdentifier {
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            if running.count > 1 {
                running.first(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier })?.activate()
                NSApp.terminate(nil)
                return
            }
        }

        Task { @MainActor in
            AppModel.shared.startIfPossible()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated {
            AppModel.shared.stop()
        }
    }
}

@main
struct MouseMenuBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.shared

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(model: model)
        } label: {
            Label {
                Text("Mouse")
            } icon: {
                Image(systemName: model.status.connected ? "computermouse.fill" : "computermouse")
            }
        }
        .menuBarExtraStyle(.window)

        Window("Mouse", id: "settings") {
            SettingsWindowView(model: model)
                .frame(minWidth: 780, minHeight: 650)
                .windowGlassBackground()
        }
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 880, height: 740)
        .windowResizability(.contentMinSize)
    }
}
