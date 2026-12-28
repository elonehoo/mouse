import Foundation

public enum MouseButtonKey: String, Codable, CaseIterable, Sendable {
    case middle
    case back = "xbutton1"
    case forward = "xbutton2"
    case gesture
    case gestureSwipeUp = "gesture_swipe_up"
    case gestureSwipeDown = "gesture_swipe_down"
    case gestureSwipeLeft = "gesture_swipe_left"
    case gestureSwipeRight = "gesture_swipe_right"
    case modeShift = "mode_shift"
    case dpiSwitch = "dpi_switch"
    case hScrollLeft = "hscroll_left"
    case hScrollRight = "hscroll_right"
}

public struct MouseProfile: Codable, Sendable, Equatable {
    public var id: String
    public var name: String
    public var apps: [String]
    public var mappings: [String: MouseAction]

    public init(id: String, name: String, apps: [String] = [], mappings: [String: MouseAction] = [:]) {
        self.id = id
        self.name = name
        self.apps = apps
        self.mappings = mappings
    }

    public func action(for key: MouseButtonKey) -> MouseAction {
        mappings[key.rawValue] ?? .none
    }

    public func matches(appIdentities: [String]) -> Bool {
        guard !apps.isEmpty, !appIdentities.isEmpty else { return false }
        let normalizedTargets = apps.map { $0.lowercased() }
        for identity in appIdentities {
            let lowered = identity.lowercased()
            if normalizedTargets.contains(where: { target in
                lowered == target || lowered.hasSuffix(".\(target)")
            }) {
                return true
            }
        }
        return false
    }
}

public struct ScrollSettings: Codable, Sendable, Equatable {
    public var invertVertical: Bool
    public var invertHorizontal: Bool
    public var ignoreTrackpad: Bool
    public var shiftWheelHorizontalScroll: Bool
    public var preferFirmwareInvert: Bool

    public init(
        invertVertical: Bool = false,
        invertHorizontal: Bool = false,
        ignoreTrackpad: Bool = true,
        shiftWheelHorizontalScroll: Bool = true,
        preferFirmwareInvert: Bool = true
    ) {
        self.invertVertical = invertVertical
        self.invertHorizontal = invertHorizontal
        self.ignoreTrackpad = ignoreTrackpad
        self.shiftWheelHorizontalScroll = shiftWheelHorizontalScroll
        self.preferFirmwareInvert = preferFirmwareInvert
    }
}

public struct SmartShiftSettings: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var mode: WheelMode
    public var threshold: Int
    public var scrollForce: Int

    public init(
        enabled: Bool = true,
        mode: WheelMode = .ratchet,
        threshold: Int = 25,
        scrollForce: Int = 50
    ) {
        self.enabled = enabled
        self.mode = mode
        self.threshold = threshold
        self.scrollForce = scrollForce
    }

    public var asProtocolState: SmartShiftState {
        SmartShiftState(
            mode: mode,
            autoDisengageEnabled: enabled,
            threshold: threshold,
            scrollForce: scrollForce
        )
    }
}

public struct DPISettings: Codable, Sendable, Equatable {
    public var value: Int?
    public var presets: [Int]

    public init(value: Int? = nil, presets: [Int] = [800, 1200, 1600, 2400, 4000]) {
        self.value = value
        self.presets = presets
    }
}

public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case system = "system"
    case zhHans = "zh-Hans"
    case en = "en"
    case ja = "ja"

    public var nativeDisplayName: String {
        switch self {
        case .system: "System"
        case .zhHans: "简体中文"
        case .en: "English"
        case .ja: "日本語"
        }
    }
}

public struct MouseConfig: Codable, Sendable, Equatable {
    public var version: Int
    public var language: AppLanguage
    public var dpi: DPISettings
    public var smartShift: SmartShiftSettings
    public var scroll: ScrollSettings
    public var gesture: GestureConfig
    public var profiles: [MouseProfile]

    public init(
        version: Int = 1,
        language: AppLanguage = .system,
        dpi: DPISettings = DPISettings(),
        smartShift: SmartShiftSettings = SmartShiftSettings(),
        scroll: ScrollSettings = ScrollSettings(),
        gesture: GestureConfig = GestureConfig(),
        profiles: [MouseProfile] = MouseConfig.defaultProfiles
    ) {
        self.version = version
        self.language = language
        self.dpi = dpi
        self.smartShift = smartShift
        self.scroll = scroll
        self.gesture = gesture
        self.profiles = profiles
    }

    private enum CodingKeys: String, CodingKey {
        case version, language, dpi, smartShift, scroll, gesture, profiles
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        self.language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .system
        self.dpi = try container.decodeIfPresent(DPISettings.self, forKey: .dpi) ?? DPISettings()
        self.smartShift = try container.decodeIfPresent(SmartShiftSettings.self, forKey: .smartShift) ?? SmartShiftSettings()
        self.scroll = try container.decodeIfPresent(ScrollSettings.self, forKey: .scroll) ?? ScrollSettings()
        self.gesture = try container.decodeIfPresent(GestureConfig.self, forKey: .gesture) ?? GestureConfig()
        self.profiles = try container.decodeIfPresent([MouseProfile].self, forKey: .profiles) ?? MouseConfig.defaultProfiles
    }

    public static var defaultProfiles: [MouseProfile] {
        [
            MouseProfile(
                id: "default",
                name: "Default (All Apps)",
                apps: [],
                mappings: [
                    MouseButtonKey.middle.rawValue: .none,
                    MouseButtonKey.back.rawValue: .browserBack,
                    MouseButtonKey.forward.rawValue: .browserForward,
                    MouseButtonKey.modeShift.rawValue: .switchScrollMode,
                    MouseButtonKey.gesture.rawValue: .missionControl,
                    MouseButtonKey.gestureSwipeUp.rawValue: .missionControl,
                    MouseButtonKey.gestureSwipeDown.rawValue: .appExpose,
                    MouseButtonKey.gestureSwipeLeft.rawValue: .spaceRight,
                    MouseButtonKey.gestureSwipeRight.rawValue: .spaceLeft,
                    MouseButtonKey.hScrollLeft.rawValue: .none,
                    MouseButtonKey.hScrollRight.rawValue: .none,
                ]
            ),
        ]
    }

    public var defaultProfile: MouseProfile {
        profiles.first(where: { $0.id == "default" || $0.apps.isEmpty }) ?? Self.defaultProfiles[0]
    }

    public func resolvedProfile(forAppIdentities identities: [String]) -> MouseProfile {
        if let matched = profiles.first(where: { !$0.apps.isEmpty && $0.matches(appIdentities: identities) }) {
            return matched
        }
        return defaultProfile
    }

    public static var defaultConfigURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("mouse", isDirectory: true).appendingPathComponent("config.json")
    }

    public static func load(from url: URL = defaultConfigURL) throws -> MouseConfig {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return MouseConfig()
        }
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        return try decoder.decode(MouseConfig.self, from: data)
    }

    public func save(to url: URL = defaultConfigURL) throws {
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        try data.write(to: url, options: .atomic)
    }
}
