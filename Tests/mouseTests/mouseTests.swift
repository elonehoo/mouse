import Foundation
import Testing
@testable import MouseCore

final class MockHIDTransport: HIDTransportProtocol {
    var isOpen: Bool = false
    var writtenReports: [[UInt8]] = []
    var responseHandler: (([UInt8]) -> [[UInt8]])?
    private var incomingQueue: [[UInt8]] = []

    func open(descriptor: HIDDeviceDescriptor) throws {
        isOpen = true
    }

    func close() {
        isOpen = false
        incomingQueue.removeAll()
    }

    func write(_ report: [UInt8]) throws {
        guard isOpen else { throw HIDTransportError.notOpen }
        writtenReports.append(report)
        if let handler = responseHandler {
            incomingQueue.append(contentsOf: handler(report))
        }
    }

    func read(timeoutMilliseconds: Int) -> [UInt8]? {
        guard !incomingQueue.isEmpty else { return nil }
        return incomingQueue.removeFirst()
    }
}

@Suite("HID++ 2.0 Protocol")
struct HIDPPProtocolTests {
    @Test func encodeAndDecodeLongPacket() {
        let packet = HIDPPPacket(
            deviceIndex: 0xFF,
            featureIndex: 0x05,
            function: 0x03,
            softwareID: HIDPPConstants.softwareID,
            params: [0x00, 0xC3, 0x33]
        )
        let encoded = packet.encodeLong()
        #expect(encoded.count == 20)
        #expect(encoded[0] == 0x11)
        #expect(encoded[1] == 0xFF)
        #expect(encoded[2] == 0x05)
        #expect(encoded[3] == 0x3A)
        #expect(encoded[4] == 0x00)
        #expect(encoded[5] == 0xC3)
        #expect(encoded[6] == 0x33)

        let decoded = HIDPPPacket.decode(encoded)
        #expect(decoded?.deviceIndex == 0xFF)
        #expect(decoded?.featureIndex == 0x05)
        #expect(decoded?.function == 0x03)
        #expect(decoded?.softwareID == HIDPPConstants.softwareID)
        #expect(decoded?.params.prefix(3) == [0x00, 0xC3, 0x33])

        // Standard BLE mouse HID report (Report ID 0x02) must NOT be decoded as HID++.
        let standardMouseReport: [UInt8] = [0x02, 0x08, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00]
        #expect(HIDPPPacket.decode(standardMouseReport) == nil)
    }

    @Test func parseBatteryAndSmartShift() {
        let batt = BatteryStatus.parse(params: [85, 0x00, 0x01])
        #expect(batt?.percentage == 85)
        #expect(batt?.isCharging == true)

        let discharging = BatteryStatus.parse(params: [40, 0x00, 0x00])
        #expect(discharging?.percentage == 40)
        #expect(discharging?.isCharging == false)

        let ss = SmartShiftState.parse(params: [0x02, 30, 65], enhanced: true)
        #expect(ss.mode == .ratchet)
        #expect(ss.autoDisengageEnabled == true)
        #expect(ss.threshold == 30)
        #expect(ss.scrollForce == 65)
        #expect(ss.encodeWriteParams(enhanced: true) == [0x02, 30, 65])

        let fixedRatchet = SmartShiftState(mode: .ratchet, autoDisengageEnabled: false, threshold: 25, scrollForce: 50)
        #expect(fixedRatchet.encodeWriteParams(enhanced: true) == [0x02, 0xFF, 50])
    }

    @Test func parseDivertedCIDsAndRawXY() {
        let cids = HIDPPParsers.parseDivertedCIDs(params: [0x00, 0xC3, 0x00, 0xC4, 0x00, 0x00, 0x00, 0x52])
        #expect(cids == [0x00C3, 0x00C4])

        // -10 in big-endian Int16 is 0xFFF6; +25 is 0x0019
        let delta = HIDPPParsers.parseRawXY(params: [0xFF, 0xF6, 0x00, 0x19])
        #expect(delta?.dx == -10)
        #expect(delta?.dy == 25)
    }

    @Test func hiResWheelModePreservesResolutionBit() {
        // bit1=hi-res (0x02), bit0=divert (0x01) -> clear bit0, preserve bit1, set bit2
        #expect(HIDPPParsers.updatedHiResWheelMode(current: 0x03, invertVertical: true) == 0x06)
        #expect(HIDPPParsers.updatedHiResWheelMode(current: 0x06, invertVertical: false) == 0x02)
    }

    @Test func mockClientConnectsAndUndiverts() throws {
        let transport = MockHIDTransport()
        transport.responseHandler = { req in
            let dev = req[1]
            let feat = req[2]
            let fn = (req[3] >> 4) & 0x0F
            let sw = req[3] & 0x0F

            func reply(params: [UInt8]) -> [UInt8] {
                HIDPPPacket(deviceIndex: dev, featureIndex: feat, function: fn, softwareID: sw, params: params).encodeLong()
            }

            if feat == 0x00 && fn == 0 {
                let target = (UInt16(req[4]) << 8) | UInt16(req[5])
                switch target {
                case HIDPPFeatureID.reprogControlsV4.rawValue: return [reply(params: [0x08])]
                case HIDPPFeatureID.deviceName.rawValue: return [reply(params: [0x02])]
                case HIDPPFeatureID.adjustableDPI.rawValue: return [reply(params: [0x0A])]
                case HIDPPFeatureID.unifiedBattery.rawValue: return [reply(params: [0x06])]
                case HIDPPFeatureID.smartShiftEnhanced.rawValue: return [reply(params: [0x09])]
                default: return [reply(params: [0x00])]
                }
            }
            if feat == 0x02 {
                let name = Array("MX Master 3S".utf8)
                return fn == 0 ? [reply(params: [UInt8(name.count)])] : [reply(params: name)]
            }
            if feat == 0x08 {
                if fn == 0 { return [reply(params: [1])] }
                if fn == 1 { return [reply(params: [0x00, 0xC3, 0x00, 0xA9, 0x30, 0x00, 0x01, 0x01, 0x01])] }
                if fn == 3 { return [reply(params: [req[4], req[5], req[6]])] }
            }
            if feat == 0x06 && fn == 1 { return [reply(params: [92, 0, 0])] }
            if feat == 0x0A && fn == 2 { return [reply(params: [0, 0x04, 0xB0, 0x03, 0xE8])] } // 1200 / 1000
            if feat == 0x09 && fn == 1 { return [reply(params: [0x02, 25, 50])] }
            return []
        }

        let client = HIDPPClient(transport: transport)
        let desc = HIDDeviceDescriptor(
            vendorID: 0x046D,
            productID: 0xB034,
            primaryUsagePage: 1,
            primaryUsage: 2,
            transport: "Bluetooth Low Energy",
            productName: "MX Master 3S M",
            hasVendorHIDPPUsage: true
        )

        let probe = try client.connect(descriptors: [desc])
        #expect(probe.deviceName == "MX Master 3S")
        #expect(probe.spec?.key == "mx_master_3s")
        #expect(probe.battery?.percentage == 92)
        #expect(probe.currentDPI == 1200)
        #expect(probe.smartShift?.autoDisengageEnabled == true)

        let divert = client.divertControls(requestRawXY: true, divertModeShift: false)
        #expect(divert.gestureCID == 0x00C3)
        #expect(divert.rawXY == true)

        client.disconnect()
        #expect(client.isConnected == false)
    }
}

@Suite("Gesture Recognizer & Config")
struct GestureAndConfigTests {
    @Test func clickWithoutMovementReturnsClick() {
        nonisolated(unsafe) var swipes: [SwipeDirection] = []
        let recognizer = GestureRecognizer { dir in swipes.append(dir) }
        recognizer.begin()
        let wasClick = recognizer.end()
        #expect(wasClick == true)
        #expect(swipes.isEmpty)
    }

    @Test func fastRightSwipeTriggersRight() {
        nonisolated(unsafe) var swipes: [SwipeDirection] = []
        let recognizer = GestureRecognizer(config: GestureConfig(enabled: true, threshold: 40)) { dir in
            swipes.append(dir)
        }
        recognizer.begin()
        for i in 0..<6 {
            recognizer.sample(dx: 12, dy: 0, source: .hidRawXY, now: 1.0 + Double(i) * 0.01)
        }
        let wasClick = recognizer.end()
        #expect(wasClick == false)
        #expect(swipes == [.right])
    }

    @Test func deviceCatalogAndProfileResolution() throws {
        let spec = DeviceCatalog.resolve(productID: 0xB034, productName: "MX Master 3S M")
        #expect(spec?.key == "mx_master_3s")
        #expect(spec?.clampedDPI(9999) == 8000)
        #expect(spec?.clampedDPI(1230) == 1250)

        var cfg = MouseConfig()
        cfg.profiles.append(MouseProfile(
            id: "chrome",
            name: "Google Chrome",
            apps: ["com.google.chrome"],
            mappings: [MouseButtonKey.hScrollLeft.rawValue: .prevTab]
        ))

        let resolved = cfg.resolvedProfile(forAppIdentities: ["com.google.chrome", "google chrome"])
        #expect(resolved.id == "chrome")
        #expect(resolved.action(for: .hScrollLeft) == .prevTab)

        let fallback = cfg.resolvedProfile(forAppIdentities: ["com.apple.finder"])
        #expect(fallback.id == "default")

        let combo = KeyCombo.parse("Cmd+Shift+P")
        #expect(combo?.keyCode == 0x23)
        #expect(combo?.modifiers == [.maskCommand, .maskShift])

        // Backward-compatible decoding when `language` key is omitted
        let legacyJSON = #"{"version":1}"#.data(using: .utf8)!
        let decodedLegacy = try JSONDecoder().decode(MouseConfig.self, from: legacyJSON)
        #expect(decodedLegacy.language == .system)
    }

    @Test func multiModelDeviceCatalogAndG502Fallback() throws {
        #expect(DeviceCatalog.allSpecs.count == 17)

        let m720 = DeviceCatalog.resolve(productID: 0xB015, productName: "M720 Triathlon")
        #expect(m720?.key == "m720_triathlon")
        #expect(m720?.preferredGestureCIDs.first == 0x00D0)
        #expect(m720?.dpiMin == 1000 && m720?.dpiMax == 1000)

        let vertical = DeviceCatalog.resolve(productID: 0xB020, productName: "MX Vertical")
        #expect(vertical?.dpiSwitchCID == 0x00FD)
        #expect(vertical?.supportedSlots.contains(.dpiSwitch) == true)

        let m590 = DeviceCatalog.resolve(productID: 0xC52B, productName: "M585/M590 Multi-Device Mouse")
        #expect(m590?.key == "m585_m590")
        #expect(HIDPPConstants.isReceiverPID(0xC52B) == true)

        // G502 connects via ADJUSTABLE_DPI even when REPROG_CONTROLS_V4 is unsupported
        let transport = MockHIDTransport()
        transport.responseHandler = { req in
            let dev = req[1]
            let feat = req[2]
            let fn = (req[3] >> 4) & 0x0F
            let sw = req[3] & 0x0F
            func reply(params: [UInt8]) -> [UInt8] {
                HIDPPPacket(deviceIndex: dev, featureIndex: feat, function: fn, softwareID: sw, params: params).encodeLong()
            }
            if feat == 0x00 && fn == 0 {
                let target = (UInt16(req[4]) << 8) | UInt16(req[5])
                if target == HIDPPFeatureID.adjustableDPI.rawValue { return [reply(params: [0x0A])] }
                return [reply(params: [0x00])]
            }
            if feat == 0x0A && fn == 2 { return [reply(params: [0, 0x06, 0x40, 0x03, 0xE8])] } // 1600 DPI
            return []
        }

        let client = HIDPPClient(transport: transport)
        let g502Desc = HIDDeviceDescriptor(
            vendorID: 0x046D,
            productID: 0xC08B,
            primaryUsagePage: 0xFF00,
            primaryUsage: 1,
            transport: "USB",
            productName: "G502 HERO Gaming Mouse",
            hasVendorHIDPPUsage: true
        )
        let probe = try client.connect(descriptors: [g502Desc])
        #expect(probe.spec?.key == "g502_hero")
        #expect(probe.spec?.dpiMax == 25600)
        #expect(probe.currentDPI == 1600)
    }
}
