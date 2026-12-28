import Foundation

public enum LogiDeviceFamily: String, Codable, Sendable, Equatable {
    case mxMaster
    case mxAnywhere
    case mxVertical
    case mSeries
    case gSeries
    case generic
}

public enum LogicalControlSlot: String, Codable, CaseIterable, Sendable, Hashable {
    case middle
    case modeShift
    case dpiSwitch
    case thumbWheel
    case forward
    case back
    case gesture
}

public struct LogiDeviceSpec: Sendable, Equatable {
    public let key: String
    public let displayName: String
    public let family: LogiDeviceFamily
    public let productIDs: [UInt16]
    public let aliases: [String]
    public let dpiMin: Int
    public let dpiMax: Int
    public let dpiStep: Int
    public let preferredGestureCIDs: [UInt16]
    public let modeShiftCID: UInt16?
    public let dpiSwitchCID: UInt16?
    public let hasHiResWheel: Bool
    public let hasThumbWheel: Bool
    public let supportedSlots: [LogicalControlSlot]

    public init(
        key: String,
        displayName: String,
        family: LogiDeviceFamily,
        productIDs: [UInt16],
        aliases: [String] = [],
        dpiMin: Int = 200,
        dpiMax: Int = 8000,
        dpiStep: Int = 50,
        preferredGestureCIDs: [UInt16] = [0x00C3, 0x00D7],
        modeShiftCID: UInt16? = nil,
        dpiSwitchCID: UInt16? = nil,
        hasHiResWheel: Bool = false,
        hasThumbWheel: Bool = false,
        supportedSlots: [LogicalControlSlot]
    ) {
        self.key = key
        self.displayName = displayName
        self.family = family
        self.productIDs = productIDs
        self.aliases = aliases
        self.dpiMin = dpiMin
        self.dpiMax = dpiMax
        self.dpiStep = dpiStep
        self.preferredGestureCIDs = preferredGestureCIDs
        self.modeShiftCID = modeShiftCID
        self.dpiSwitchCID = dpiSwitchCID
        self.hasHiResWheel = hasHiResWheel
        self.hasThumbWheel = hasThumbWheel
        self.supportedSlots = supportedSlots
    }

    public func clampedDPI(_ value: Int) -> Int {
        let clamped = max(dpiMin, min(dpiMax, value))
        guard dpiStep > 1, dpiMax > dpiMin else { return clamped }
        let offset = clamped - dpiMin
        let rounded = Int((Double(offset) / Double(dpiStep)).rounded()) * dpiStep
        return max(dpiMin, min(dpiMax, dpiMin + rounded))
    }
}

public enum DeviceCatalog {
    public static let mxMasterSlots: [LogicalControlSlot] = [.thumbWheel, .forward, .back, .gesture, .middle, .modeShift]
    public static let mxAnywhereSmartShiftSlots: [LogicalControlSlot] = [.middle, .modeShift, .forward, .back, .thumbWheel, .gesture]
    public static let mxAnywhereBasicSlots: [LogicalControlSlot] = [.middle, .forward, .back, .thumbWheel, .gesture]
    public static let mxVerticalSlots: [LogicalControlSlot] = [.middle, .dpiSwitch, .forward, .back]
    public static let m650Slots: [LogicalControlSlot] = [.middle, .forward, .back]
    public static let m590Slots: [LogicalControlSlot] = [.middle, .forward, .back, .thumbWheel]
    public static let m720Slots: [LogicalControlSlot] = [.middle, .forward, .back, .thumbWheel, .gesture]
    public static let g502Slots: [LogicalControlSlot] = [.middle, .forward, .back, .thumbWheel]
    public static let genericSlots: [LogicalControlSlot] = [.middle, .forward, .back]

    public static let allSpecs: [LogiDeviceSpec] = [
        // MARK: - MX Master Family (5 models)
        LogiDeviceSpec(
            key: "mx_master_4",
            displayName: "MX Master 4",
            family: .mxMaster,
            productIDs: [0xB042, 0xB048],
            aliases: [
                "Logitech MX Master 4",
                "Wireless Mouse MX Master 4",
                "MX Master 4 for Mac",
                "MX Master 4 for Business",
                "MX_Master_4",
            ],
            dpiMin: 200,
            dpiMax: 8000,
            preferredGestureCIDs: [0x01A0, 0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: true,
            supportedSlots: mxMasterSlots
        ),
        LogiDeviceSpec(
            key: "mx_master_3s",
            displayName: "MX Master 3S",
            family: .mxMaster,
            productIDs: [0xB034, 0xB043],
            aliases: [
                "Logitech MX Master 3S",
                "MX Master 3S M",
                "MX Master 3S for Mac",
                "MX Master 3S for Business",
            ],
            dpiMin: 200,
            dpiMax: 8000,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: true,
            supportedSlots: mxMasterSlots
        ),
        LogiDeviceSpec(
            key: "mx_master_3",
            displayName: "MX Master 3",
            family: .mxMaster,
            productIDs: [0xB023, 0xB028],
            aliases: [
                "Wireless Mouse MX Master 3",
                "MX Master 3 for Mac",
                "MX Master 3 Mac",
                "MX Master 3 for Business",
            ],
            dpiMin: 200,
            dpiMax: 4000,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: true,
            supportedSlots: mxMasterSlots
        ),
        LogiDeviceSpec(
            key: "mx_master_2s",
            displayName: "MX Master 2S",
            family: .mxMaster,
            productIDs: [0xB019],
            aliases: [
                "Wireless Mouse MX Master 2S",
                "MX Master 2S",
            ],
            dpiMin: 200,
            dpiMax: 4000,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: true,
            supportedSlots: mxMasterSlots
        ),
        LogiDeviceSpec(
            key: "mx_master",
            displayName: "MX Master",
            family: .mxMaster,
            productIDs: [0xB012],
            aliases: [
                "Wireless Mouse MX Master",
                "MX Master",
            ],
            dpiMin: 200,
            dpiMax: 4000,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: true,
            supportedSlots: mxMasterSlots
        ),

        // MARK: - MX Anywhere Family (4 models)
        LogiDeviceSpec(
            key: "mx_anywhere_3s",
            displayName: "MX Anywhere 3S",
            family: .mxAnywhere,
            productIDs: [0xB037],
            aliases: ["Logitech MX Anywhere 3S", "MX Anywhere 3S for Mac"],
            dpiMin: 200,
            dpiMax: 8000,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: false,
            supportedSlots: mxAnywhereSmartShiftSlots
        ),
        LogiDeviceSpec(
            key: "mx_anywhere_3",
            displayName: "MX Anywhere 3",
            family: .mxAnywhere,
            productIDs: [0xB025, 0xB02D],
            aliases: ["MX Anywhere 3 for Mac", "MX Anywhere 3 for Business"],
            dpiMin: 200,
            dpiMax: 4000,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: false,
            supportedSlots: mxAnywhereSmartShiftSlots
        ),
        LogiDeviceSpec(
            key: "mx_anywhere_2s",
            displayName: "MX Anywhere 2S",
            family: .mxAnywhere,
            productIDs: [0xB01A],
            aliases: ["Wireless Mobile Mouse MX Anywhere 2S", "MX Anywhere 2S"],
            dpiMin: 200,
            dpiMax: 4000,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            hasHiResWheel: true,
            hasThumbWheel: false,
            supportedSlots: mxAnywhereBasicSlots
        ),
        LogiDeviceSpec(
            key: "mx_anywhere_2",
            displayName: "MX Anywhere 2",
            family: .mxAnywhere,
            productIDs: [0xB013, 0xB01F],
            aliases: [
                "Wireless Mouse MX Anywhere 2",
                "Wireless Mobile Mouse MX Anywhere 2",
                "MX Anywhere 2",
                "MX Anywhere 2 for Mac",
            ],
            dpiMin: 400,
            dpiMax: 1600,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            hasHiResWheel: false,
            hasThumbWheel: false,
            supportedSlots: mxAnywhereBasicSlots
        ),

        // MARK: - MX Vertical (1 model)
        LogiDeviceSpec(
            key: "mx_vertical",
            displayName: "MX Vertical",
            family: .mxVertical,
            productIDs: [0xB020],
            aliases: ["MX Vertical Wireless Mouse", "MX Vertical Advanced Ergonomic Mouse"],
            dpiMin: 400,
            dpiMax: 4000,
            preferredGestureCIDs: [],
            dpiSwitchCID: 0x00FD,
            supportedSlots: mxVerticalSlots
        ),

        // MARK: - M Multi-Device Series (3 models)
        LogiDeviceSpec(
            key: "m650",
            displayName: "M650 Signature",
            family: .mSeries,
            productIDs: [0xB02A],
            aliases: [
                "Signature M650",
                "Logi M650",
                "Logitech Signature M650",
                "M650",
                "M650 Signature",
                "Logitech M650 Signature",
                "M650 L",
                "M650 L Signature",
                "Signature M650 L",
                "M650 Signature for Business",
            ],
            dpiMin: 200,
            dpiMax: 4000,
            preferredGestureCIDs: [],
            supportedSlots: m650Slots
        ),
        LogiDeviceSpec(
            key: "m585_m590",
            displayName: "M585/M590 Multi-Device",
            family: .mSeries,
            productIDs: [], // Matched by HID++ name because it shares Unifying 0xC52B
            aliases: [
                "M585/M590 Multi-Device Mouse",
                "M585/M590",
                "M590 Multi-Device Mouse",
                "M585 Multi-Device Mouse",
                "Logitech M590",
                "Logitech M585",
                "M590",
                "M585",
            ],
            dpiMin: 200,
            dpiMax: 4000,
            preferredGestureCIDs: [],
            supportedSlots: m590Slots
        ),
        LogiDeviceSpec(
            key: "m720_triathlon",
            displayName: "M720 Triathlon",
            family: .mSeries,
            productIDs: [0xB015],
            aliases: [
                "M720 Triathlon Multi-Device Mouse",
                "M720 Triathlon Mouse",
                "M720 Triathlon",
                "Logitech M720 Triathlon",
                "M720",
            ],
            dpiMin: 1000,
            dpiMax: 1000,
            preferredGestureCIDs: [0x00D0, 0x00D7],
            supportedSlots: m720Slots
        ),

        // MARK: - G502 Gaming Family (4 models)
        LogiDeviceSpec(
            key: "g502_hero",
            displayName: "G502 HERO",
            family: .gSeries,
            productIDs: [0xC08B],
            aliases: ["G502 HERO Gaming Mouse", "G502 SE HERO Gaming Mouse", "G502 HERO SE"],
            dpiMin: 100,
            dpiMax: 25600,
            preferredGestureCIDs: [],
            supportedSlots: g502Slots
        ),
        LogiDeviceSpec(
            key: "g502_lightspeed",
            displayName: "G502 LIGHTSPEED",
            family: .gSeries,
            productIDs: [0xC08D, 0x407F],
            aliases: ["G502 LIGHTSPEED Wireless Gaming Mouse", "G502 Lightspeed Gaming Mouse"],
            dpiMin: 100,
            dpiMax: 25600,
            preferredGestureCIDs: [],
            supportedSlots: g502Slots
        ),
        LogiDeviceSpec(
            key: "g502_x",
            displayName: "G502 X",
            family: .gSeries,
            productIDs: [0xC099, 0xC098, 0xC095, 0x409F, 0x4099],
            aliases: ["G502 X Gaming Mouse", "G502 X LIGHTSPEED", "G502 X PLUS"],
            dpiMin: 100,
            dpiMax: 25600,
            preferredGestureCIDs: [],
            supportedSlots: g502Slots
        ),
        LogiDeviceSpec(
            key: "g502",
            displayName: "G502",
            family: .gSeries,
            productIDs: [0xC07D, 0xC332],
            aliases: [
                "G502 Gaming Mouse",
                "Tunable FPS Gaming Mouse G502",
                "G502 Proteus Spectrum",
                "G502 Proteus Core",
            ],
            dpiMin: 200,
            dpiMax: 12000,
            preferredGestureCIDs: [],
            supportedSlots: g502Slots
        ),
    ]

    public static func resolve(productID: UInt16?, productName: String?) -> LogiDeviceSpec? {
        if let name = productName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            let normalized = normalize(name)
            if let exact = allSpecs.first(where: { spec in
                normalize(spec.displayName) == normalized
                    || spec.aliases.contains(where: { normalize($0) == normalized })
            }) {
                return exact
            }
            if let partial = allSpecs.first(where: { spec in
                normalized.contains(normalize(spec.displayName))
                    || spec.aliases.contains(where: { normalized.contains(normalize($0)) })
            }) {
                return partial
            }
        }
        if let pid = productID, let byPID = allSpecs.first(where: { $0.productIDs.contains(pid) }) {
            return byPID
        }
        return nil
    }

    private static func normalize(_ text: String) -> String {
        text
            .lowercased()
            .replacingOccurrences(of: "_", with: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
