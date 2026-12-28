import AppKit
import MouseCore
import SwiftUI

struct MenuBarPopoverView: View {
    @Bindable var model: AppModel
    @Environment(\.openWindow) private var openWindow

    private var l10n: L10n { model.l10n }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            headerCard

            if !model.isInputMonitoringGranted {
                inputMonitoringBanner
            }

            if !model.isAccessibilityTrusted {
                accessibilityBanner
            }

            quickControlsCard

            footerActions
        }
        .padding(12)
        .frame(width: 318)
        .tint(AppTheme.accent)
        .onAppear {
            model.refreshDiagnostics()
        }
    }

    private var headerCard: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(model.status.connected ? AppTheme.accentSoft : AppTheme.subtleFill)
                    .frame(width: 38, height: 38)
                Image(systemName: "computermouse.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(model.status.connected ? AppTheme.accent : .secondary)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(model.status.connected ? model.status.deviceName : l10n.noLogitechMouse)
                    .font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(1)

                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(model.status.connected ? AppTheme.accent : .orange)
                            .frame(width: 7, height: 7)
                        Text(
                            model.status.connected
                                ? l10n.connected
                                : (model.isInputMonitoringGranted ? l10n.waitingEllipsis : l10n.needsInputMonitoring)
                        )
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    }

                    if let batt = model.status.battery {
                        HStack(spacing: 3) {
                            Image(systemName: batterySymbol(for: batt))
                                .font(.system(size: 11))
                                .foregroundStyle(batt.percentage <= 15 ? .red : .secondary)
                            Text("\(batt.percentage)%")
                                .font(.system(size: 11).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let mem = model.status.memoryMB {
                        Text(String(format: "%.0f MB", mem))
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(AppTheme.subtleFill, in: Capsule())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()
        }
        .padding(11)
        .liquidGlassControl(cornerRadius: 14)
    }

    private var inputMonitoringBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(l10n.inputMonitoringRequired, systemImage: "lock.shield.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.orange)
            Text(l10n.inputMonitoringBannerSubtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Button(l10n.grantInputMonitoring) {
                model.requestInputMonitoringPermission()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassControl(cornerRadius: 12, tint: Color.orange.opacity(0.18))
    }

    private var accessibilityBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(l10n.accessibilityRequired, systemImage: "exclamationmark.triangle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.orange)
            Text(l10n.accessibilityBannerSubtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Button(l10n.openSettingsButton) {
                model.requestAccessibilityPermission()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassControl(cornerRadius: 12, tint: Color.orange.opacity(0.18))
    }

    private var quickControlsCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text(l10n.profileLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(model.status.activeProfileID == "default" ? l10n.allApps : model.status.activeProfileName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 2.5)
                    .liquidGlassCapsule(tint: AppTheme.accent.opacity(0.20))
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("DPI")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(model.status.currentDPI ?? model.config.dpi.value ?? 1000)")
                        .font(.caption.monospacedDigit().weight(.semibold))
                }

                LiquidGlassGroup(spacing: 5) {
                    HStack(spacing: 5) {
                        ForEach([800, 1000, 1600, 2400], id: \.self) { preset in
                            let isSelected = (model.status.currentDPI ?? model.config.dpi.value) == preset
                            Button("\(preset)") {
                                model.setDPI(preset)
                            }
                            .buttonStyle(.plain)
                            .font(.caption2.monospacedDigit().weight(isSelected ? .semibold : .medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5.5)
                            .foregroundStyle(isSelected ? AppTheme.accent : .primary)
                            .liquidGlassCapsule(
                                tint: isSelected ? AppTheme.accent.opacity(0.24) : nil,
                                interactive: true
                            )
                            .disabled(!model.status.connected)
                        }
                    }
                }
            }

            if model.status.supportsSmartShift || !model.status.connected {
                LiquidGlassGroup(spacing: 6) {
                    HStack(spacing: 6) {
                        let isFree = model.status.smartShift?.mode == .freeSpin
                        let ssOn = model.status.smartShift?.autoDisengageEnabled ?? model.config.smartShift.enabled

                        Button {
                            model.switchScrollMode()
                        } label: {
                            Label(isFree ? l10n.freeSpinMode : l10n.ratchetMode, systemImage: isFree ? "wind" : "dial.medium")
                                .font(.caption.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6.5)
                                .liquidGlassCapsule(interactive: true)
                        }
                        .buttonStyle(.plain)
                        .disabled(!model.status.connected)

                        Button {
                            model.toggleSmartShift()
                        } label: {
                            Label(l10n.smartShiftToggleLabel(ssOn), systemImage: "bolt.horizontal")
                                .font(.caption.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6.5)
                                .foregroundStyle(ssOn ? AppTheme.accent : .primary)
                                .liquidGlassCapsule(
                                    tint: ssOn ? AppTheme.accent.opacity(0.24) : nil,
                                    interactive: true
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(!model.status.connected)
                    }
                }
            }
        }
        .padding(12)
        .liquidGlassControl(cornerRadius: 14)
    }

    private var footerActions: some View {
        VStack(spacing: 3) {
            MenuRowButton(title: l10n.menuSettings, systemImage: "slider.horizontal.3", shortcut: "⌘,") {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "settings")
            }

            MenuRowButton(title: l10n.reconnectMouse, systemImage: "arrow.clockwise") {
                model.reconnectMouse()
            }

            Divider()
                .opacity(0.45)
                .padding(.vertical, 3)

            MenuRowButton(title: l10n.menuQuit, systemImage: "power", shortcut: "⌘Q") {
                NSApp.terminate(nil)
            }
        }
    }

    private func batterySymbol(for status: BatteryStatus) -> String {
        if status.isCharging { return "battery.100percent.bolt" }
        switch status.percentage {
        case 76...100: return "battery.100percent"
        case 51...75: return "battery.75percent"
        case 26...50: return "battery.50percent"
        case 11...25: return "battery.25percent"
        default: return "battery.0percent"
        }
    }
}

private struct MenuRowButton: View {
    let title: String
    let systemImage: String
    var shortcut: String? = nil
    let action: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .frame(width: 16)
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.system(size: 13))
                Spacer()
                if let shortcut {
                    Text(shortcut)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .background(hovered ? AppTheme.accentSoft : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}
