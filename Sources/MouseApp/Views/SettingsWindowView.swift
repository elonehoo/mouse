import AppKit
import MouseCore
import SwiftUI

enum TopTab: String, CaseIterable, Identifiable {
    case buttons
    case pointScroll
    case general

    var id: String { rawValue }
}

struct SettingsWindowView: View {
    @Bindable var model: AppModel
    @State private var selectedTab: TopTab = .buttons

    private var l10n: L10n { model.l10n }

    var body: some View {
        ZStack {
            StudioCanvasBackground()

            Group {
                switch selectedTab {
                case .buttons:
                    ButtonsSettingsView(model: model)
                case .pointScroll:
                    PointScrollSettingsView(model: model)
                case .general:
                    GeneralSettingsView(model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(model.status.connected ? AppTheme.accent : .orange)
                        .frame(width: 8, height: 8)

                    Text(model.status.connected ? model.status.deviceName : "MX Master 3S")
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                }
                .padding(.horizontal, 4)
            }

            ToolbarItem(placement: .principal) {
                Picker("", selection: $selectedTab) {
                    Text(l10n.navButtonsTab).tag(TopTab.buttons)
                    Text(l10n.navPointScrollTab).tag(TopTab.pointScroll)
                    Text(l10n.navGeneralTab).tag(TopTab.general)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 300)
            }

            ToolbarItem(placement: .primaryAction) {
                if let batt = model.status.battery {
                    HStack(spacing: 5) {
                        Image(systemName: batt.isCharging ? "battery.100percent.bolt" : "battery.75percent")
                            .font(.system(size: 12))
                            .foregroundStyle(batt.percentage <= 15 ? .red : AppTheme.accent)
                        Text("\(batt.percentage)%")
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    }
                    .padding(.horizontal, 6)
                } else if !model.status.connected {
                    Text(model.isInputMonitoringGranted ? l10n.waiting : l10n.needsInputMonitoring)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 6)
                }
            }
        }
        .tint(AppTheme.accent)
        .onAppear {
            model.refreshDiagnostics()
        }
    }
}
