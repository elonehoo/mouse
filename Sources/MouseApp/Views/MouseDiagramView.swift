import AppKit
import MouseCore
import SwiftUI

enum DiagramControlSlot: String, CaseIterable, Identifiable {
    case thumbWheel
    case forward
    case back
    case gesture
    case middle
    case modeShift
    case dpiSwitch

    var id: String { rawValue }

    init(logical: LogicalControlSlot) {
        switch logical {
        case .middle: self = .middle
        case .modeShift: self = .modeShift
        case .dpiSwitch: self = .dpiSwitch
        case .thumbWheel: self = .thumbWheel
        case .forward: self = .forward
        case .back: self = .back
        case .gesture: self = .gesture
        }
    }

    var systemIcon: String {
        switch self {
        case .middle: "computermouse.fill"
        case .modeShift: "dial.medium"
        case .dpiSwitch: "gauge.with.dots.needle.67percent"
        case .thumbWheel: "arrow.left.and.right"
        case .forward: "arrow.right.circle"
        case .back: "arrow.left.circle"
        case .gesture: "hand.draw"
        }
    }

    var primaryButtonKey: MouseButtonKey {
        switch self {
        case .middle: .middle
        case .modeShift: .modeShift
        case .dpiSwitch: .dpiSwitch
        case .back: .back
        case .forward: .forward
        case .thumbWheel: .hScrollLeft
        case .gesture: .gesture
        }
    }

    /// Calibrated normalized coordinates on `Resources/mx_master_3s.png` (491x760).
    var hotspotPoint: CGPoint {
        switch self {
        case .middle: CGPoint(x: 0.645, y: 0.200)
        case .modeShift: CGPoint(x: 0.705, y: 0.382)
        case .dpiSwitch: CGPoint(x: 0.705, y: 0.382)
        case .thumbWheel: CGPoint(x: 0.365, y: 0.485)
        case .forward: CGPoint(x: 0.275, y: 0.460)
        case .back: CGPoint(x: 0.305, y: 0.575)
        case .gesture: CGPoint(x: 0.088, y: 0.605)
        }
    }

    var isLeftSide: Bool {
        switch self {
        case .thumbWheel, .forward, .back, .gesture: true
        case .middle, .modeShift, .dpiSwitch: false
        }
    }

    var calloutYFraction: CGFloat {
        switch self {
        case .thumbWheel: 0.16
        case .forward: 0.40
        case .back: 0.63
        case .gesture: 0.86
        case .middle: 0.22
        case .modeShift, .dpiSwitch: 0.48
        }
    }
}

@MainActor
private enum MouseHeroImageCache {
    static let mxMaster3S: NSImage? = AppTheme.loadBundledImage(named: "mx_master_3s")
}

private struct LeaderLineShape: Shape {
    let start: CGPoint
    let elbow: CGPoint
    let end: CGPoint

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: start)
        path.addLine(to: elbow)
        path.addLine(to: end)
        return path
    }
}

struct MouseDiagramView: View {
    @Binding var selectedSlot: DiagramControlSlot
    let profile: MouseProfile
    let gestureSwipesEnabled: Bool
    let deviceFamily: LogiDeviceFamily
    let supportedSlots: [LogicalControlSlot]
    let l10n: L10n

    @Environment(\.colorScheme) private var colorScheme

    private let imageAspect: CGFloat = 491.0 / 760.0

    private var activeSlots: [DiagramControlSlot] {
        let mapped = supportedSlots.map(DiagramControlSlot.init(logical:))
        return mapped.isEmpty ? [.middle, .forward, .back] : mapped
    }

    var body: some View {
        if deviceFamily == .mxMaster {
            mxMasterInteractiveStage
        } else {
            adaptiveDeviceGridStage
        }
    }

    private var adaptiveDeviceGridStage: some View {
        LiquidGlassGroup(spacing: 12) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                ForEach(activeSlots) { slot in
                    let isSelected = selectedSlot == slot
                    Button {
                        withAnimation(.snappy(duration: 0.18)) {
                            selectedSlot = slot
                        }
                    } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(isSelected ? AppTheme.accentSoft : AppTheme.subtleFill)
                                    .frame(width: 34, height: 34)
                                Image(systemName: slot.systemIcon)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(isSelected ? AppTheme.accent : .secondary)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.controlTitle(slot))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(isSelected ? AppTheme.accent : .primary)
                                Text(summaryText(for: slot))
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if isSlotMapped(slot) {
                                Circle()
                                    .fill(AppTheme.accent)
                                    .frame(width: 6, height: 6)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .liquidGlassControl(
                            cornerRadius: 14,
                            tint: isSelected ? AppTheme.accent.opacity(0.24) : nil,
                            interactive: true
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 8)
    }

    private var mxMasterInteractiveStage: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let cardWidth: CGFloat = min(210, max(165, w * 0.26))
            let mouseHeight: CGFloat = min(h * 0.90, 315)
            let mouseWidth: CGFloat = mouseHeight * imageAspect
            let mouseOrigin = CGPoint(
                x: (w - mouseWidth) / 2,
                y: (h - mouseHeight) / 2
            )

            ZStack(alignment: .topLeading) {
                // Real photorealistic 3D studio render floating openly on the studio canvas
                if let nsImage = MouseHeroImageCache.mxMaster3S {
                    Image(nsImage: nsImage)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: mouseWidth, height: mouseHeight)
                        .shadow(
                            color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.16),
                            radius: 16,
                            x: 0,
                            y: 10
                        )
                        .position(x: w / 2, y: h / 2)
                } else {
                    Image(systemName: "computermouse.fill")
                        .font(.system(size: 120))
                        .foregroundStyle(.secondary)
                        .position(x: w / 2, y: h / 2)
                }

                // Hairline pointer leader lines
                ForEach(activeSlots) { slot in
                    let dot = CGPoint(
                        x: mouseOrigin.x + slot.hotspotPoint.x * mouseWidth,
                        y: mouseOrigin.y + slot.hotspotPoint.y * mouseHeight
                    )
                    let cardAnchorX: CGFloat = slot.isLeftSide
                        ? (8 + cardWidth)
                        : (w - 8 - cardWidth)
                    let cardAnchorY: CGFloat = h * slot.calloutYFraction
                    let elbowX: CGFloat = {
                        if slot == .thumbWheel {
                            return cardAnchorX + (dot.x - cardAnchorX) * 0.68
                        }
                        if slot == .gesture {
                            return cardAnchorX + (dot.x - cardAnchorX) * 0.55
                        }
                        return slot.isLeftSide
                            ? (cardAnchorX + (dot.x - cardAnchorX) * 0.42)
                            : (cardAnchorX - (cardAnchorX - dot.x) * 0.42)
                    }()
                    let isSelected = (slot == selectedSlot)

                    LeaderLineShape(
                        start: CGPoint(x: cardAnchorX, y: cardAnchorY),
                        elbow: CGPoint(x: elbowX, y: cardAnchorY),
                        end: dot
                    )
                    .stroke(
                        isSelected
                            ? AppTheme.accent
                            : Color.primary.opacity(colorScheme == .dark ? 0.22 : 0.18),
                        style: StrokeStyle(
                            lineWidth: isSelected ? 1.5 : 0.9,
                            lineCap: .round,
                            lineJoin: .round,
                            dash: isSelected ? [] : [3, 3]
                        )
                    )
                }

                // Pinpoint glowing hotspot dots on actual physical buttons
                ForEach(activeSlots) { slot in
                    let dot = CGPoint(
                        x: mouseOrigin.x + slot.hotspotPoint.x * mouseWidth,
                        y: mouseOrigin.y + slot.hotspotPoint.y * mouseHeight
                    )
                    HotspotDotView(
                        isSelected: selectedSlot == slot,
                        isMapped: isSlotMapped(slot)
                    ) {
                        withAnimation(.snappy(duration: 0.18)) {
                            selectedSlot = slot
                        }
                    }
                    .position(dot)
                }

                // Floating Liquid Glass callout pills over calm studio backdrop
                LiquidGlassGroup(spacing: 10) {
                    ForEach(activeSlots) { slot in
                        let centerX: CGFloat = slot.isLeftSide
                            ? (8 + cardWidth / 2)
                            : (w - 8 - cardWidth / 2)
                        let centerY: CGFloat = h * slot.calloutYFraction

                        CalloutCardView(
                            title: l10n.controlTitle(slot),
                            summary: summaryText(for: slot),
                            isSelected: selectedSlot == slot,
                            isMapped: isSlotMapped(slot)
                        ) {
                            withAnimation(.snappy(duration: 0.18)) {
                                selectedSlot = slot
                            }
                        }
                        .frame(width: cardWidth)
                        .position(x: centerX, y: centerY)
                    }
                }
            }
        }
        .frame(height: 348)
    }

    private func isSlotMapped(_ slot: DiagramControlSlot) -> Bool {
        switch slot {
        case .thumbWheel:
            return profile.action(for: .hScrollLeft) != .none || profile.action(for: .hScrollRight) != .none
        case .gesture:
            return profile.action(for: .gesture) != .none || hasAnyGestureSwipe
        default:
            return profile.action(for: slot.primaryButtonKey) != .none
        }
    }

    private var hasAnyGestureSwipe: Bool {
        guard gestureSwipesEnabled else { return false }
        return profile.action(for: .gestureSwipeUp) != .none
            || profile.action(for: .gestureSwipeDown) != .none
            || profile.action(for: .gestureSwipeLeft) != .none
            || profile.action(for: .gestureSwipeRight) != .none
    }

    private func summaryText(for slot: DiagramControlSlot) -> String {
        switch slot {
        case .thumbWheel:
            let l = profile.action(for: .hScrollLeft)
            let r = profile.action(for: .hScrollRight)
            if l == .none && r == .none { return l10n.smoothHorizontalScroll }
            if l == r { return l10n.shortActionName(l) }
            return "← \(l10n.shortActionName(l)) · → \(l10n.shortActionName(r))"
        case .gesture:
            let tap = l10n.shortActionName(profile.action(for: .gesture))
            if hasAnyGestureSwipe {
                return "\(tap) · \(l10n.fourWaySwipesBadge)"
            }
            return tap
        default:
            return l10n.shortActionName(profile.action(for: slot.primaryButtonKey))
        }
    }
}

private struct HotspotDotView: View {
    let isSelected: Bool
    let isMapped: Bool
    let action: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(AppTheme.accent.opacity(isSelected ? 0.38 : (hovered ? 0.28 : 0.14)))
                    .frame(width: isSelected ? 24 : 18, height: isSelected ? 24 : 18)
                Circle()
                    .fill(isSelected ? AppTheme.accent : (isMapped ? AppTheme.accent : Color(white: 0.6)))
                    .frame(width: isSelected ? 10 : 8, height: isSelected ? 10 : 8)
                    .overlay(
                        Circle()
                            .strokeBorder(.white.opacity(0.95), lineWidth: 1.5)
                    )
            }
            .contentShape(Circle().scale(1.6))
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

private struct CalloutCardView: View {
    let title: String
    let summary: String
    let isSelected: Bool
    let isMapped: Bool
    let action: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isSelected ? AppTheme.accent : .primary)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    if isMapped {
                        Circle()
                            .fill(AppTheme.accent)
                            .frame(width: 5.5, height: 5.5)
                    }
                }
                Text(summary)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8.5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlassControl(
                cornerRadius: 12,
                tint: isSelected ? AppTheme.accent.opacity(0.24) : (hovered ? Color.primary.opacity(0.05) : nil),
                interactive: true
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}
