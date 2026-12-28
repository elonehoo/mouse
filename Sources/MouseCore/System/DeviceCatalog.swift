import Foundation

public struct LogiDeviceSpec: Sendable, Equatable {
    public let key: String
    public let displayName: String
    public let productIDs: [UInt16]
    public let aliases: [String]
    public let dpiMin: Int
    public let dpiMax: Int
    public let dpiStep: Int
    public let preferredGestureCIDs: [UInt16]
    public let modeShiftCID: UInt16?
    public let hasHiResWheel: Bool
    public let hasThumbWheel: Bool

    public init(
        key: String,
        displayName: String,
        productIDs: [UInt16],
        aliases: [String] = [],
        dpiMin: Int = 200,
        dpiMax: Int = 8000,
        dpiStep: Int = 50,
        preferredGestureCIDs: [UInt16] = [0x00C3, 0x00D7],
        modeShiftCID: UInt16? = 0x00C4,
        hasHiResWheel: Bool = true,
        hasThumbWheel: Bool = true
    ) {
        self.key = key
        self.displayName = displayName
        self.productIDs = productIDs
        self.aliases = aliases
        self.dpiMin = dpiMin
        self.dpiMax = dpiMax
        self.dpiStep = dpiStep
        self.preferredGestureCIDs = preferredGestureCIDs
        self.modeShiftCID = modeShiftCID
        self.hasHiResWheel = hasHiResWheel
        self.hasThumbWheel = hasThumbWheel
    }

    public func clampedDPI(_ value: Int) -> Int {
        let clamped = max(dpiMin, min(dpiMax, value))
        guard dpiStep > 1 else { return clamped }
        let offset = clamped - dpiMin
        let rounded = Int((Double(offset) / Double(dpiStep)).rounded()) * dpiStep
        return max(dpiMin, min(dpiMax, dpiMin + rounded))
    }
}

public enum DeviceCatalog {
    public static let allSpecs: [LogiDeviceSpec] = [
        LogiDeviceSpec(
            key: "mx_master_3s",
            displayName: "MX Master 3S",
            productIDs: [0xB034, 0xB043],
            aliases: [
                "MX Master 3S",
                "MX Master 3S M",
                "MX Master 3S for Mac",
                "MX Master 3S for Business",
                "Logitech MX Master 3S",
            ],
            dpiMin: 200,
            dpiMax: 8000,
            dpiStep: 50,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: true
        ),
        LogiDeviceSpec(
            key: "mx_master_4",
            displayName: "MX Master 4",
            productIDs: [0xB042, 0xB048],
            aliases: [
                "MX Master 4",
                "MX Master 4 for Mac",
                "Logitech MX Master 4",
            ],
            dpiMin: 200,
            dpiMax: 8000,
            dpiStep: 50,
            preferredGestureCIDs: [0x01A0, 0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: true
        ),
        LogiDeviceSpec(
            key: "mx_master_3",
            displayName: "MX Master 3",
            productIDs: [0xB023, 0xB028],
            aliases: [
                "MX Master 3",
                "MX Master 3 for Mac",
                "MX Master 3 Mac",
                "Wireless Mouse MX Master 3",
            ],
            dpiMin: 200,
            dpiMax: 4000,
            dpiStep: 50,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: true
        ),
        LogiDeviceSpec(
            key: "mx_master_2s",
            displayName: "MX Master 2S",
            productIDs: [0xB019],
            aliases: [
                "MX Master 2S",
                "Wireless Mouse MX Master 2S",
            ],
            dpiMin: 200,
            dpiMax: 4000,
            dpiStep: 50,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: true
        ),
        LogiDeviceSpec(
            key: "mx_anywhere_3s",
            displayName: "MX Anywhere 3S",
            productIDs: [0xB037],
            aliases: ["MX Anywhere 3S", "MX Anywhere 3S for Mac"],
            dpiMin: 200,
            dpiMax: 8000,
            dpiStep: 50,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: false
        ),
        LogiDeviceSpec(
            key: "mx_anywhere_3",
            displayName: "MX Anywhere 3",
            productIDs: [0xB025],
            aliases: ["MX Anywhere 3", "MX Anywhere 3 for Mac"],
            dpiMin: 200,
            dpiMax: 4000,
            dpiStep: 50,
            preferredGestureCIDs: [0x00C3, 0x00D7],
            modeShiftCID: 0x00C4,
            hasHiResWheel: true,
            hasThumbWheel: false
        ),
    ]

    public static func resolve(productID: UInt16?, productName: String?) -> LogiDeviceSpec? {
        if let name = productName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            let lowered = name.lowercased()
            if let exact = allSpecs.first(where: { spec in
                spec.displayName.lowercased() == lowered
                    || spec.aliases.contains(where: { $0.lowercased() == lowered })
            }) {
                return exact
            }
            if let partial = allSpecs.first(where: { spec in
                lowered.contains(spec.displayName.lowercased())
                    || spec.aliases.contains(where: { lowered.contains($0.lowercased()) })
            }) {
                return partial
            }
        }
        if let pid = productID, let byPID = allSpecs.first(where: { $0.productIDs.contains(pid) }) {
            return byPID
        }
        return nil
    }
}
