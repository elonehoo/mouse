import AppKit
import Foundation
import MouseCore
import Observation

@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    var config: MouseConfig
    var status: MouseEngineStatus
    var isAccessibilityTrusted: Bool
    var isInputMonitoringGranted: Bool
    var engineRunning: Bool = false
    var startupError: String?
    var recentLogs: [String] = []
    var loginItemEnabled: Bool = false
    var loginItemError: String?

    private let engine: MouseEngine
    private var accessibilityTimer: Timer?
    private let maxLogEntries = 120

    var l10n: L10n {
        L10n(preference: config.language)
    }

    func setLanguage(_ language: AppLanguage) {
        config.language = language
        try? config.save()
    }

    private init() {
        let loadedConfig = (try? MouseConfig.load()) ?? MouseConfig()
        self.config = loadedConfig
        self.engine = MouseEngine(config: loadedConfig)
        self.status = engine.snapshotStatus()
        self.isAccessibilityTrusted = Accessibility.isTrusted(prompt: false)
        self.isInputMonitoringGranted = InputMonitoring.isGranted
        self.loginItemEnabled = LoginItem.isEnabled

        engine.onLog = { [weak self] line in
            Task { @MainActor [weak self] in
                self?.appendLog(line)
            }
        }
        engine.onStatusChange = { [weak self] newStatus in
            Task { @MainActor [weak self] in
                self?.status = newStatus
            }
        }
    }

    func startIfPossible() {
        isAccessibilityTrusted = Accessibility.isTrusted(prompt: false)
        isInputMonitoringGranted = InputMonitoring.isGranted

        if !engineRunning {
            do {
                try engine.start(requireEventTap: false)
                engineRunning = true
                startupError = nil
            } catch {
                startupError = error.localizedDescription
                appendLog("[App] Failed to start engine: \(error.localizedDescription)")
            }
        }

        if isAccessibilityTrusted {
            _ = engine.tryEnableEventTapIfTrusted()
        } else {
            startupError = "Accessibility permission is required to intercept mouse buttons and gestures."
        }

        if isAccessibilityTrusted && isInputMonitoringGranted {
            stopAccessibilityPolling()
        } else {
            startAccessibilityPolling()
        }
        status = engine.snapshotStatus()
    }

    func stop() {
        stopAccessibilityPolling()
        engine.stop()
        engineRunning = false
    }

    func requestAccessibilityPermission() {
        _ = Accessibility.isTrusted(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        startAccessibilityPolling()
    }

    func requestInputMonitoringPermission() {
        _ = InputMonitoring.requestAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
        startAccessibilityPolling()
    }

    func refreshDiagnostics() {
        let wasInputGranted = isInputMonitoringGranted
        isAccessibilityTrusted = Accessibility.isTrusted(prompt: false)
        isInputMonitoringGranted = InputMonitoring.isGranted
        loginItemEnabled = LoginItem.isEnabled
        if isAccessibilityTrusted {
            _ = engine.tryEnableEventTapIfTrusted()
        }
        if !wasInputGranted && isInputMonitoringGranted {
            engine.reconnect()
        }
        if isAccessibilityTrusted && isInputMonitoringGranted {
            stopAccessibilityPolling()
        }
        status = engine.snapshotStatus()
    }

    func saveAndApplyConfig() {
        do {
            try config.save()
        } catch {
            appendLog("[App] Failed to save config: \(error.localizedDescription)")
        }
        engine.updateConfig(config)
    }

    func setDPI(_ value: Int) {
        let clamped = max(status.dpiMin, min(status.dpiMax, value))
        config.dpi.value = clamped
        try? config.save()
        engine.setDPI(clamped)
    }

    func updateSmartShift(_ smartShift: SmartShiftSettings) {
        config.smartShift = smartShift
        try? config.save()
        engine.setSmartShift(smartShift)
    }

    func switchScrollMode() {
        engine.switchScrollMode()
    }

    func toggleSmartShift() {
        config.smartShift.enabled.toggle()
        if config.smartShift.enabled {
            config.smartShift.mode = .ratchet
        }
        try? config.save()
        engine.setSmartShift(config.smartShift)
    }

    func reconnectMouse() {
        engine.reconnect()
    }

    func setLoginItem(enabled: Bool) {
        do {
            try LoginItem.setEnabled(enabled)
            loginItemEnabled = LoginItem.isEnabled
            loginItemError = nil
        } catch {
            loginItemEnabled = LoginItem.isEnabled
            loginItemError = "Requires running from Mouse.app bundle (\(error.localizedDescription))"
        }
    }

    // MARK: - Profile Helpers

    func bindingForAction(profileID: String, key: MouseButtonKey) -> MouseAction {
        guard let profile = config.profiles.first(where: { $0.id == profileID }) else {
            return .none
        }
        return profile.action(for: key)
    }

    func setAction(_ action: MouseAction, profileID: String, key: MouseButtonKey) {
        guard let index = config.profiles.firstIndex(where: { $0.id == profileID }) else { return }
        config.profiles[index].mappings[key.rawValue] = action
        saveAndApplyConfig()
    }

    @discardableResult
    func addProfile(name: String, appBundleID: String) -> String {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanID = appBundleID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let id = UUID().uuidString.lowercased()
        let template = config.defaultProfile.mappings
        let profile = MouseProfile(
            id: id,
            name: cleanName.isEmpty ? cleanID : cleanName,
            apps: cleanID.isEmpty ? [] : [cleanID],
            mappings: template
        )
        config.profiles.append(profile)
        saveAndApplyConfig()
        return id
    }

    func deleteProfile(id: String) {
        guard id != "default" else { return }
        config.profiles.removeAll { $0.id == id }
        saveAndApplyConfig()
    }

    func resetProfileMappings(id: String) {
        guard let idx = config.profiles.firstIndex(where: { $0.id == id }) else { return }
        config.profiles[idx].mappings = MouseConfig.defaultProfiles[0].mappings
        saveAndApplyConfig()
    }

    /// Optional one-click migration from ~/Library/Application Support/Mouser/config.json.
    func importFromMouserIfAvailable() -> String {
        let mouserURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Mouser/config.json")
        guard FileManager.default.fileExists(atPath: mouserURL.path) else {
            return "No Mouser config found at ~/Library/Application Support/Mouser/config.json"
        }

        do {
            let data = try Data(contentsOf: mouserURL)
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return "Invalid Mouser config format"
            }

            if let settings = root["settings"] as? [String: Any] {
                if let dpi = settings["dpi"] as? Int { config.dpi.value = dpi }
                if let invV = settings["invert_vscroll"] as? Bool { config.scroll.invertVertical = invV }
                if let invH = settings["invert_hscroll"] as? Bool { config.scroll.invertHorizontal = invH }
                if let ignoreTP = settings["ignore_trackpad"] as? Bool { config.scroll.ignoreTrackpad = ignoreTP }
                if let ssEnabled = settings["smart_shift_enabled"] as? Bool { config.smartShift.enabled = ssEnabled }
                if let ssThreshold = settings["smart_shift_threshold"] as? Int { config.smartShift.threshold = ssThreshold }
                if let ssMode = settings["smart_shift_mode"] as? String, let mode = WheelMode(rawValue: ssMode) {
                    config.smartShift.mode = mode
                }
                if let gThreshold = settings["gesture_threshold"] as? Double { config.gesture.threshold = gThreshold }
            }

            let keyMap: [String: MouseButtonKey] = [
                "middle": .middle,
                "xbutton1": .back,
                "xbutton2": .forward,
                "gesture": .gesture,
                "gesture_up": .gestureSwipeUp,
                "gesture_down": .gestureSwipeDown,
                "gesture_left": .gestureSwipeLeft,
                "gesture_right": .gestureSwipeRight,
                "mode_shift": .modeShift,
                "dpi_switch": .dpiSwitch,
                "hscroll_left": .hScrollLeft,
                "hscroll_right": .hScrollRight,
            ]

            if let profilesDict = root["profiles"] as? [String: [String: Any]] {
                var importedProfiles: [MouseProfile] = []
                for (profileKey, body) in profilesDict.sorted(by: { $0.key < $1.key }) {
                    let label = (body["label"] as? String) ?? profileKey
                    let apps = (body["apps"] as? [String]) ?? []
                    let rawMappings = (body["mappings"] as? [String: String]) ?? [:]
                    var mapped: [String: MouseAction] = [:]
                    for (oldKey, rawAction) in rawMappings {
                        if let buttonKey = keyMap[oldKey] {
                            mapped[buttonKey.rawValue] = MouseAction(identifier: rawAction)
                        }
                    }
                    importedProfiles.append(MouseProfile(
                        id: profileKey,
                        name: label,
                        apps: apps,
                        mappings: mapped
                    ))
                }
                if !importedProfiles.isEmpty {
                    config.profiles = importedProfiles
                }
            }

            saveAndApplyConfig()
            appendLog("[App] Imported settings and profiles from Mouser config.json")
            return "Imported \(config.profiles.count) profile(s) from Mouser."
        } catch {
            return "Import failed: \(error.localizedDescription)"
        }
    }

    func revealConfigInFinder() {
        let url = MouseConfig.defaultConfigURL
        if !FileManager.default.fileExists(atPath: url.path) {
            try? config.save(to: url)
        }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func clearLogs() {
        recentLogs.removeAll()
    }

    // MARK: - Private

    private func appendLog(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let stamped = "[\(formatter.string(from: Date()))] \(message)"
        recentLogs.append(stamped)
        if recentLogs.count > maxLogEntries {
            recentLogs.removeFirst(recentLogs.count - maxLogEntries)
        }
    }

    private func startAccessibilityPolling() {
        guard accessibilityTimer == nil else { return }
        accessibilityTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let acc = Accessibility.isTrusted(prompt: false)
                let inp = InputMonitoring.isGranted
                if acc != self.isAccessibilityTrusted || inp != self.isInputMonitoringGranted {
                    self.refreshDiagnostics()
                }
            }
        }
    }

    private func stopAccessibilityPolling() {
        accessibilityTimer?.invalidate()
        accessibilityTimer = nil
    }
}
