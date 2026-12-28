import Foundation

public struct HIDPPProbeResult: Sendable {
    public let descriptor: HIDDeviceDescriptor
    public let deviceIndex: UInt8
    public let deviceName: String
    public let spec: LogiDeviceSpec?
    public let featureIndexes: [HIDPPFeatureID: UInt8]
    public let battery: BatteryStatus?
    public let currentDPI: Int?
    public let defaultDPI: Int?
    public let smartShift: SmartShiftState?
    public let hiResWheelMode: UInt8?
    public let reprogControls: [ReprogControlInfo]
}

public enum HIDPPClientError: Error, LocalizedError, Sendable {
    case noSupportedDeviceFound
    case featureUnsupported(HIDPPFeatureID)
    case requestFailed(String)

    public var errorDescription: String? {
        switch self {
        case .noSupportedDeviceFound:
            return "No Logitech HID++ 2.0 mouse found (ensure it is awake and Logi Options+ is not running)"
        case let .featureUnsupported(feature):
            return "Device does not support HID++ feature \(feature.displayName) (0x\(String(format: "%04X", feature.rawValue)))"
        case let .requestFailed(msg):
            return "HID++ request failed: \(msg)"
        }
    }
}

/// Synchronous HID++ 2.0 protocol client that runs on a single owning thread (or directly in CLI probes).
public final class HIDPPClient {
    private let transport: HIDTransportProtocol

    public private(set) var descriptor: HIDDeviceDescriptor?
    public private(set) var deviceIndex: UInt8 = HIDPPConstants.bleDeviceIndex
    public private(set) var deviceName: String = ""
    public private(set) var spec: LogiDeviceSpec?
    public private(set) var featureIndexes: [HIDPPFeatureID: UInt8] = [:]
    public private(set) var reprogControls: [ReprogControlInfo] = []

    public private(set) var divertedGestureCID: UInt16?
    public private(set) var rawXYEnabled: Bool = false
    public private(set) var divertedExtraCIDs: Set<UInt16> = []
    public private(set) var nativeWheelInvertActive: Bool = false
    private var initialHiResWheelMode: UInt8?

    public var onDivertedButtons: ((Set<UInt16>) -> Void)?
    public var onRawXY: ((Int16, Int16) -> Void)?
    public var onBatteryUpdate: ((BatteryStatus) -> Void)?

    public init(transport: HIDTransportProtocol = IOKitHIDTransport()) {
        self.transport = transport
    }

    deinit {
        disconnect()
    }

    public var isConnected: Bool {
        transport.isOpen && !featureIndexes.isEmpty
    }

    /// Connect to the first responsive Logitech HID++ 2.0 device from the provided descriptors.
    /// Supports direct Bluetooth, Bolt/Unifying/Lightspeed receivers, and G502-style mice without REPROG_V4.
    public func connect(descriptors: [HIDDeviceDescriptor]) throws -> HIDPPProbeResult {
        disconnect()

        for candidate in descriptors {
            do {
                try transport.open(descriptor: candidate)
            } catch {
                continue
            }

            let deviceIndexes: [UInt8]
            let probeTimeoutMs: Int
            if candidate.isBluetooth {
                deviceIndexes = [HIDPPConstants.bleDeviceIndex]
                probeTimeoutMs = 900
            } else if candidate.isReceiver {
                deviceIndexes = [1, 2, 3, 4, 5, 6]
                probeTimeoutMs = 1200
            } else {
                deviceIndexes = [HIDPPConstants.bleDeviceIndex, 1, 2, 3, 4, 5, 6]
                probeTimeoutMs = 500
            }

            for idx in deviceIndexes {
                self.deviceIndex = idx
                if let reprogIdx = findFeature(.reprogControlsV4, timeoutMs: probeTimeoutMs) {
                    self.descriptor = candidate
                    self.featureIndexes = [.reprogControlsV4: reprogIdx]
                    return buildProbeResult(for: candidate, deviceIndex: idx)
                }
                // G502 family exposes ADJUSTABLE_DPI without REPROG_CONTROLS_V4.
                if let dpiIdx = findFeature(.adjustableDPI, timeoutMs: min(probeTimeoutMs, 600)) {
                    self.descriptor = candidate
                    self.featureIndexes = [.adjustableDPI: dpiIdx]
                    return buildProbeResult(for: candidate, deviceIndex: idx)
                }
            }

            transport.close()
        }

        throw HIDPPClientError.noSupportedDeviceFound
    }

    public func disconnect() {
        if transport.isOpen {
            undivertAll()
            transport.close()
        }
        descriptor = nil
        featureIndexes = [:]
        reprogControls = []
        divertedGestureCID = nil
        rawXYEnabled = false
        divertedExtraCIDs = []
        nativeWheelInvertActive = false
        initialHiResWheelMode = nil
    }

    // MARK: - Feature Queries

    public func findFeature(_ feature: HIDPPFeatureID, timeoutMs: Int = 1500) -> UInt8? {
        let hi = UInt8((feature.rawValue >> 8) & 0xFF)
        let lo = UInt8(feature.rawValue & 0xFF)
        guard let resp = request(featureIndex: 0x00, function: 0, params: [hi, lo, 0x00], timeoutMs: timeoutMs),
              let index = resp.params.first,
              index != 0
        else {
            return nil
        }
        return index
    }

    public func queryDeviceName() -> String? {
        guard let featIdx = featureIndexes[.deviceName] ?? findFeature(.deviceName) else {
            return nil
        }
        featureIndexes[.deviceName] = featIdx
        guard let lenResp = request(featureIndex: featIdx, function: 0, params: [0, 0, 0]),
              let totalLen = lenResp.params.first,
              totalLen > 0
        else {
            return nil
        }

        var collected: [UInt8] = []
        var offset: UInt8 = 0
        while Int(offset) < Int(totalLen) {
            guard let chunkResp = request(featureIndex: featIdx, function: 1, params: [offset, 0, 0]),
                  !chunkResp.params.isEmpty
            else {
                break
            }
            let remaining = Int(totalLen) - Int(offset)
            let chunk = chunkResp.params.prefix(remaining)
            collected.append(contentsOf: chunk)
            offset = UInt8(min(255, Int(offset) + chunk.count))
        }

        let name = String(bytes: collected, encoding: .utf8)?
            .trimmingCharacters(in: CharacterSet.controlCharacters.union(.whitespacesAndNewlines))
        return (name?.isEmpty == false) ? name : nil
    }

    public func readBattery() -> BatteryStatus? {
        if let idx = featureIndexes[.unifiedBattery] {
            if let resp = request(featureIndex: idx, function: 1, params: []) {
                return BatteryStatus.parse(params: resp.params)
            }
        }
        if let idx = featureIndexes[.batteryStatus] {
            if let resp = request(featureIndex: idx, function: 0, params: []) {
                return BatteryStatus.parse(params: resp.params)
            }
        }
        return nil
    }

    public func readDPI() -> (current: Int, defaultDPI: Int?)? {
        guard let idx = featureIndexes[.adjustableDPI] else { return nil }
        guard let resp = request(featureIndex: idx, function: 2, params: [0x00]),
              resp.params.count >= 3
        else {
            return nil
        }
        let current = Int((UInt16(resp.params[1]) << 8) | UInt16(resp.params[2]))
        let defaultDPI: Int? = resp.params.count >= 5
            ? Int((UInt16(resp.params[3]) << 8) | UInt16(resp.params[4]))
            : nil
        return (current, defaultDPI)
    }

    @discardableResult
    public func setDPI(_ value: Int) throws -> Int {
        guard let idx = featureIndexes[.adjustableDPI] else {
            throw HIDPPClientError.featureUnsupported(.adjustableDPI)
        }
        let clamped = spec?.clampedDPI(value) ?? max(200, min(8000, value))
        let hi = UInt8((clamped >> 8) & 0xFF)
        let lo = UInt8(clamped & 0xFF)
        guard let resp = request(featureIndex: idx, function: 3, params: [0x00, hi, lo]) else {
            throw HIDPPClientError.requestFailed("setSensorDpi(\(clamped)) returned no response")
        }
        if resp.params.count >= 3 {
            return Int((UInt16(resp.params[1]) << 8) | UInt16(resp.params[2]))
        }
        return clamped
    }

    public func readSmartShift() -> SmartShiftState? {
        if let idx = featureIndexes[.smartShiftEnhanced] {
            if let resp = request(featureIndex: idx, function: 1, params: []) {
                return SmartShiftState.parse(params: resp.params, enhanced: true)
            }
        }
        if let idx = featureIndexes[.smartShift] {
            if let resp = request(featureIndex: idx, function: 0, params: []) {
                return SmartShiftState.parse(params: resp.params, enhanced: false)
            }
        }
        return nil
    }

    @discardableResult
    public func setSmartShift(_ state: SmartShiftState) throws -> Bool {
        if let idx = featureIndexes[.smartShiftEnhanced] {
            let params = state.encodeWriteParams(enhanced: true)
            guard request(featureIndex: idx, function: 2, params: params) != nil else {
                throw HIDPPClientError.requestFailed("SmartShiftEnhanced write failed")
            }
            return true
        }
        if let idx = featureIndexes[.smartShift] {
            let params = state.encodeWriteParams(enhanced: false)
            guard request(featureIndex: idx, function: 1, params: params) != nil else {
                throw HIDPPClientError.requestFailed("SmartShift write failed")
            }
            return true
        }
        throw HIDPPClientError.featureUnsupported(.smartShiftEnhanced)
    }

    public func readHiResWheelMode() -> UInt8? {
        guard let idx = featureIndexes[.hiResWheelEnhanced] else { return nil }
        guard let resp = request(featureIndex: idx, function: 1, params: []),
              let mode = resp.params.first
        else {
            return nil
        }
        return mode
    }

    @discardableResult
    public func setNativeWheelInvert(vertical: Bool, horizontal: Bool) -> Bool {
        let hasV = featureIndexes[.hiResWheelEnhanced] != nil
        let hasH = featureIndexes[.thumbWheel] != nil
        guard hasV || hasH else { return false }

        var okV = !vertical
        if let idx = featureIndexes[.hiResWheelEnhanced] {
            if let current = readHiResWheelMode() ?? initialHiResWheelMode {
                let target = HIDPPParsers.updatedHiResWheelMode(current: current, invertVertical: vertical)
                if target == current {
                    okV = true
                } else {
                    okV = request(featureIndex: idx, function: 2, params: [target]) != nil
                }
            }
        }

        var okH = !horizontal
        if let idx = featureIndexes[.thumbWheel] {
            let invertByte: UInt8 = horizontal ? 0x01 : 0x00
            okH = request(featureIndex: idx, function: 2, params: [0x00, invertByte]) != nil
        }

        let success = okV && okH
        if !success {
            if okV, vertical, let idx = featureIndexes[.hiResWheelEnhanced], let current = readHiResWheelMode() ?? initialHiResWheelMode {
                let reverted = HIDPPParsers.updatedHiResWheelMode(current: current, invertVertical: false)
                _ = request(featureIndex: idx, function: 2, params: [reverted])
            }
            if okH, horizontal, let idx = featureIndexes[.thumbWheel] {
                _ = request(featureIndex: idx, function: 2, params: [0x00, 0x00])
            }
        }
        nativeWheelInvertActive = success && (vertical || horizontal)
        return success
    }

    // MARK: - REPROG_CONTROLS_V4 Divert & Events

    public func discoverReprogControls() -> [ReprogControlInfo] {
        guard let idx = featureIndexes[.reprogControlsV4] else { return [] }
        guard let countResp = request(featureIndex: idx, function: 0, params: []),
              let rawCount = countResp.params.first
        else {
            return []
        }
        let count = min(Int(rawCount), 32)
        var controls: [ReprogControlInfo] = []
        var consecutiveFailures = 0

        for i in 0..<count {
            guard let infoResp = request(featureIndex: idx, function: 1, params: [UInt8(i)], timeoutMs: 600) else {
                consecutiveFailures += 1
                if consecutiveFailures >= 3 { break }
                continue
            }
            consecutiveFailures = 0
            if let parsed = ReprogControlInfo.parse(index: i, params: infoResp.params) {
                controls.append(parsed)
            }
        }
        return controls
    }

    public func divertControls(requestRawXY: Bool = true, divertModeShift: Bool = true) -> (gestureCID: UInt16?, rawXY: Bool, extraCIDs: Set<UInt16>) {
        guard let featIdx = featureIndexes[.reprogControlsV4] else {
            return (nil, false, [])
        }

        let presentCIDs = Set(reprogControls.map(\.cid))
        let preferredGesture: [UInt16] = spec?.preferredGestureCIDs ?? [HIDPPControlID.gestureButton.rawValue, HIDPPControlID.virtualGesture.rawValue]
        let gestureCandidates = preferredGesture.filter { presentCIDs.isEmpty || presentCIDs.contains($0) }

        var chosenGesture: UInt16?
        var gotRawXY = false

        for cid in gestureCandidates {
            if requestRawXY {
                if setCIDReporting(featIdx: featIdx, cid: cid, flags: HIDPPDivertFlags.rawXY) {
                    chosenGesture = cid
                    gotRawXY = true
                    break
                }
            }
            if setCIDReporting(featIdx: featIdx, cid: cid, flags: HIDPPDivertFlags.buttonOnly) {
                chosenGesture = cid
                gotRawXY = false
                break
            }
        }

        self.divertedGestureCID = chosenGesture
        self.rawXYEnabled = gotRawXY

        var ackedExtras: Set<UInt16> = []
        var candidateExtras: [UInt16] = []
        if divertModeShift, let msCID = spec?.modeShiftCID {
            candidateExtras.append(msCID)
        } else if divertModeShift && spec == nil {
            candidateExtras.append(HIDPPControlID.modeShift.rawValue)
        }
        if let dpiCID = spec?.dpiSwitchCID {
            candidateExtras.append(dpiCID)
        }

        for extraCID in candidateExtras where extraCID != chosenGesture && (presentCIDs.isEmpty || presentCIDs.contains(extraCID)) {
            if setCIDReporting(featIdx: featIdx, cid: extraCID, flags: HIDPPDivertFlags.buttonOnly) {
                ackedExtras.insert(extraCID)
            }
        }
        self.divertedExtraCIDs = ackedExtras
        return (chosenGesture, gotRawXY, ackedExtras)
    }

    public func undivertAll() {
        guard transport.isOpen, let featIdx = featureIndexes[.reprogControlsV4] else { return }

        for cid in divertedExtraCIDs {
            sendNoWait(featureIndex: featIdx, function: 3, params: [
                UInt8((cid >> 8) & 0xFF),
                UInt8(cid & 0xFF),
                HIDPPDivertFlags.undivertButton,
                0x00,
                0x00,
            ])
        }
        divertedExtraCIDs = []

        if let cid = divertedGestureCID {
            let flags = rawXYEnabled ? HIDPPDivertFlags.undivertRawXY : HIDPPDivertFlags.undivertButton
            sendNoWait(featureIndex: featIdx, function: 3, params: [
                UInt8((cid >> 8) & 0xFF),
                UInt8(cid & 0xFF),
                flags,
                0x00,
                0x00,
            ])
        }
        divertedGestureCID = nil
        rawXYEnabled = false

        if nativeWheelInvertActive {
            _ = setNativeWheelInvert(vertical: false, horizontal: false)
        }
    }

    /// Pump incoming HID++ reports for `timeoutMilliseconds` and dispatch unsolicited events.
    public func pumpOnce(timeoutMilliseconds: Int = 50) {
        guard let raw = transport.read(timeoutMilliseconds: timeoutMilliseconds) else { return }
        handleIncomingReport(raw)
    }

    // MARK: - Low-level HID++ Request/Response

    private func buildProbeResult(for descriptor: HIDDeviceDescriptor, deviceIndex: UInt8) -> HIDPPProbeResult {
        let probedName = queryDeviceName() ?? descriptor.productName
        self.deviceName = probedName
        self.spec = DeviceCatalog.resolve(productID: descriptor.productID, productName: probedName)

        if let idx = findFeature(.adjustableDPI, timeoutMs: 700) {
            featureIndexes[.adjustableDPI] = idx
        }
        if let idx = findFeature(.smartShiftEnhanced, timeoutMs: 700) {
            featureIndexes[.smartShiftEnhanced] = idx
        } else if let idx = findFeature(.smartShift, timeoutMs: 700) {
            featureIndexes[.smartShift] = idx
        }
        if let idx = findFeature(.unifiedBattery, timeoutMs: 700) {
            featureIndexes[.unifiedBattery] = idx
        } else if let idx = findFeature(.batteryStatus, timeoutMs: 700) {
            featureIndexes[.batteryStatus] = idx
        }
        if let idx = findFeature(.hiResWheelEnhanced, timeoutMs: 700) {
            featureIndexes[.hiResWheelEnhanced] = idx
        } else if let idx = findFeature(.hiResWheel, timeoutMs: 700) {
            featureIndexes[.hiResWheel] = idx
        }
        for feature in [HIDPPFeatureID.thumbWheel, .haptic, .forceSensing] {
            if let idx = findFeature(feature, timeoutMs: 700) {
                featureIndexes[feature] = idx
            }
        }

        let controls = discoverReprogControls()
        self.reprogControls = controls

        let battery = readBattery()
        let dpi = readDPI()
        let smartShift = readSmartShift()
        let wheelMode = readHiResWheelMode()
        self.initialHiResWheelMode = wheelMode

        return HIDPPProbeResult(
            descriptor: descriptor,
            deviceIndex: deviceIndex,
            deviceName: probedName,
            spec: spec,
            featureIndexes: featureIndexes,
            battery: battery,
            currentDPI: dpi?.current,
            defaultDPI: dpi?.defaultDPI,
            smartShift: smartShift,
            hiResWheelMode: wheelMode,
            reprogControls: controls
        )
    }

    private func setCIDReporting(featIdx: UInt8, cid: UInt16, flags: UInt8) -> Bool {
        let params: [UInt8] = [
            UInt8((cid >> 8) & 0xFF),
            UInt8(cid & 0xFF),
            flags,
            0x00,
            0x00,
        ]
        return request(featureIndex: featIdx, function: 3, params: params) != nil
    }

    private func sendNoWait(featureIndex: UInt8, function: UInt8, params: [UInt8]) {
        let packet = HIDPPPacket(
            deviceIndex: deviceIndex,
            featureIndex: featureIndex,
            function: function,
            softwareID: HIDPPConstants.softwareID,
            params: params
        )
        try? transport.write(packet.encodeLong())
    }

    public func request(
        featureIndex: UInt8,
        function: UInt8,
        params: [UInt8],
        timeoutMs: Int = 1500
    ) -> HIDPPPacket? {
        let packet = HIDPPPacket(
            deviceIndex: deviceIndex,
            featureIndex: featureIndex,
            function: function,
            softwareID: HIDPPConstants.softwareID,
            params: params
        )
        do {
            try transport.write(packet.encodeLong())
        } catch {
            return nil
        }

        let deadline = Date().addingTimeInterval(Double(timeoutMs) / 1000.0)
        while Date() < deadline {
            let remainingMs = max(10, min(250, Int(deadline.timeIntervalSinceNow * 1000.0)))
            guard let raw = transport.read(timeoutMilliseconds: remainingMs) else {
                continue
            }
            guard let msg = HIDPPPacket.decode(raw) else { continue }

            let deviceMatches = msg.deviceIndex == deviceIndex
                || (deviceIndex == HIDPPConstants.bleDeviceIndex && msg.deviceIndex == 0x00)
            if !deviceMatches {
                handleIncomingPacket(msg)
                continue
            }

            if msg.isHIDPP10Rejection(forFeature: featureIndex, function: function, sw: HIDPPConstants.softwareID) {
                return nil
            }
            if msg.isHIDPP20Error {
                return nil
            }

            let expectedFuncs: Set<UInt8> = [function & 0x0F, (function + 1) & 0x0F]
            if msg.featureIndex == featureIndex
                && msg.softwareID == HIDPPConstants.softwareID
                && expectedFuncs.contains(msg.function)
            {
                return msg
            }

            handleIncomingPacket(msg)
        }
        return nil
    }

    private func handleIncomingReport(_ raw: [UInt8]) {
        guard let msg = HIDPPPacket.decode(raw) else { return }
        handleIncomingPacket(msg)
    }

    private func handleIncomingPacket(_ msg: HIDPPPacket) {
        let deviceMatches = msg.deviceIndex == deviceIndex
            || (deviceIndex == HIDPPConstants.bleDeviceIndex && msg.deviceIndex == 0x00)
        guard deviceMatches else { return }

        // Unsolicited battery broadcast (func == 0, sw != MY_SW)
        if msg.function == 0 && msg.softwareID != HIDPPConstants.softwareID {
            let battIdx = featureIndexes[.unifiedBattery] ?? featureIndexes[.batteryStatus]
            if let battIdx, msg.featureIndex == battIdx, let status = BatteryStatus.parse(params: msg.params) {
                onBatteryUpdate?(status)
                return
            }
        }

        guard let reprogIdx = featureIndexes[.reprogControlsV4], msg.featureIndex == reprogIdx else {
            return
        }

        if msg.function == 0 {
            let cids = HIDPPParsers.parseDivertedCIDs(params: msg.params)
            onDivertedButtons?(cids)
        } else if msg.function == 1, rawXYEnabled, let delta = HIDPPParsers.parseRawXY(params: msg.params) {
            if delta.dx != 0 || delta.dy != 0 {
                onRawXY?(delta.dx, delta.dy)
            }
        }
    }
}
