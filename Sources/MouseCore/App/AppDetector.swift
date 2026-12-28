import AppKit
import Foundation

/// Event-driven foreground application detector backed by NSWorkspace notifications.
/// Avoids polling NSWorkspace.frontmostApplication() (which leaks GPProcessMonitor XPC objects on macOS).
public final class AppDetector: @unchecked Sendable {
    private let lock = NSLock()
    private var observer: NSObjectProtocol?
    private var lastIdentities: [String] = []
    private let onAppChange: @Sendable ([String]) -> Void

    public init(onAppChange: @escaping @Sendable ([String]) -> Void) {
        self.onAppChange = onAppChange
    }

    deinit {
        stop()
    }

    public func start() {
        lock.lock()
        if observer != nil {
            lock.unlock()
            return
        }
        lock.unlock()

        if let frontmost = NSWorkspace.shared.frontmostApplication {
            emitIfChanged(Self.identities(for: frontmost))
        }

        let center = NSWorkspace.shared.notificationCenter
        let token = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            guard let self,
                  let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            else {
                return
            }
            self.emitIfChanged(Self.identities(for: app))
        }

        lock.lock()
        observer = token
        lock.unlock()
    }

    public func stop() {
        lock.lock()
        let token = observer
        observer = nil
        lock.unlock()

        if let token {
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
    }

    public static func identities(for app: NSRunningApplication) -> [String] {
        var result: [String] = []
        if let bundleID = app.bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines), !bundleID.isEmpty {
            result.append(bundleID.lowercased())
        }
        if let execName = app.executableURL?.lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines), !execName.isEmpty {
            let lowered = execName.lowercased()
            if !result.contains(lowered) {
                result.append(lowered)
            }
        }
        if let localized = app.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines), !localized.isEmpty {
            let lowered = localized.lowercased()
            if !result.contains(lowered) {
                result.append(lowered)
            }
        }
        return result
    }

    private func emitIfChanged(_ identities: [String]) {
        guard !identities.isEmpty else { return }
        lock.lock()
        let changed = identities != lastIdentities
        if changed {
            lastIdentities = identities
        }
        lock.unlock()

        if changed {
            onAppChange(identities)
        }
    }
}
