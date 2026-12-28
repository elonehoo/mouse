import Foundation

public enum HIDPPConstants {
    public static let logitechVendorID: UInt16 = 0x046D
    public static let boltReceiverPID: UInt16 = 0xC548
    public static let unifyingReceiverPIDs: Set<UInt16> = [0xC52B, 0xC52F, 0xC532, 0xC534]
    public static let lightspeedReceiverPIDs: Set<UInt16> = [0xC539, 0xC53A, 0xC53F, 0xC541, 0xC545, 0xC547]

    public static func isReceiverPID(_ pid: UInt16) -> Bool {
        pid == boltReceiverPID || unifyingReceiverPIDs.contains(pid) || lightspeedReceiverPIDs.contains(pid)
    }

    public static let bleDeviceIndex: UInt8 = 0xFF
    public static let shortReportID: UInt8 = 0x10
    public static let longReportID: UInt8 = 0x11
    public static let shortReportLength = 7
    public static let longReportLength = 20
    public static let softwareID: UInt8 = 0x0A
}

public enum HIDPPFeatureID: UInt16, CaseIterable, Sendable {
    case iRoot = 0x0000
    case deviceName = 0x0005
    case batteryStatus = 0x1000
    case unifiedBattery = 0x1004
    case haptic = 0x19B0
    case forceSensing = 0x19C0
    case reprogControlsV4 = 0x1B04
    case smartShift = 0x2110
    case smartShiftEnhanced = 0x2111
    case hiResWheel = 0x2120
    case hiResWheelEnhanced = 0x2121
    case lowResWheel = 0x2130
    case thumbWheel = 0x2150
    case adjustableDPI = 0x2201

    public var displayName: String {
        switch self {
        case .iRoot: "IRoot"
        case .deviceName: "DeviceName"
        case .batteryStatus: "BatteryStatus"
        case .unifiedBattery: "UnifiedBattery"
        case .haptic: "Haptic"
        case .forceSensing: "ForceSensing"
        case .reprogControlsV4: "ReprogControlsV4"
        case .smartShift: "SmartShift"
        case .smartShiftEnhanced: "SmartShiftEnhanced"
        case .hiResWheel: "HiResWheel"
        case .hiResWheelEnhanced: "HiResWheelEnhanced"
        case .lowResWheel: "LowResWheel"
        case .thumbWheel: "ThumbWheel"
        case .adjustableDPI: "AdjustableDPI"
        }
    }
}

public enum HIDPPControlID: UInt16, Sendable {
    case leftButton = 0x0050
    case rightButton = 0x0051
    case middleButton = 0x0052
    case backButton = 0x0053
    case forwardButton = 0x0056
    case gestureButton = 0x00C3
    case modeShift = 0x00C4
    case m720GestureButton = 0x00D0
    case virtualGesture = 0x00D7
    case dpiSwitch = 0x00FD
    case sensePanel = 0x01A0

    public static func displayName(for cid: UInt16) -> String {
        switch cid {
        case 0x0050: "Left Button"
        case 0x0051: "Right Button"
        case 0x0052: "Middle Button"
        case 0x0053: "Back Button"
        case 0x0056: "Forward Button"
        case 0x00C3: "Gesture Button"
        case 0x00C4: "Mode Shift (SmartShift)"
        case 0x00D0: "Gesture Button (M720)"
        case 0x00D7: "Virtual Gesture Button"
        case 0x00FD: "DPI Switch"
        case 0x01A0: "Sense Panel"
        default: String(format: "CID 0x%04X", cid)
        }
    }
}

public enum HIDPPDivertFlags {
    public static let buttonOnly: UInt8 = 0x03       // divert + dvalid
    public static let rawXY: UInt8 = 0x33            // divert + dvalid + rawXY + rawXYValid
    public static let undivertButton: UInt8 = 0x02   // dvalid only (divert=0)
    public static let undivertRawXY: UInt8 = 0x22    // dvalid + rawXYValid (divert=0, rawXY=0)
}

public enum HIDPPProtocolErrorCode: UInt8, Sendable, CustomStringConvertible {
    case unknown = 0x01
    case invalidArgument = 0x02
    case outOfRange = 0x03
    case hardwareError = 0x04
    case logitechError = 0x05
    case invalidFeatureIndex = 0x06
    case invalidFunction = 0x07
    case busy = 0x08
    case unsupported = 0x09

    public var description: String {
        switch self {
        case .unknown: "UNKNOWN"
        case .invalidArgument: "INVALID_ARGUMENT"
        case .outOfRange: "OUT_OF_RANGE"
        case .hardwareError: "HARDWARE_ERROR"
        case .logitechError: "LOGITECH_ERROR"
        case .invalidFeatureIndex: "INVALID_FEATURE_INDEX"
        case .invalidFunction: "INVALID_FUNCTION"
        case .busy: "BUSY"
        case .unsupported: "UNSUPPORTED"
        }
    }
}

public struct HIDPPPacket: Sendable, Equatable {
    public let reportID: UInt8?
    public let deviceIndex: UInt8
    public let featureIndex: UInt8
    public let function: UInt8
    public let softwareID: UInt8
    public let params: [UInt8]

    public init(
        reportID: UInt8? = HIDPPConstants.longReportID,
        deviceIndex: UInt8,
        featureIndex: UInt8,
        function: UInt8,
        softwareID: UInt8 = HIDPPConstants.softwareID,
        params: [UInt8] = []
    ) {
        self.reportID = reportID
        self.deviceIndex = deviceIndex
        self.featureIndex = featureIndex
        self.function = function & 0x0F
        self.softwareID = softwareID & 0x0F
        self.params = params
    }

    /// Always encode as 20-byte HID++ long report for BLE + Bolt compatibility.
    public func encodeLong() -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: HIDPPConstants.longReportLength)
        bytes[0] = HIDPPConstants.longReportID
        bytes[1] = deviceIndex
        bytes[2] = featureIndex
        bytes[3] = ((function & 0x0F) << 4) | (softwareID & 0x0F)
        let maxParamCount = HIDPPConstants.longReportLength - 4
        for (idx, value) in params.prefix(maxParamCount).enumerated() {
            bytes[4 + idx] = value
        }
        return bytes
    }

    public static func decode(_ raw: [UInt8], allowHeaderless: Bool = false) -> HIDPPPacket? {
        guard raw.count >= 4 else { return nil }
        let isShort = raw[0] == HIDPPConstants.shortReportID && raw.count >= HIDPPConstants.shortReportLength
        let isLong = raw[0] == HIDPPConstants.longReportID && raw.count >= HIDPPConstants.longReportLength

        let offset: Int
        let reportID: UInt8?
        if isShort || isLong {
            offset = 1
            reportID = raw[0]
        } else if allowHeaderless {
            offset = 0
            reportID = nil
        } else {
            // Reject standard non-HID++ reports (e.g. BLE mouse Report ID 0x02).
            return nil
        }

        let deviceIndex = raw[offset]
        let featureIndex = raw[offset + 1]
        let fsw = raw[offset + 2]
        let function = (fsw >> 4) & 0x0F
        let softwareID = fsw & 0x0F
        let params = Array(raw[(offset + 3)...])
        return HIDPPPacket(
            reportID: reportID,
            deviceIndex: deviceIndex,
            featureIndex: featureIndex,
            function: function,
            softwareID: softwareID,
            params: params
        )
    }

    public var isHIDPP20Error: Bool {
        featureIndex == 0xFF
    }

    public var hidpp20ErrorCode: HIDPPProtocolErrorCode? {
        guard isHIDPP20Error, params.count >= 2 else { return nil }
        return HIDPPProtocolErrorCode(rawValue: params[1])
    }

    public func isHIDPP10Rejection(forFeature expectedFeature: UInt8, function expectedFunc: UInt8, sw expectedSW: UInt8) -> Bool {
        guard featureIndex == 0x8F, params.count >= 2 else { return false }
        let rejectedFeature = ((function & 0x0F) << 4) | (softwareID & 0x0F)
        let expectedFSW = ((expectedFunc & 0x0F) << 4) | (expectedSW & 0x0F)
        return rejectedFeature == expectedFeature && params[0] == expectedFSW
    }
}

public struct ReprogControlInfo: Sendable, Equatable {
    public let index: Int
    public let cid: UInt16
    public let task: UInt16
    public let flags: UInt16
    public let position: UInt8
    public let group: UInt8
    public let groupMask: UInt8

    public var isDivertable: Bool { (flags & 0x0020) != 0 }
    public var isPersistDivertable: Bool { (flags & 0x0040) != 0 }
    public var isVirtual: Bool { (flags & 0x0080) != 0 }
    public var supportsRawXY: Bool { (flags & 0x0100) != 0 || (flags & 0x0200) != 0 }
    public var displayName: String { HIDPPControlID.displayName(for: cid) }

    public static func parse(index: Int, params: [UInt8]) -> ReprogControlInfo? {
        guard params.count >= 9 else { return nil }
        let cid = (UInt16(params[0]) << 8) | UInt16(params[1])
        let task = (UInt16(params[2]) << 8) | UInt16(params[3])
        let flags = UInt16(params[4]) | (UInt16(params[8]) << 8)
        return ReprogControlInfo(
            index: index,
            cid: cid,
            task: task,
            flags: flags,
            position: params[5],
            group: params[6],
            groupMask: params[7]
        )
    }
}

public struct BatteryStatus: Sendable, Equatable {
    public let percentage: Int
    public let isCharging: Bool
    public let rawState: UInt8

    public static func parse(params: [UInt8]) -> BatteryStatus? {
        guard let level = params.first, level <= 100 else { return nil }
        let state = params.count > 2 ? params[2] : 0
        let charging = (1...4).contains(state)
        return BatteryStatus(percentage: Int(level), isCharging: charging, rawState: state)
    }
}

public enum WheelMode: String, Codable, Sendable, Equatable {
    case ratchet
    case freeSpin = "freespin"

    public var protocolByte: UInt8 {
        switch self {
        case .freeSpin: 0x01
        case .ratchet: 0x02
        }
    }
}

public struct SmartShiftState: Sendable, Equatable {
    public let mode: WheelMode
    public let autoDisengageEnabled: Bool
    public let threshold: Int
    public let scrollForce: Int?

    public static let minThreshold = 1
    public static let maxThreshold = 50
    public static let disabledThresholdByte: UInt8 = 0xFF

    public init(
        mode: WheelMode,
        autoDisengageEnabled: Bool,
        threshold: Int = 25,
        scrollForce: Int? = nil
    ) {
        self.mode = mode
        self.autoDisengageEnabled = autoDisengageEnabled
        self.threshold = max(Self.minThreshold, min(Self.maxThreshold, threshold))
        self.scrollForce = scrollForce
    }

    public static func parse(params: [UInt8], enhanced: Bool) -> SmartShiftState {
        let modeByte = params.first ?? 0
        let autoDisengage = params.count > 1 ? Int(params[1]) : 0
        let scrollForce: Int? = (enhanced && params.count > 2 && params[2] > 0) ? Int(params[2]) : nil

        if modeByte == WheelMode.freeSpin.protocolByte {
            let threshold = (minThreshold...maxThreshold).contains(autoDisengage) ? autoDisengage : 25
            return SmartShiftState(
                mode: .freeSpin,
                autoDisengageEnabled: false,
                threshold: threshold,
                scrollForce: scrollForce
            )
        }

        if (minThreshold...maxThreshold).contains(autoDisengage) {
            return SmartShiftState(
                mode: .ratchet,
                autoDisengageEnabled: true,
                threshold: autoDisengage,
                scrollForce: scrollForce
            )
        }

        return SmartShiftState(
            mode: .ratchet,
            autoDisengageEnabled: false,
            threshold: 25,
            scrollForce: scrollForce
        )
    }

    public func encodeWriteParams(enhanced: Bool) -> [UInt8] {
        let forceByte: UInt8
        if enhanced, let force = scrollForce {
            forceByte = UInt8(max(1, min(100, force)))
        } else {
            forceByte = 0x00
        }

        if autoDisengageEnabled {
            let clamped = UInt8(max(Self.minThreshold, min(Self.maxThreshold, threshold)))
            return [WheelMode.ratchet.protocolByte, clamped, forceByte]
        } else if mode == .freeSpin {
            return [WheelMode.freeSpin.protocolByte, 0x00, forceByte]
        } else {
            return [WheelMode.ratchet.protocolByte, Self.disabledThresholdByte, forceByte]
        }
    }
}

public enum HIDPPParsers {
    public static func parseDivertedCIDs(params: [UInt8]) -> Set<UInt16> {
        var result: Set<UInt16> = []
        var idx = 0
        while idx + 1 < params.count {
            let cid = (UInt16(params[idx]) << 8) | UInt16(params[idx + 1])
            if cid == 0 {
                break
            }
            result.insert(cid)
            idx += 2
        }
        return result
    }

    public static func parseRawXY(params: [UInt8]) -> (dx: Int16, dy: Int16)? {
        guard params.count >= 4 else { return nil }
        let dx = Int16(bitPattern: (UInt16(params[0]) << 8) | UInt16(params[1]))
        let dy = Int16(bitPattern: (UInt16(params[2]) << 8) | UInt16(params[3]))
        return (dx, dy)
    }

    /// Read-modify-write for 0x2121 wheel mode byte:
    /// clears bit0 (target=HID), drives bit2 (invert), preserves bit1 (resolution) and reserved bits.
    public static func updatedHiResWheelMode(current: UInt8, invertVertical: Bool) -> UInt8 {
        let targetBit: UInt8 = 0x01
        let invertBit: UInt8 = 0x04
        let cleared = current & ~(targetBit | invertBit)
        return invertVertical ? (cleared | invertBit) : cleared
    }
}
