import Foundation

public enum SwipeDirection: String, Codable, Sendable, CaseIterable {
    case left
    case right
    case up
    case down

    var isHorizontal: Bool {
        self == .left || self == .right
    }

    var sign: Double {
        (self == .left || self == .up) ? -1.0 : 1.0
    }
}

public enum MotionSource: String, Sendable {
    case hidRawXY = "hid_rawxy"
    case eventTap = "event_tap"
}

public struct GestureConfig: Codable, Sendable, Equatable {
    public var enabled: Bool
    public var threshold: Double
    public var commitWindowMs: Double
    public var settleMs: Double
    public var crossRatio: Double

    public init(
        enabled: Bool = true,
        threshold: Double = 50.0,
        commitWindowMs: Double = 400.0,
        settleMs: Double = 90.0,
        crossRatio: Double = 0.5
    ) {
        self.enabled = enabled
        self.threshold = threshold
        self.commitWindowMs = commitWindowMs
        self.settleMs = settleMs
        self.crossRatio = crossRatio
    }
}

/// Stroke-aware swipe recognizer for held gesture buttons.
/// Segments motion into discrete strokes to avoid drift false positives and return-stroke reversals.
public final class GestureRecognizer: @unchecked Sendable {
    private enum Phase {
        case idle
        case locked(horizontal: Bool, sign: Double)
    }

    private let lock = NSLock()
    private let onSwipe: @Sendable (SwipeDirection) -> Void

    private let crossFloor: Double = 14.0
    private let refractorySeconds: TimeInterval = 0.09
    private let turnHysteresis: Double = 4.0
    private let minSamples: Int = 4

    private var enabled: Bool = true
    private var commitDistance: Double = 50.0
    private var commitWindow: TimeInterval = 0.40
    private var settle: TimeInterval = 0.09
    private var crossRatio: Double = 0.5
    private var dirEps: Double = 7.5
    private var minReturn: Double = 22.5

    private var phase: Phase = .idle
    private var active: Bool = false
    private var firedAny: Bool = false
    private var currentSource: MotionSource?
    private var lastTime: TimeInterval?
    private var lastFireTime: TimeInterval = -1.0

    private var cx: Double = 0.0
    private var cy: Double = 0.0

    private var pivotX: Double = 0.0
    private var pivotY: Double = 0.0
    private var pivotTime: TimeInterval?
    private var legPeak: Double = 0.0
    private var legSamples: Int = 0

    private var latchAnchor: Double = 0.0
    private var latchExtreme: Double = 0.0
    private var latchOffAtTurn: Double = 0.0
    private var latchTurnTime: TimeInterval = 0.0
    private var latchReturnSeen: Bool = false

    public init(config: GestureConfig = GestureConfig(), onSwipe: @escaping @Sendable (SwipeDirection) -> Void) {
        self.onSwipe = onSwipe
        configure(config)
    }

    public func configure(_ config: GestureConfig) {
        lock.lock()
        defer { lock.unlock() }
        enabled = config.enabled
        commitDistance = max(8.0, config.threshold)
        commitWindow = max(0.05, config.commitWindowMs / 1000.0)
        settle = max(0.02, config.settleMs / 1000.0)
        crossRatio = min(2.0, max(0.05, config.crossRatio))
        dirEps = max(5.0, commitDistance * 0.15)
        minReturn = max(14.0, commitDistance * 0.45)
    }

    public func begin() {
        lock.lock()
        resetHoldLocked()
        active = true
        lock.unlock()
    }

    /// Ends the hold. Returns `true` if the button was released without triggering any swipe (plain click).
    public func end() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let wasClick = active && !firedAny
        active = false
        phase = .idle
        return wasClick
    }

    public var hasFired: Bool {
        lock.lock()
        defer { lock.unlock() }
        return firedAny
    }

    public func sample(dx: Double, dy: Double, source: MotionSource = .hidRawXY, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        var fires: [SwipeDirection] = []
        lock.lock()
        if active, enabled, (dx != 0 || dy != 0), acceptSourceLocked(source) {
            stepLocked(dx: dx, dy: dy, now: now, fires: &fires)
        }
        lock.unlock()

        for direction in fires {
            onSwipe(direction)
        }
    }

    // MARK: - Internal State Machine

    private func resetHoldLocked() {
        phase = .idle
        active = false
        firedAny = false
        currentSource = nil
        lastTime = nil
        lastFireTime = -1.0
        cx = 0.0
        cy = 0.0
        resetLegLocked(atX: 0.0, atY: 0.0)
        latchAnchor = 0.0
        latchExtreme = 0.0
        latchOffAtTurn = 0.0
        latchTurnTime = 0.0
        latchReturnSeen = false
    }

    private func resetLegLocked(atX: Double, atY: Double) {
        pivotX = atX
        pivotY = atY
        pivotTime = nil
        legPeak = 0.0
        legSamples = 0
    }

    private func acceptSourceLocked(_ source: MotionSource) -> Bool {
        if currentSource == source {
            return true
        }
        if currentSource == nil {
            currentSource = source
            return true
        }
        if source == .hidRawXY {
            currentSource = source
            phase = .idle
            resetLegLocked(atX: cx, atY: cy)
            return true
        }
        return false
    }

    private func stepLocked(dx: Double, dy: Double, now: TimeInterval, fires: inout [SwipeDirection]) {
        if let last = lastTime, (now - last) > settle {
            phase = .idle
            resetLegLocked(atX: cx, atY: cy)
        }
        lastTime = now

        cx += dx
        cy += dy

        switch phase {
        case .idle:
            stepFreeLocked(now: now, fires: &fires)
        case let .locked(horizontal, sign):
            stepLockedAxis(horizontal: horizontal, sign: sign, now: now, fires: &fires)
        }
    }

    private func stepFreeLocked(now: TimeInterval, fires: inout [SwipeDirection]) {
        let legX = cx - pivotX
        let legY = cy - pivotY
        let legLen = hypot(legX, legY)

        if pivotTime == nil {
            guard legLen >= dirEps else { return }
            pivotTime = now
            legPeak = legLen
            legSamples = 1
        } else {
            legSamples += 1
        }

        if legLen < legPeak - dirEps {
            resetLegLocked(atX: cx, atY: cy)
            return
        }
        legPeak = max(legPeak, legLen)

        if let pTime = pivotTime, (now - pTime) > commitWindow {
            resetLegLocked(atX: cx, atY: cy)
            return
        }

        guard let direction = evaluateLegLocked(legX: legX, legY: legY) else { return }
        guard legSamples >= minSamples else { return }
        guard fireLocked(direction: direction, now: now, fires: &fires) else { return }

        let horizontal = direction.isHorizontal
        let sign = direction.sign
        phase = .locked(horizontal: horizontal, sign: sign)
        let pos = horizontal ? cx : cy
        let off = horizontal ? cy : cx
        latchAnchor = pos
        latchExtreme = pos
        latchOffAtTurn = off
        latchTurnTime = now
        latchReturnSeen = false
    }

    private func stepLockedAxis(horizontal: Bool, sign: Double, now: TimeInterval, fires: inout [SwipeDirection]) {
        let pos = horizontal ? cx : cy
        let off = horizontal ? cy : cx

        if sign * pos < sign * latchExtreme - turnHysteresis {
            latchExtreme = pos
            latchOffAtTurn = off
            latchTurnTime = now
        }

        let returnAmount = sign * (latchAnchor - latchExtreme)
        if returnAmount >= minReturn {
            latchReturnSeen = true
        }

        let flick = sign * (pos - latchExtreme)
        let offFlick = off - latchOffAtTurn

        guard latchReturnSeen else { return }
        guard flick >= commitDistance else { return }

        if (now - latchTurnTime) > commitWindow {
            latchAnchor = pos
            latchExtreme = pos
            latchOffAtTurn = off
            latchTurnTime = now
            latchReturnSeen = false
            return
        }

        guard abs(offFlick) <= crossRatio * flick + crossFloor else { return }

        let direction: SwipeDirection = horizontal
            ? (sign > 0 ? .right : .left)
            : (sign > 0 ? .down : .up)

        guard fireLocked(direction: direction, now: now, fires: &fires) else { return }

        latchAnchor = pos
        latchExtreme = pos
        latchOffAtTurn = off
        latchTurnTime = now
        latchReturnSeen = false
    }

    private func evaluateLegLocked(legX: Double, legY: Double) -> SwipeDirection? {
        let absX = abs(legX)
        let absY = abs(legY)
        let dominant: Double
        let cross: Double
        let direction: SwipeDirection

        if absX >= absY {
            dominant = absX
            cross = absY
            direction = legX > 0 ? .right : .left
        } else {
            dominant = absY
            cross = absX
            direction = legY > 0 ? .down : .up
        }

        guard dominant >= commitDistance else { return nil }
        guard cross <= crossRatio * dominant + crossFloor else { return nil }
        return direction
    }

    private func fireLocked(direction: SwipeDirection, now: TimeInterval, fires: inout [SwipeDirection]) -> Bool {
        if lastFireTime >= 0 && (now - lastFireTime) < refractorySeconds {
            return false
        }
        lastFireTime = now
        firedAny = true
        fires.append(direction)
        return true
    }
}
