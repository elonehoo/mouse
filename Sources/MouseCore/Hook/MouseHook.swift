import CoreFoundation
import CoreGraphics
import Foundation

public enum MouseButtonEvent: Hashable, Sendable {
    case middleDown
    case middleUp
    case backDown
    case backUp
    case forwardDown
    case forwardUp
    case hScrollLeft
    case hScrollRight
}

public struct MouseHookSettings: Sendable, Equatable {
    public var invertVerticalScroll: Bool
    public var invertHorizontalScroll: Bool
    public var ignoreTrackpad: Bool
    public var shiftWheelHorizontalScroll: Bool
    public var nativeWheelInvertActive: Bool

    public init(
        invertVerticalScroll: Bool = false,
        invertHorizontalScroll: Bool = false,
        ignoreTrackpad: Bool = true,
        shiftWheelHorizontalScroll: Bool = true,
        nativeWheelInvertActive: Bool = false
    ) {
        self.invertVerticalScroll = invertVerticalScroll
        self.invertHorizontalScroll = invertHorizontalScroll
        self.ignoreTrackpad = ignoreTrackpad
        self.shiftWheelHorizontalScroll = shiftWheelHorizontalScroll
        self.nativeWheelInvertActive = nativeWheelInvertActive
    }
}

public enum MouseHookError: Error, LocalizedError, Sendable {
    case tapCreationFailed

    public var errorDescription: String? {
        switch self {
        case .tapCreationFailed:
            return "Failed to create CGEventTap. Grant Accessibility permission in System Settings -> Privacy & Security -> Accessibility."
        }
    }
}

private func mouseHookTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let hook = Unmanaged<MouseHook>.fromOpaque(userInfo).takeUnretainedValue()
    return hook.handleEvent(proxy: proxy, type: type, event: event)
}

/// Native macOS CGEventTap mouse hook.
/// Runs event interception without PyObjC bridging or event retention leaks.
public final class MouseHook: @unchecked Sendable {
    private let stateLock = NSLock()
    private let dispatchQueue = DispatchQueue(label: "com.elonehoo.mouse.hook-dispatch", qos: .userInteractive)

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var tapRunLoop: CFRunLoop?
    private var selfContext: Unmanaged<MouseHook>?

    private var blockedEvents: Set<MouseButtonEvent> = []
    private var settings = MouseHookSettings()
    private var deviceConnected: Bool = true
    private var gestureActive: Bool = false
    private var gestureSwallowMotion: Bool = false
    private var lastHScrollActionTime: TimeInterval = 0
    private let hScrollCooldownSeconds: TimeInterval = 0.25

    public var onButtonEvent: (@Sendable (MouseButtonEvent) -> Void)?
    public var onGestureMotion: (@Sendable (Double, Double) -> Void)?
    public var onLog: (@Sendable (String) -> Void)?

    public init() {}

    deinit {
        stop()
    }

    public var isRunning: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return tap != nil
    }

    public func updateSettings(_ newSettings: MouseHookSettings) {
        stateLock.lock()
        settings = newSettings
        stateLock.unlock()
    }

    public func updateBlockedEvents(_ events: Set<MouseButtonEvent>) {
        stateLock.lock()
        blockedEvents = events
        stateLock.unlock()
    }

    public func setDeviceConnected(_ connected: Bool) {
        stateLock.lock()
        deviceConnected = connected
        stateLock.unlock()
    }

    public func setGestureActive(_ active: Bool, swallowMotion: Bool) {
        stateLock.lock()
        gestureActive = active
        gestureSwallowMotion = swallowMotion
        stateLock.unlock()
    }

    /// Starts the CGEventTap on the current thread's RunLoop (typically main run loop).
    public func start(on runLoop: CFRunLoop = CFRunLoopGetMain()) throws {
        stateLock.lock()
        if tap != nil {
            stateLock.unlock()
            return
        }
        stateLock.unlock()

        let mask: CGEventMask =
            (1 << CGEventType.mouseMoved.rawValue)
            | (1 << CGEventType.otherMouseDown.rawValue)
            | (1 << CGEventType.otherMouseUp.rawValue)
            | (1 << CGEventType.otherMouseDragged.rawValue)
            | (1 << CGEventType.scrollWheel.rawValue)

        let context = Unmanaged.passRetained(self)
        guard let machPort = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: mouseHookTapCallback,
            userInfo: context.toOpaque()
        ) else {
            context.release()
            throw MouseHookError.tapCreationFailed
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, machPort, 0)
        CFRunLoopAddSource(runLoop, source, .commonModes)
        CGEvent.tapEnable(tap: machPort, enable: true)

        stateLock.lock()
        self.tap = machPort
        self.runLoopSource = source
        self.tapRunLoop = runLoop
        self.selfContext = context
        stateLock.unlock()
    }

    public func reEnableIfNeeded() {
        stateLock.lock()
        let machPort = tap
        stateLock.unlock()

        guard let machPort else { return }
        CGEvent.tapEnable(tap: machPort, enable: true)
    }

    public func stop() {
        stateLock.lock()
        let machPort = tap
        let source = runLoopSource
        let runLoop = tapRunLoop
        let context = selfContext
        tap = nil
        runLoopSource = nil
        tapRunLoop = nil
        selfContext = nil
        stateLock.unlock()

        if let machPort {
            CGEvent.tapEnable(tap: machPort, enable: false)
            if let source, let runLoop {
                CFRunLoopRemoveSource(runLoop, source, .commonModes)
            }
            CFMachPortInvalidate(machPort)
        }
        context?.release()
    }

    // MARK: - Event Tap Handler

    fileprivate func handleEvent(
        proxy: CGEventTapProxy,
        type: CGEventType,
        event: CGEvent
    ) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            reEnableIfNeeded()
            onLog?("[MouseHook] CGEventTap disabled by system, re-enabled")
            return Unmanaged.passUnretained(event)
        }

        let marker = event.getIntegerValueField(.eventSourceUserData)
        if marker == MouseEventMarker.injected {
            return Unmanaged.passUnretained(event)
        }

        stateLock.lock()
        let connected = deviceConnected
        let currentSettings = settings
        let blocked = blockedEvents
        let isGestureHeld = gestureActive
        let shouldSwallowGestureMotion = gestureSwallowMotion
        stateLock.unlock()

        // Complete pass-through when no Logitech mouse is connected (e.g. KVM switched away).
        if !connected {
            return Unmanaged.passUnretained(event)
        }

        if isGestureHeld && (type == .mouseMoved || type == .otherMouseDragged) {
            if shouldSwallowGestureMotion {
                let dx = Double(event.getIntegerValueField(.mouseEventDeltaX))
                let dy = Double(event.getIntegerValueField(.mouseEventDeltaY))
                if dx != 0 || dy != 0, let motionHandler = onGestureMotion {
                    dispatchQueue.async {
                        motionHandler(dx, dy)
                    }
                }
                return nil
            }
            return Unmanaged.passUnretained(event)
        }

        switch type {
        case .otherMouseDown:
            let buttonNum = event.getIntegerValueField(.mouseEventButtonNumber)
            if let buttonEvent = mapButtonDown(buttonNum) {
                emit(buttonEvent)
                if blocked.contains(buttonEvent) {
                    return nil
                }
            }
            return Unmanaged.passUnretained(event)

        case .otherMouseUp:
            let buttonNum = event.getIntegerValueField(.mouseEventButtonNumber)
            if let buttonEvent = mapButtonUp(buttonNum) {
                emit(buttonEvent)
                if blocked.contains(buttonEvent) {
                    return nil
                }
            }
            return Unmanaged.passUnretained(event)

        case .scrollWheel:
            return handleScrollWheel(event: event, settings: currentSettings, blocked: blocked)

        default:
            return Unmanaged.passUnretained(event)
        }
    }

    private func mapButtonDown(_ number: Int64) -> MouseButtonEvent? {
        switch number {
        case 2: .middleDown
        case 3: .backDown
        case 4: .forwardDown
        default: nil
        }
    }

    private func mapButtonUp(_ number: Int64) -> MouseButtonEvent? {
        switch number {
        case 2: .middleUp
        case 3: .backUp
        case 4: .forwardUp
        default: nil
        }
    }

    private func handleScrollWheel(
        event: CGEvent,
        settings: MouseHookSettings,
        blocked: Set<MouseButtonEvent>
    ) -> Unmanaged<CGEvent>? {
        let marker = event.getIntegerValueField(.eventSourceUserData)
        if marker == MouseEventMarker.scrollInvert || marker == MouseEventMarker.shiftWheelHScroll {
            return Unmanaged.passUnretained(event)
        }

        // Ignore trackpad / Magic Mouse continuous gesture scroll phases.
        if settings.ignoreTrackpad {
            let scrollPhase = event.getIntegerValueField(.scrollWheelEventScrollPhase)
            let momentumPhase = event.getIntegerValueField(.scrollWheelEventMomentumPhase)
            if scrollPhase != 0 || momentumPhase != 0 {
                return Unmanaged.passUnretained(event)
            }
        }

        let hFixed = event.getIntegerValueField(.scrollWheelEventFixedPtDeltaAxis2)
        let hDelta = Double(hFixed) / 65536.0

        // Shift + vertical wheel -> horizontal scroll.
        if hFixed == 0 && settings.shiftWheelHorizontalScroll && event.flags.contains(.maskShift) {
            let vFixed = event.getIntegerValueField(.scrollWheelEventFixedPtDeltaAxis1)
            if vFixed != 0 && postShiftHorizontalScroll(from: event, invertHorizontal: settings.invertHorizontalScroll) {
                return nil
            }
        }

        if hDelta != 0 {
            let hEvent: MouseButtonEvent = hDelta > 0 ? .hScrollRight : .hScrollLeft
            if blocked.contains(hEvent) {
                let now = ProcessInfo.processInfo.systemUptime
                stateLock.lock()
                let canFire = (now - lastHScrollActionTime) >= hScrollCooldownSeconds
                if canFire {
                    lastHScrollActionTime = now
                }
                stateLock.unlock()
                if canFire {
                    emit(hEvent)
                }
                return nil
            }
        }

        if (settings.invertVerticalScroll || settings.invertHorizontalScroll) && !settings.nativeWheelInvertActive {
            if postInvertedScroll(from: event, invertV: settings.invertVerticalScroll, invertH: settings.invertHorizontalScroll) {
                return nil
            }
        }

        return Unmanaged.passUnretained(event)
    }

    private func postShiftHorizontalScroll(from source: CGEvent, invertHorizontal: Bool) -> Bool {
        let sign: Int64 = invertHorizontal ? -1 : 1
        let vLine = sign * source.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        let vFixed = sign * source.getIntegerValueField(.scrollWheelEventFixedPtDeltaAxis1)
        let vPoint = sign * source.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
        let isContinuous = source.getIntegerValueField(.scrollWheelEventIsContinuous) != 0

        let unit: CGScrollEventUnit = isContinuous ? .pixel : .line
        let primaryDelta = Int32(clamping: isContinuous ? vPoint : vLine)

        guard let translated = CGEvent(
            scrollWheelEvent2Source: nil,
            units: unit,
            wheelCount: 2,
            wheel1: 0,
            wheel2: primaryDelta,
            wheel3: 0
        ) else {
            return false
        }

        var flags = source.flags
        flags.remove(.maskShift)
        translated.flags = flags
        translated.setIntegerValueField(.eventSourceUserData, value: MouseEventMarker.shiftWheelHScroll)
        translated.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: vLine)
        translated.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis2, value: vFixed)
        translated.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: vPoint)
        translated.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: 0)
        translated.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis1, value: 0)
        translated.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: 0)
        translated.post(tap: .cghidEventTap)
        return true
    }

    private func postInvertedScroll(from source: CGEvent, invertV: Bool, invertH: Bool) -> Bool {
        let vSign: Int64 = invertV ? -1 : 1
        let hSign: Int64 = invertH ? -1 : 1

        let vPoint = vSign * source.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
        let hPoint = hSign * source.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)

        guard let inverted = CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 2,
            wheel1: Int32(clamping: vPoint),
            wheel2: Int32(clamping: hPoint),
            wheel3: 0
        ) else {
            return false
        }

        inverted.flags = source.flags
        inverted.setIntegerValueField(.eventSourceUserData, value: MouseEventMarker.scrollInvert)

        inverted.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: vSign * source.getIntegerValueField(.scrollWheelEventDeltaAxis1))
        inverted.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis1, value: vSign * source.getIntegerValueField(.scrollWheelEventFixedPtDeltaAxis1))
        inverted.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: vPoint)

        inverted.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: hSign * source.getIntegerValueField(.scrollWheelEventDeltaAxis2))
        inverted.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis2, value: hSign * source.getIntegerValueField(.scrollWheelEventFixedPtDeltaAxis2))
        inverted.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: hPoint)

        inverted.post(tap: .cghidEventTap)
        return true
    }

    private func emit(_ event: MouseButtonEvent) {
        guard let callback = onButtonEvent else { return }
        dispatchQueue.async {
            callback(event)
        }
    }
}
