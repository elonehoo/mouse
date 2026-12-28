import AppKit
import Foundation

public struct MouseEngineStatus: Sendable {
    public let connected: Bool
    public let hookActive: Bool
    public let deviceName: String
    public let deviceFamily: LogiDeviceFamily
    public let supportedSlots: [LogicalControlSlot]
    public let productID: UInt16?
    public let transport: String
    public let deviceIndex: UInt8?
    public let dpiMin: Int
    public let dpiMax: Int
    public let supportsAdjustableDPI: Bool
    public let supportsSmartShift: Bool
    public let supportsScrollForce: Bool
    public let discoveredFeatures: [HIDPPFeatureID]
    public let activeProfileID: String
    public let activeProfileName: String
    public let battery: BatteryStatus?
    public let currentDPI: Int?
    public let smartShift: SmartShiftState?
    public let memoryMB: Double?
}

/// Core orchestrator tying together IOKit HID++, CGEventTap MouseHook, GestureRecognizer,
/// AppDetector, ActionExecutor, and sleep/wake recovery.
public final class MouseEngine: @unchecked Sendable {
    private enum HIDCommand {
        case setDPI(Int)
        case setSmartShift(SmartShiftState)
        case switchScrollMode
        case toggleSmartShift
        case cycleDPI
        case applyWheelInvert(vertical: Bool, horizontal: Bool)
        case forceReconnect
    }

    private let stateLock = NSLock()
    private let commandLock = NSLock()
    private var pendingCommands: [HIDCommand] = []

    private var config: MouseConfig
    private var activeProfile: MouseProfile
    private var lastAppIdentities: [String] = []
    private var connectedProbe: HIDPPProbeResult?
    private var currentBattery: BatteryStatus?
    private var currentDPI: Int?
    private var currentSmartShift: SmartShiftState?
    private var running: Bool = false

    private var hidThread: Thread?
    private var gestureHeld: Bool = false
    private var modeShiftHeld: Bool = false
    private var dpiSwitchHeld: Bool = false
    private var nativeWheelInvertActive: Bool = false
    private var lastResumeAt: TimeInterval = 0

    private let hook = MouseHook()
    private let executor = ActionExecutor()
    private var recognizer: GestureRecognizer!
    private var appDetector: AppDetector?
    private var wakeObservers: [NSObjectProtocol] = []

    public var onLog: (@Sendable (String) -> Void)?
    public var onStatusChange: (@Sendable (MouseEngineStatus) -> Void)?

    public init(config: MouseConfig = MouseConfig()) {
        self.config = config
        self.activeProfile = config.defaultProfile

        self.recognizer = GestureRecognizer(config: config.gesture) { [weak self] direction in
            self?.handleGestureSwipe(direction)
        }

        hook.onButtonEvent = { [weak self] event in
            self?.handleHookButtonEvent(event)
        }
        hook.onGestureMotion = { [weak self] dx, dy in
            self?.recognizer.sample(dx: dx, dy: dy, source: .eventTap)
        }
        hook.onLog = { [weak self] msg in
            self?.log(msg)
        }
    }

    deinit {
        stop()
    }

    public func start(requireEventTap: Bool = true) throws {
        stateLock.lock()
        if running {
            stateLock.unlock()
            _ = tryEnableEventTapIfTrusted()
            return
        }
        running = true
        stateLock.unlock()

        applyProfileToHook(activeProfile)
        hook.setDeviceConnected(false)

        if Accessibility.isTrusted(prompt: false) {
            try hook.start(on: CFRunLoopGetMain())
            log("[Engine] CGEventTap started")
        } else if requireEventTap {
            stateLock.lock()
            running = false
            stateLock.unlock()
            throw MouseHookError.tapCreationFailed
        } else {
            log("[Engine] Accessibility not yet granted — HID++ connected without CGEventTap")
        }

        let detector = AppDetector { [weak self] identities in
            self?.handleAppSwitch(identities)
        }
        self.appDetector = detector
        detector.start()

        registerWakeObservers()

        let thread = Thread { [weak self] in
            self?.hidWorkerLoop()
        }
        thread.name = "mouse-hid-worker"
        thread.qualityOfService = .userInteractive
        self.hidThread = thread
        thread.start()
        publishStatus()
    }

    @discardableResult
    public func tryEnableEventTapIfTrusted() -> Bool {
        if hook.isRunning { return true }
        guard Accessibility.isTrusted(prompt: false) else { return false }
        do {
            try hook.start(on: CFRunLoopGetMain())
            stateLock.lock()
            let connected = connectedProbe != nil
            stateLock.unlock()
            hook.setDeviceConnected(connected)
            applyProfileToHook(activeProfile)
            log("[Engine] CGEventTap enabled after Accessibility grant")
            publishStatus()
            return true
        } catch {
            log("[Engine] Failed to enable CGEventTap: \(error.localizedDescription)")
            return false
        }
    }

    public func stop() {
        stateLock.lock()
        let wasRunning = running
        running = false
        stateLock.unlock()
        guard wasRunning else { return }

        unregisterWakeObservers()
        appDetector?.stop()
        appDetector = nil

        hook.stop()

        // Give HID thread a short moment to undivert cleanly and exit.
        let deadline = Date().addingTimeInterval(1.2)
        while let thread = hidThread, !thread.isFinished, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.02)
        }
        hidThread = nil
        log("[Engine] Stopped cleanly")
    }

    public func updateConfig(_ newConfig: MouseConfig) {
        stateLock.lock()
        config = newConfig
        let profile = newConfig.resolvedProfile(forAppIdentities: lastAppIdentities)
        activeProfile = profile
        stateLock.unlock()

        recognizer.configure(newConfig.gesture)
        applyProfileToHook(profile)
        if let dpi = newConfig.dpi.value {
            enqueueHIDCommand(.setDPI(dpi))
        }
        enqueueHIDCommand(.setSmartShift(newConfig.smartShift.asProtocolState))
        enqueueHIDCommand(.applyWheelInvert(vertical: newConfig.scroll.invertVertical, horizontal: newConfig.scroll.invertHorizontal))
        publishStatus()
    }

    public func setDPI(_ value: Int) {
        stateLock.lock()
        config.dpi.value = value
        stateLock.unlock()
        enqueueHIDCommand(.setDPI(value))
    }

    public func setSmartShift(_ settings: SmartShiftSettings) {
        stateLock.lock()
        config.smartShift = settings
        stateLock.unlock()
        enqueueHIDCommand(.setSmartShift(settings.asProtocolState))
    }

    public func switchScrollMode() {
        enqueueHIDCommand(.switchScrollMode)
    }

    public func toggleSmartShift() {
        enqueueHIDCommand(.toggleSmartShift)
    }

    public func reconnect() {
        enqueueHIDCommand(.forceReconnect)
    }

    public func snapshotStatus() -> MouseEngineStatus {
        stateLock.lock()
        defer { stateLock.unlock() }
        let features = connectedProbe?.featureIndexes.keys.sorted(by: { $0.rawValue < $1.rawValue }) ?? []
        let hasSS = connectedProbe?.featureIndexes[.smartShiftEnhanced] != nil
            || connectedProbe?.featureIndexes[.smartShift] != nil
        let hasForce = connectedProbe?.featureIndexes[.smartShiftEnhanced] != nil
        let dpiMin = connectedProbe?.spec?.dpiMin ?? 200
        let dpiMax = connectedProbe?.spec?.dpiMax ?? 8000
        let hasDPI = (connectedProbe?.featureIndexes[.adjustableDPI] != nil) && dpiMax > dpiMin
        let family = connectedProbe?.spec?.family ?? (connectedProbe == nil ? .mxMaster : .generic)
        let slots = connectedProbe?.spec?.supportedSlots ?? (connectedProbe == nil ? DeviceCatalog.mxMasterSlots : DeviceCatalog.genericSlots)
        return MouseEngineStatus(
            connected: connectedProbe != nil,
            hookActive: hook.isRunning,
            deviceName: connectedProbe?.deviceName ?? "Not Connected",
            deviceFamily: family,
            supportedSlots: slots,
            productID: connectedProbe?.descriptor.productID,
            transport: connectedProbe?.descriptor.transport ?? "",
            deviceIndex: connectedProbe?.deviceIndex,
            dpiMin: dpiMin,
            dpiMax: dpiMax,
            supportsAdjustableDPI: hasDPI,
            supportsSmartShift: hasSS,
            supportsScrollForce: hasForce,
            discoveredFeatures: features,
            activeProfileID: activeProfile.id,
            activeProfileName: activeProfile.name,
            battery: currentBattery,
            currentDPI: currentDPI,
            smartShift: currentSmartShift,
            memoryMB: MemoryFootprint.currentMegabytes()
        )
    }

    // MARK: - Profile & Event Handling

    private func handleAppSwitch(_ identities: [String]) {
        stateLock.lock()
        lastAppIdentities = identities
        let resolved = config.resolvedProfile(forAppIdentities: identities)
        let changed = resolved.id != activeProfile.id
        if changed {
            activeProfile = resolved
        }
        stateLock.unlock()

        if changed {
            applyProfileToHook(resolved)
            log("[Engine] Switched profile -> \(resolved.name) (\(identities.first ?? "-"))")
            publishStatus()
        }
    }

    private func applyProfileToHook(_ profile: MouseProfile) {
        var blocked: Set<MouseButtonEvent> = []
        if profile.action(for: .middle) != .none {
            blocked.insert(.middleDown)
            blocked.insert(.middleUp)
        }
        if profile.action(for: .back) != .none {
            blocked.insert(.backDown)
            blocked.insert(.backUp)
        }
        if profile.action(for: .forward) != .none {
            blocked.insert(.forwardDown)
            blocked.insert(.forwardUp)
        }
        if profile.action(for: .hScrollLeft) != .none {
            blocked.insert(.hScrollLeft)
        }
        if profile.action(for: .hScrollRight) != .none {
            blocked.insert(.hScrollRight)
        }
        hook.updateBlockedEvents(blocked)

        stateLock.lock()
        let scroll = config.scroll
        let nativeInvert = nativeWheelInvertActive
        stateLock.unlock()

        hook.updateSettings(MouseHookSettings(
            invertVerticalScroll: scroll.invertVertical,
            invertHorizontalScroll: scroll.invertHorizontal,
            ignoreTrackpad: scroll.ignoreTrackpad,
            shiftWheelHorizontalScroll: scroll.shiftWheelHorizontalScroll,
            nativeWheelInvertActive: nativeInvert
        ))
    }

    private func handleHookButtonEvent(_ event: MouseButtonEvent) {
        stateLock.lock()
        let profile = activeProfile
        stateLock.unlock()

        switch event {
        case .middleDown:
            triggerButtonDown(profile.action(for: .middle))
        case .middleUp:
            triggerButtonUp(profile.action(for: .middle))
        case .backDown:
            triggerButtonDown(profile.action(for: .back))
        case .backUp:
            triggerButtonUp(profile.action(for: .back))
        case .forwardDown:
            triggerButtonDown(profile.action(for: .forward))
        case .forwardUp:
            triggerButtonUp(profile.action(for: .forward))
        case .hScrollLeft:
            dispatchAction(profile.action(for: .hScrollLeft))
        case .hScrollRight:
            dispatchAction(profile.action(for: .hScrollRight))
        }
    }

    private func triggerButtonDown(_ action: MouseAction) {
        guard action != .none else { return }
        if action.isMouseButtonAction {
            executor.injectMouse(action: action, isDown: true)
        } else {
            dispatchAction(action)
        }
    }

    private func triggerButtonUp(_ action: MouseAction) {
        guard action != .none else { return }
        if action.isMouseButtonAction {
            executor.injectMouse(action: action, isDown: false)
        }
    }

    private func dispatchAction(_ action: MouseAction) {
        switch action {
        case .none:
            return
        case .switchScrollMode:
            enqueueHIDCommand(.switchScrollMode)
        case .toggleSmartShift:
            enqueueHIDCommand(.toggleSmartShift)
        case .cycleDPI:
            enqueueHIDCommand(.cycleDPI)
        default:
            executor.execute(action)
        }
    }

    private func handleGestureSwipe(_ direction: SwipeDirection) {
        stateLock.lock()
        let profile = activeProfile
        stateLock.unlock()

        let key: MouseButtonKey = switch direction {
        case .up: .gestureSwipeUp
        case .down: .gestureSwipeDown
        case .left: .gestureSwipeLeft
        case .right: .gestureSwipeRight
        }
        let action = profile.action(for: key)
        log("[Engine] Gesture swipe \(direction.rawValue) -> \(action.identifier)")
        dispatchAction(action)
    }

    private func hasAnyGestureSwipeMapped() -> Bool {
        stateLock.lock()
        let profile = activeProfile
        let enabled = config.gesture.enabled
        stateLock.unlock()
        guard enabled else { return false }
        return profile.action(for: .gestureSwipeUp) != .none
            || profile.action(for: .gestureSwipeDown) != .none
            || profile.action(for: .gestureSwipeLeft) != .none
            || profile.action(for: .gestureSwipeRight) != .none
    }

    // MARK: - Sleep / Wake Recovery

    private func registerWakeObservers() {
        let center = NSWorkspace.shared.notificationCenter
        let names: [Notification.Name] = [
            NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidWakeNotification,
            NSWorkspace.sessionDidBecomeActiveNotification,
        ]
        wakeObservers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: nil) { [weak self] _ in
                self?.handleSystemResume(reason: name.rawValue)
            }
        }
    }

    private func unregisterWakeObservers() {
        let center = NSWorkspace.shared.notificationCenter
        for observer in wakeObservers {
            center.removeObserver(observer)
        }
        wakeObservers = []
    }

    private func handleSystemResume(reason: String) {
        let now = ProcessInfo.processInfo.systemUptime
        stateLock.lock()
        let shouldRecover = (now - lastResumeAt) >= 4.0
        if shouldRecover {
            lastResumeAt = now
        }
        stateLock.unlock()

        hook.reEnableIfNeeded()
        guard shouldRecover else { return }

        log("[Engine] System resume (\(reason)) -> scheduling HID reconnect")
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.enqueueHIDCommand(.forceReconnect)
        }
    }

    // MARK: - Dedicated HID++ Worker Thread

    private func enqueueHIDCommand(_ command: HIDCommand) {
        commandLock.lock()
        pendingCommands.append(command)
        commandLock.unlock()
    }

    private func drainHIDCommands() -> [HIDCommand] {
        commandLock.lock()
        defer { commandLock.unlock() }
        let items = pendingCommands
        pendingCommands.removeAll(keepingCapacity: true)
        return items
    }

    private func isEngineRunning() -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return running
    }

    private func hidWorkerLoop() {
        let client = HIDPPClient()
        var reconnectBackoff: TimeInterval = 1.0

        client.onBatteryUpdate = { [weak self] status in
            guard let self else { return }
            self.stateLock.lock()
            self.currentBattery = status
            self.stateLock.unlock()
            self.log("[HID++] Battery update: \(status.percentage)%\(status.isCharging ? " (charging)" : "")")
            self.publishStatus()
        }

        client.onRawXY = { [weak self] dx, dy in
            guard let self else { return }
            self.recognizer.sample(dx: Double(dx), dy: Double(dy), source: .hidRawXY)
        }

        client.onDivertedButtons = { [weak self, weak client] cids in
            guard let self, let client else { return }
            self.handleDivertedCIDs(cids, client: client)
        }

        while isEngineRunning() {
            autoreleasepool {
                let descriptors = IOKitHIDTransport.enumerateLogitechDevices()
                guard !descriptors.isEmpty else {
                    sleepInterruptible(seconds: min(reconnectBackoff, 5.0))
                    reconnectBackoff = min(reconnectBackoff * 1.5, 5.0)
                    return
                }

                do {
                    let probe = try client.connect(descriptors: descriptors)
                    reconnectBackoff = 1.0

                    let divertResult = client.divertControls(requestRawXY: true, divertModeShift: true)
                    log(
                        "[HID++] Connected: \(probe.deviceName) "
                        + "(PID=0x\(String(format: "%04X", probe.descriptor.productID)), "
                        + "devIdx=0x\(String(format: "%02X", probe.deviceIndex)), "
                        + "gestureCID=\(divertResult.gestureCID.map { String(format: "0x%04X", $0) } ?? "none"), "
                        + "rawXY=\(divertResult.rawXY))"
                    )

                    applyInitialDeviceSettings(client: client, probe: probe)

                    stateLock.lock()
                    connectedProbe = probe
                    currentBattery = probe.battery
                    currentDPI = client.readDPI()?.current ?? probe.currentDPI
                    currentSmartShift = client.readSmartShift() ?? probe.smartShift
                    stateLock.unlock()

                    hook.setDeviceConnected(true)
                    publishStatus()

                    var lastPing = ProcessInfo.processInfo.systemUptime
                    var consecutivePingFailures = 0

                    while isEngineRunning() {
                        autoreleasepool {
                            let commands = drainHIDCommands()
                            var needsReconnect = false

                            for cmd in commands {
                                if case .forceReconnect = cmd {
                                    needsReconnect = true
                                    break
                                }
                                processHIDCommand(cmd, client: client)
                            }

                            if needsReconnect {
                                log("[HID++] Reconnecting as requested")
                                client.disconnect()
                                return
                            }

                            client.pumpOnce(timeoutMilliseconds: 50)

                            // Lightweight periodic health check every 15s to detect power-off/disconnect.
                            let now = ProcessInfo.processInfo.systemUptime
                            if now - lastPing >= 15.0 {
                                lastPing = now
                                if let batt = client.readBattery() {
                                    consecutivePingFailures = 0
                                    stateLock.lock()
                                    currentBattery = batt
                                    stateLock.unlock()
                                } else if client.readDPI() != nil {
                                    consecutivePingFailures = 0
                                } else {
                                    consecutivePingFailures += 1
                                    if consecutivePingFailures >= 2 {
                                        log("[HID++] Device unresponsive, entering reconnect loop")
                                        client.disconnect()
                                        return
                                    }
                                }
                            }
                        }

                        if !client.isConnected {
                            break
                        }
                    }

                    // Clean up connection state before reconnect or exit.
                    forceReleaseStaleHolds()
                    client.disconnect()
                    hook.setDeviceConnected(false)

                    stateLock.lock()
                    connectedProbe = nil
                    stateLock.unlock()
                    publishStatus()
                } catch {
                    sleepInterruptible(seconds: min(reconnectBackoff, 5.0))
                    reconnectBackoff = min(reconnectBackoff * 1.5, 5.0)
                }
            }
        }

        client.disconnect()
    }

    private func applyInitialDeviceSettings(client: HIDPPClient, probe: HIDPPProbeResult) {
        stateLock.lock()
        let cfg = config
        stateLock.unlock()

        if let desiredDPI = cfg.dpi.value {
            if let actual = try? client.setDPI(desiredDPI) {
                log("[HID++] Applied DPI = \(actual)")
            }
        }

        if probe.featureIndexes[.smartShiftEnhanced] != nil || probe.featureIndexes[.smartShift] != nil {
            if (try? client.setSmartShift(cfg.smartShift.asProtocolState)) == true {
                log("[HID++] Applied SmartShift enabled=\(cfg.smartShift.enabled) mode=\(cfg.smartShift.mode.rawValue) threshold=\(cfg.smartShift.threshold)")
            }
        }

        var nativeInvert = false
        if cfg.scroll.preferFirmwareInvert && (cfg.scroll.invertVertical || cfg.scroll.invertHorizontal) {
            nativeInvert = client.setNativeWheelInvert(
                vertical: cfg.scroll.invertVertical,
                horizontal: cfg.scroll.invertHorizontal
            )
            log("[HID++] Firmware wheel invert v=\(cfg.scroll.invertVertical) h=\(cfg.scroll.invertHorizontal) -> \(nativeInvert ? "OK" : "fallback to CGEventTap")")
        }

        stateLock.lock()
        self.nativeWheelInvertActive = nativeInvert
        stateLock.unlock()

        hook.updateSettings(MouseHookSettings(
            invertVerticalScroll: cfg.scroll.invertVertical,
            invertHorizontalScroll: cfg.scroll.invertHorizontal,
            ignoreTrackpad: cfg.scroll.ignoreTrackpad,
            shiftWheelHorizontalScroll: cfg.scroll.shiftWheelHorizontalScroll,
            nativeWheelInvertActive: nativeInvert
        ))
    }

    private func processHIDCommand(_ cmd: HIDCommand, client: HIDPPClient) {
        switch cmd {
        case let .setDPI(value):
            if let actual = try? client.setDPI(value) {
                stateLock.lock()
                currentDPI = actual
                stateLock.unlock()
                log("[HID++] DPI -> \(actual)")
                publishStatus()
            }

        case let .setSmartShift(state):
            if (try? client.setSmartShift(state)) == true {
                stateLock.lock()
                currentSmartShift = state
                stateLock.unlock()
                log("[HID++] SmartShift -> mode=\(state.mode.rawValue) auto=\(state.autoDisengageEnabled) threshold=\(state.threshold)")
                publishStatus()
            }

        case .switchScrollMode:
            let current = client.readSmartShift() ?? currentSmartShift ?? SmartShiftState(mode: .ratchet, autoDisengageEnabled: false)
            let nextMode: WheelMode = (current.mode == .freeSpin) ? .ratchet : .freeSpin
            let next = SmartShiftState(
                mode: nextMode,
                autoDisengageEnabled: false,
                threshold: current.threshold,
                scrollForce: current.scrollForce
            )
            if (try? client.setSmartShift(next)) == true {
                stateLock.lock()
                currentSmartShift = next
                stateLock.unlock()
                log("[HID++] Switched scroll mode -> \(nextMode.rawValue)")
                publishStatus()
            }

        case .toggleSmartShift:
            let current = client.readSmartShift() ?? currentSmartShift ?? SmartShiftState(mode: .ratchet, autoDisengageEnabled: false)
            let next = SmartShiftState(
                mode: .ratchet,
                autoDisengageEnabled: !current.autoDisengageEnabled,
                threshold: current.threshold,
                scrollForce: current.scrollForce
            )
            if (try? client.setSmartShift(next)) == true {
                stateLock.lock()
                currentSmartShift = next
                stateLock.unlock()
                log("[HID++] SmartShift toggled -> \(next.autoDisengageEnabled ? "ON" : "OFF")")
                publishStatus()
            }

        case .cycleDPI:
            stateLock.lock()
            let presets = config.dpi.presets
            let current = currentDPI ?? presets.first ?? 1000
            stateLock.unlock()
            guard !presets.isEmpty else { return }
            let nextDPI = presets.first(where: { $0 > current }) ?? presets[0]
            if let actual = try? client.setDPI(nextDPI) {
                stateLock.lock()
                currentDPI = actual
                stateLock.unlock()
                log("[HID++] Cycled DPI -> \(actual)")
                publishStatus()
            }

        case let .applyWheelInvert(vertical, horizontal):
            stateLock.lock()
            let scroll = config.scroll
            stateLock.unlock()
            let nativeOK = scroll.preferFirmwareInvert
                ? client.setNativeWheelInvert(vertical: vertical, horizontal: horizontal)
                : false
            let active = nativeOK && (vertical || horizontal)
            stateLock.lock()
            self.nativeWheelInvertActive = active
            stateLock.unlock()
            hook.updateSettings(MouseHookSettings(
                invertVerticalScroll: vertical,
                invertHorizontalScroll: horizontal,
                ignoreTrackpad: scroll.ignoreTrackpad,
                shiftWheelHorizontalScroll: scroll.shiftWheelHorizontalScroll,
                nativeWheelInvertActive: active
            ))

        case .forceReconnect:
            break
        }
    }

    private func handleDivertedCIDs(_ cids: Set<UInt16>, client: HIDPPClient) {
        if let gestureCID = client.divertedGestureCID {
            let isDown = cids.contains(gestureCID)
            if isDown && !gestureHeld {
                gestureHeld = true
                recognizer.begin()
                let swallow = hasAnyGestureSwipeMapped() && !client.rawXYEnabled
                hook.setGestureActive(true, swallowMotion: swallow)
                log("[HID++] Gesture DOWN")
            } else if !isDown && gestureHeld {
                gestureHeld = false
                hook.setGestureActive(false, swallowMotion: false)
                let wasPlainClick = recognizer.end()
                log("[HID++] Gesture UP (click=\(wasPlainClick))")
                if wasPlainClick {
                    stateLock.lock()
                    let action = activeProfile.action(for: .gesture)
                    stateLock.unlock()
                    dispatchAction(action)
                }
            }
        }

        if let modeShiftCID = client.spec?.modeShiftCID ?? (client.spec == nil ? HIDPPControlID.modeShift.rawValue : nil),
           client.divertedExtraCIDs.contains(modeShiftCID)
        {
            let isDown = cids.contains(modeShiftCID)
            if isDown && !modeShiftHeld {
                modeShiftHeld = true
                stateLock.lock()
                let action = activeProfile.action(for: .modeShift)
                stateLock.unlock()
                log("[HID++] Mode Shift DOWN -> \(action.identifier)")
                triggerButtonDown(action)
            } else if !isDown && modeShiftHeld {
                modeShiftHeld = false
                stateLock.lock()
                let action = activeProfile.action(for: .modeShift)
                stateLock.unlock()
                triggerButtonUp(action)
            }
        }

        if let dpiCID = client.spec?.dpiSwitchCID,
           client.divertedExtraCIDs.contains(dpiCID)
        {
            let isDown = cids.contains(dpiCID)
            if isDown && !dpiSwitchHeld {
                dpiSwitchHeld = true
                stateLock.lock()
                let action = activeProfile.action(for: .dpiSwitch)
                stateLock.unlock()
                log("[HID++] DPI Switch DOWN -> \(action.identifier)")
                triggerButtonDown(action)
            } else if !isDown && dpiSwitchHeld {
                dpiSwitchHeld = false
                stateLock.lock()
                let action = activeProfile.action(for: .dpiSwitch)
                stateLock.unlock()
                triggerButtonUp(action)
            }
        }
    }

    private func forceReleaseStaleHolds() {
        if gestureHeld {
            gestureHeld = false
            hook.setGestureActive(false, swallowMotion: false)
            _ = recognizer.end()
        }
        modeShiftHeld = false
        dpiSwitchHeld = false
    }

    private func sleepInterruptible(seconds: TimeInterval) {
        let deadline = Date().addingTimeInterval(seconds)
        while isEngineRunning(), Date() < deadline {
            Thread.sleep(forTimeInterval: 0.1)
        }
    }

    private func publishStatus() {
        onStatusChange?(snapshotStatus())
    }

    private func log(_ message: String) {
        onLog?(message)
    }
}
