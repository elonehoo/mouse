import MouseCore
import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var model: AppModel
    @State private var importMessage: String?

    private var l10n: L10n { model.l10n }

    var body: some View {
        ScrollView {
            LiquidGlassGroup(spacing: 18) {
                VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(l10n.generalTitle)
                        .font(.system(size: 20, weight: .bold))
                    Text(l10n.generalSubtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                // 1. Language Card
                SettingsCard(
                    title: l10n.languageCardTitle,
                    subtitle: l10n.languageCardSubtitle
                ) {
                    LiquidGlassGroup(spacing: 8) {
                        HStack(spacing: 8) {
                            ForEach(AppLanguage.allCases, id: \.self) { option in
                                let selected = model.config.language == option
                                Button {
                                    withAnimation(.snappy(duration: 0.16)) {
                                        model.setLanguage(option)
                                    }
                                } label: {
                                    Text(l10n.languageOptionLabel(option))
                                        .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 7)
                                        .foregroundStyle(selected ? AppTheme.accent : .primary)
                                        .liquidGlassCapsule(
                                            tint: selected ? AppTheme.accent.opacity(0.24) : nil,
                                            interactive: true
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // 2. Startup & Permissions
                SettingsCard(
                    title: l10n.startupPermissionsTitle,
                    subtitle: l10n.startupPermissionsSubtitle
                ) {
                    VStack(spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.startAtLoginTitle)
                                    .font(.system(size: 13, weight: .medium))
                                Text(l10n.startAtLoginSubtitle)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { model.loginItemEnabled },
                                set: { model.setLoginItem(enabled: $0) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(AppTheme.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        if let err = model.loginItemError {
                            Text(err)
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        HStack {
                            HStack(spacing: 8) {
                                Image(systemName: model.isAccessibilityTrusted ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                                    .foregroundStyle(model.isAccessibilityTrusted ? AppTheme.accent : .orange)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(model.isAccessibilityTrusted ? l10n.accessibilityGranted : l10n.accessibilityRequired)
                                        .font(.system(size: 13, weight: .medium))
                                    Text(l10n.accessibilityDesc)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if !model.isAccessibilityTrusted {
                                Button(l10n.openSettingsButton) {
                                    model.requestAccessibilityPermission()
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(AppTheme.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        HStack {
                            HStack(spacing: 8) {
                                Image(systemName: model.isInputMonitoringGranted ? "checkmark.shield.fill" : "lock.shield.fill")
                                    .foregroundStyle(model.isInputMonitoringGranted ? AppTheme.accent : .orange)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(model.isInputMonitoringGranted ? l10n.inputMonitoringGranted : l10n.inputMonitoringRequired)
                                        .font(.system(size: 13, weight: .medium))
                                    Text(l10n.inputMonitoringDesc)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if !model.isInputMonitoringGranted {
                                Button(l10n.openSettingsButton) {
                                    model.requestInputMonitoringPermission()
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(AppTheme.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }

                // 3. Configuration & Migration
                SettingsCard(
                    title: l10n.configCardTitle,
                    subtitle: l10n.configCardSubtitle
                ) {
                    VStack(spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.configFileLabel)
                                    .font(.system(size: 13, weight: .medium))
                                Text(MouseConfig.defaultConfigURL.path)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Button(l10n.revealInFinder) {
                                model.revealConfigInFinder()
                            }
                            .controlSize(.small)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(AppTheme.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.importFromMouserTitle)
                                    .font(.system(size: 13, weight: .medium))
                                Text(l10n.importFromMouserSubtitle)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(l10n.importButton) {
                                importMessage = model.importFromMouserIfAvailable()
                            }
                            .controlSize(.small)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(AppTheme.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        if let importMessage {
                            Text(importMessage)
                                .font(.caption)
                                .foregroundStyle(AppTheme.accent)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }

                // 4. Hardware & Memory Diagnostics
                SettingsCard(
                    title: l10n.diagnosticsCardTitle,
                    subtitle: l10n.diagnosticsCardSubtitle
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            metricTile(label: l10n.metricDevice, value: model.status.connected ? model.status.deviceName : l10n.notConnected)
                            metricTile(
                                label: l10n.metricMemory,
                                value: model.status.memoryMB.map { String(format: "%.2f MB", $0) } ?? "—"
                            )
                            metricTile(
                                label: l10n.metricTransport,
                                value: model.status.productID.map { String(format: "0x%04X · %@", $0, model.status.transport) } ?? "—"
                            )
                            metricTile(
                                label: l10n.metricActiveProfile,
                                value: model.status.activeProfileID == "default" ? l10n.allApps : model.status.activeProfileName
                            )
                        }

                        if !model.status.discoveredFeatures.isEmpty {
                            Text("\(l10n.hidppFeaturesPrefix): \(model.status.discoveredFeatures.map(\.displayName).joined(separator: " · "))")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }

                        HStack(spacing: 10) {
                            Button(l10n.refreshStats) {
                                model.refreshDiagnostics()
                            }
                            Button(l10n.reconnectMouse) {
                                model.reconnectMouse()
                            }
                            Spacer()
                            Button(l10n.clearLog) {
                                model.clearLogs()
                            }
                            .disabled(model.recentLogs.isEmpty)
                        }

                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 3) {
                                if model.recentLogs.isEmpty {
                                    Text(l10n.noActivityLogged)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.tertiary)
                                } else {
                                    ForEach(Array(model.recentLogs.enumerated()), id: \.offset) { _, line in
                                        Text(line)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .textSelection(.enabled)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                        }
                        .frame(height: 135)
                        .background(AppTheme.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                        )
                    }
                }
            }
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
            }
        }
        .onAppear {
            model.refreshDiagnostics()
        }
    }

    private func metricTile(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.tertiary)
            Text(value)
                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.subtleFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}
