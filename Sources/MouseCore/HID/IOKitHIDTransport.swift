import CoreFoundation
import Foundation
import IOKit
import IOKit.hid

public struct HIDDeviceDescriptor: Sendable, Equatable, Hashable {
    public let vendorID: UInt16
    public let productID: UInt16
    public let primaryUsagePage: UInt32
    public let primaryUsage: UInt32
    public let transport: String
    public let productName: String
    public let hasVendorHIDPPUsage: Bool

    public var isBluetooth: Bool {
        transport.lowercased().contains("bluetooth")
    }

    public var isBoltReceiver: Bool {
        productID == HIDPPConstants.boltReceiverPID
    }

    public var isReceiver: Bool {
        HIDPPConstants.isReceiverPID(productID) || productName.lowercased().contains("receiver")
    }

    public var summary: String {
        String(
            format: "VID=0x%04X PID=0x%04X UP=0x%04X U=0x%04X vendorHIDPP=%@ transport=%@ product=%@",
            vendorID,
            productID,
            primaryUsagePage,
            primaryUsage,
            hasVendorHIDPPUsage ? "yes" : "no",
            transport.isEmpty ? "-" : transport,
            productName.isEmpty ? "?" : productName
        )
    }
}

public enum HIDTransportError: Error, LocalizedError, Sendable {
    case managerCreationFailed
    case managerOpenFailed(IOReturn)
    case deviceNotFound(String)
    case deviceOpenFailed(IOReturn)
    case notOpen
    case writeFailed(IOReturn)

    public var errorDescription: String? {
        switch self {
        case .managerCreationFailed:
            return "IOHIDManagerCreate failed"
        case let .managerOpenFailed(code):
            return String(format: "IOHIDManagerOpen failed (0x%08X)", UInt32(bitPattern: code))
        case let .deviceNotFound(desc):
            return "Matching IOHIDDevice not found: \(desc)"
        case let .deviceOpenFailed(code):
            return String(format: "IOHIDDeviceOpen failed (0x%08X)", UInt32(bitPattern: code))
        case .notOpen:
            return "HID device is not open"
        case let .writeFailed(code):
            return String(format: "IOHIDDeviceSetReport failed (0x%08X)", UInt32(bitPattern: code))
        }
    }
}

public protocol HIDTransportProtocol: AnyObject {
    var isOpen: Bool { get }
    func open(descriptor: HIDDeviceDescriptor) throws
    func close()
    func write(_ report: [UInt8]) throws
    func read(timeoutMilliseconds: Int) -> [UInt8]?
}

private final class ReportQueueBox {
    private let lock = NSLock()
    private var reports: [[UInt8]] = []
    private let maxBufferedReports = 256

    func push(_ data: [UInt8]) {
        lock.lock()
        if reports.count >= maxBufferedReports {
            reports.removeFirst()
        }
        reports.append(data)
        lock.unlock()
    }

    func pop() -> [UInt8]? {
        lock.lock()
        defer { lock.unlock() }
        return reports.isEmpty ? nil : reports.removeFirst()
    }

    func clear() {
        lock.lock()
        reports.removeAll(keepingCapacity: false)
        lock.unlock()
    }
}

private func iokitInputReportCallback(
    context: UnsafeMutableRawPointer?,
    result: IOReturn,
    sender: UnsafeMutableRawPointer?,
    type: IOHIDReportType,
    reportID: UInt32,
    report: UnsafeMutablePointer<UInt8>,
    reportLength: CFIndex
) {
    guard result == kIOReturnSuccess, reportLength > 0, let context else { return }
    let box = Unmanaged<ReportQueueBox>.fromOpaque(context).takeUnretainedValue()
    let buffer = UnsafeBufferPointer(start: report, count: reportLength)
    box.push(Array(buffer))
}

/// Native macOS IOKit HID transport with deterministic resource cleanup.
/// Never leaks IOHIDManager / Mach ports or autoreleased CoreFoundation objects.
public final class IOKitHIDTransport: HIDTransportProtocol {
    private var manager: IOHIDManager?
    private var device: IOHIDDevice?
    private var scheduledRunLoop: CFRunLoop?
    private var reportBuffer: UnsafeMutablePointer<UInt8>?
    private let reportBufferSize = 64
    private let reportQueue = ReportQueueBox()
    private var callbackContext: Unmanaged<ReportQueueBox>?
    private let writeLock = NSLock()

    public init() {}

    deinit {
        close()
    }

    public var isOpen: Bool {
        device != nil
    }

    public static func enumerateLogitechDevices() -> [HIDDeviceDescriptor] {
        autoreleasepool {
            let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
            let matching: [String: Any] = [
                kIOHIDVendorIDKey as String: Int(HIDPPConstants.logitechVendorID),
            ]
            IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)
            let openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            defer {
                IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            }
            guard openResult == kIOReturnSuccess else {
                return []
            }
            guard let deviceSet = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> else {
                return []
            }

            var seen = Set<HIDDeviceDescriptor>()
            var results: [HIDDeviceDescriptor] = []

            for dev in deviceSet {
                let descriptor = makeDescriptor(from: dev)
                guard descriptor.productID != 0 else { continue }
                if seen.insert(descriptor).inserted {
                    results.append(descriptor)
                }
            }

            // Prioritize vendor-HID++ capable non-receiver devices (e.g. BLE mice) first.
            return results.sorted { lhs, rhs in
                if lhs.hasVendorHIDPPUsage != rhs.hasVendorHIDPPUsage {
                    return lhs.hasVendorHIDPPUsage && !rhs.hasVendorHIDPPUsage
                }
                if lhs.isReceiver != rhs.isReceiver {
                    return !lhs.isReceiver && rhs.isReceiver
                }
                if lhs.primaryUsagePage != rhs.primaryUsagePage {
                    return lhs.primaryUsagePage > rhs.primaryUsagePage
                }
                return lhs.productName < rhs.productName
            }
        }
    }

    public func open(descriptor: HIDDeviceDescriptor) throws {
        close()

        let createdManager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        var matching: [String: Any] = [
            kIOHIDVendorIDKey as String: Int(descriptor.vendorID),
            kIOHIDProductIDKey as String: Int(descriptor.productID),
        ]
        if !descriptor.transport.isEmpty {
            matching[kIOHIDTransportKey as String] = descriptor.transport
        }
        if !descriptor.isBluetooth, descriptor.primaryUsagePage > 0 {
            matching[kIOHIDPrimaryUsagePageKey as String] = Int(descriptor.primaryUsagePage)
            if descriptor.primaryUsage > 0 {
                matching[kIOHIDPrimaryUsageKey as String] = Int(descriptor.primaryUsage)
            }
        }

        IOHIDManagerSetDeviceMatching(createdManager, matching as CFDictionary)
        let managerRes = IOHIDManagerOpen(createdManager, IOOptionBits(kIOHIDOptionsTypeNone))
        guard managerRes == kIOReturnSuccess else {
            IOHIDManagerClose(createdManager, IOOptionBits(kIOHIDOptionsTypeNone))
            throw HIDTransportError.managerOpenFailed(managerRes)
        }
        self.manager = createdManager

        do {
            guard let deviceSet = IOHIDManagerCopyDevices(createdManager) as? Set<IOHIDDevice>,
                  !deviceSet.isEmpty
            else {
                throw HIDTransportError.deviceNotFound(descriptor.summary)
            }

            let chosen = Self.selectBestDevice(from: deviceSet, target: descriptor)
            let devRes = IOHIDDeviceOpen(chosen, IOOptionBits(kIOHIDOptionsTypeNone))
            guard devRes == kIOReturnSuccess else {
                throw HIDTransportError.deviceOpenFailed(devRes)
            }
            self.device = chosen

            let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: reportBufferSize)
            buffer.initialize(repeating: 0, count: reportBufferSize)
            self.reportBuffer = buffer

            let runLoop = CFRunLoopGetCurrent()!
            self.scheduledRunLoop = runLoop

            let retainedContext = Unmanaged.passRetained(reportQueue)
            self.callbackContext = retainedContext

            IOHIDDeviceScheduleWithRunLoop(chosen, runLoop, CFRunLoopMode.defaultMode.rawValue)
            IOHIDDeviceRegisterInputReportCallback(
                chosen,
                buffer,
                reportBufferSize,
                iokitInputReportCallback,
                retainedContext.toOpaque()
            )
        } catch {
            close()
            throw error
        }
    }

    public func close() {
        if let device {
            if let runLoop = scheduledRunLoop {
                IOHIDDeviceRegisterInputReportCallback(
                    device,
                    reportBuffer ?? UnsafeMutablePointer<UInt8>.allocate(capacity: 1),
                    0,
                    nil,
                    nil
                )
                IOHIDDeviceUnscheduleFromRunLoop(device, runLoop, CFRunLoopMode.defaultMode.rawValue)
            }
            IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone))
            self.device = nil
        }

        if let manager {
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            self.manager = nil
        }

        if let context = callbackContext {
            context.release()
            self.callbackContext = nil
        }

        if let buffer = reportBuffer {
            buffer.deallocate()
            self.reportBuffer = nil
        }

        scheduledRunLoop = nil
        reportQueue.clear()
    }

    public func write(_ report: [UInt8]) throws {
        writeLock.lock()
        defer { writeLock.unlock() }

        guard let device, !report.isEmpty else {
            throw HIDTransportError.notOpen
        }

        let reportID = CFIndex(report[0])
        let res: IOReturn = report.withUnsafeBufferPointer { ptr in
            guard let base = ptr.baseAddress else { return kIOReturnBadArgument }
            return IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, reportID, base, report.count)
        }
        guard res == kIOReturnSuccess else {
            throw HIDTransportError.writeFailed(res)
        }
    }

    public func read(timeoutMilliseconds: Int) -> [UInt8]? {
        if let queued = reportQueue.pop() {
            return queued
        }

        let deadline: Date? = timeoutMilliseconds > 0
            ? Date().addingTimeInterval(Double(timeoutMilliseconds) / 1000.0)
            : nil

        while true {
            let sliceSeconds: CFTimeInterval
            if let deadline {
                let remaining = deadline.timeIntervalSinceNow
                if remaining <= 0 {
                    return nil
                }
                sliceSeconds = min(remaining, 0.05)
            } else {
                sliceSeconds = 0.02
            }

            autoreleasepool {
                _ = CFRunLoopRunInMode(CFRunLoopMode.defaultMode, sliceSeconds, true)
            }

            if let queued = reportQueue.pop() {
                return queued
            }

            if deadline == nil {
                return nil
            }
        }
    }

    // MARK: - Property Helpers

    private static func selectBestDevice(from devices: Set<IOHIDDevice>, target: HIDDeviceDescriptor) -> IOHIDDevice {
        // Prefer exact match including vendor HID++ usage pair and primary usage.
        let scored = devices.map { dev -> (IOHIDDevice, Int) in
            let desc = makeDescriptor(from: dev)
            var score = 0
            if desc.hasVendorHIDPPUsage { score += 100 }
            if desc.primaryUsagePage == target.primaryUsagePage { score += 20 }
            if desc.primaryUsage == target.primaryUsage { score += 20 }
            if desc.primaryUsagePage >= 0xFF00 { score += 50 }
            if desc.primaryUsagePage == 1 && desc.primaryUsage == 2 { score += 10 }
            return (dev, score)
        }
        return scored.max(by: { $0.1 < $1.1 })!.0
    }

    private static func makeDescriptor(from device: IOHIDDevice) -> HIDDeviceDescriptor {
        let vid = UInt16(clamping: intProperty(device, key: kIOHIDVendorIDKey))
        let pid = UInt16(clamping: intProperty(device, key: kIOHIDProductIDKey))
        let up = UInt32(clamping: intProperty(device, key: kIOHIDPrimaryUsagePageKey))
        let u = UInt32(clamping: intProperty(device, key: kIOHIDPrimaryUsageKey))
        let transport = stringProperty(device, key: kIOHIDTransportKey)
        let product = stringProperty(device, key: kIOHIDProductKey)
        let hasVendor = hasVendorHIDPPUsage(device: device, primaryUsagePage: up)

        return HIDDeviceDescriptor(
            vendorID: vid,
            productID: pid,
            primaryUsagePage: up,
            primaryUsage: u,
            transport: transport,
            productName: product,
            hasVendorHIDPPUsage: hasVendor
        )
    }

    private static func hasVendorHIDPPUsage(device: IOHIDDevice, primaryUsagePage: UInt32) -> Bool {
        if primaryUsagePage >= 0xFF00 {
            return true
        }
        guard let rawPairs = IOHIDDeviceGetProperty(device, kIOHIDDeviceUsagePairsKey as CFString) as? [[String: Any]] else {
            return false
        }
        for pair in rawPairs {
            if let page = pair[kIOHIDDeviceUsagePageKey as String] as? Int, page >= 0xFF00 {
                return true
            }
        }
        return false
    }

    private static func intProperty(_ device: IOHIDDevice, key: String) -> Int {
        guard let value = IOHIDDeviceGetProperty(device, key as CFString) else {
            return 0
        }
        if let number = value as? NSNumber {
            return number.intValue
        }
        return 0
    }

    private static func stringProperty(_ device: IOHIDDevice, key: String) -> String {
        (IOHIDDeviceGetProperty(device, key as CFString) as? String) ?? ""
    }
}
