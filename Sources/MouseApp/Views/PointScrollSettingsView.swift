import MouseCore
import SwiftUI

struct PointScrollSettingsView: View {
    @Bindable var model: AppModel
    @State private var dpiDraft: Double = 1000

    private var l10n: L10n { model.l10n }
    private let quickDPIPresets = [400, 800, 1000, 1200, 1600, 2400, 4000, 8000, 12000, 16000]

    var body: some View {
        ScrollView {
            LiquidGlassGroup(spacing: 18) {
                VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(l10n.pointScrollTitle)
                        .font(.system(size: 20, weight: .bold))
                    Text(l10n.pointScrollSubtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                // 1. DPI Card
                SettingsCard(
                    title: l10n.dpiCardTitle,
                    subtitle: l10n.dpiCardSubtitle
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Text("\(model.status.dpiMin)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Slider(
                                value: $dpiDraft,
                                in: Double(model.status.dpiMin)...Double(max(model.status.dpiMin + 50, model.status.dpiMax)),
                                step: 50
                            ) { editing in
                                if !editing {
                                    model.setDPI(Int(dpiDraft))
                                }
                            }
                            Text("\(model.status.dpiMax)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)

                            Text("\(Int(dpiDraft)) DPI")
                                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                .foregroundStyle(AppTheme.accent)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .liquidGlassCapsule(tint: AppTheme.accent.opacity(0.22))
                        }

                        LiquidGlassGroup(spacing: 6) {
                            HStack(spacing: 7) {
                                Text(l10n.presetsLabel)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                ForEach(quickDPIPresets.filter { $0 >= model.status.dpiMin && $0 <= model.status.dpiMax }, id: \.self) { preset in
                                    let selected = Int(dpiDraft) == preset
                                    Button("\(preset)") {
                                        dpiDraft = Double(preset)
                                        model.setDPI(preset)
                                    }
                                    .buttonStyle(.plain)
                                    .font(.system(size: 11.5, weight: selected ? .semibold : .medium).monospacedDigit())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .foregroundStyle(selected ? AppTheme.accent : .primary)
                                    .liquidGlassCapsule(
                                        tint: selected ? AppTheme.accent.opacity(0.24) : nil,
                                        interactive: true
                                    )
                                }
                            }
                        }
                    }
                    .disabled(!model.status.connected || !model.status.supportsAdjustableDPI)
                }

                // 2. Scroll Wheel & SmartShift Card
                SettingsCard(
                    title: l10n.wheelCardTitle,
                    subtitle: l10n.wheelCardSubtitle
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        LiquidGlassGroup(spacing: 10) {
                            HStack(spacing: 10) {
                                modePill(
                                    title: l10n.ratchetMode,
                                    icon: "dial.medium",
                                    isSelected: !model.config.smartShift.enabled && model.config.smartShift.mode == .ratchet
                                ) {
                                    var updated = model.config.smartShift
                                    updated.enabled = false
                                    updated.mode = .ratchet
                                    model.updateSmartShift(updated)
                                }

                                modePill(
                                    title: l10n.freeSpinMode,
                                    icon: "wind",
                                    isSelected: !model.config.smartShift.enabled && model.config.smartShift.mode == .freeSpin
                                ) {
                                    var updated = model.config.smartShift
                                    updated.enabled = false
                                    updated.mode = .freeSpin
                                    model.updateSmartShift(updated)
                                }

                                modePill(
                                    title: l10n.autoSmartShift,
                                    icon: "bolt.horizontal",
                                    isSelected: model.config.smartShift.enabled
                                ) {
                                    var updated = model.config.smartShift
                                    updated.enabled = true
                                    updated.mode = .ratchet
                                    model.updateSmartShift(updated)
                                }
                            }
                        }

                        if model.config.smartShift.enabled {
                            HStack(spacing: 12) {
                                Text(l10n.autoDisengageSensitivity)
                                    .font(.system(size: 13))
                                Slider(
                                    value: Binding(
                                        get: { Double(model.config.smartShift.threshold) },
                                        set: { val in
                                            var updated = model.config.smartShift
                                            updated.threshold = Int(val.rounded())
                                            model.updateSmartShift(updated)
                                        }
                                    ),
                                    in: 1...50,
                                    step: 1
                                )
                                Text("\(model.config.smartShift.threshold)")
                                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(AppTheme.accent)
                                    .frame(width: 30, alignment: .trailing)
                            }
                            .padding(12)
                            .background(AppTheme.subtleFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }

                        if model.status.supportsScrollForce {
                            HStack(spacing: 12) {
                                Text(l10n.ratchetScrollForce)
                                    .font(.system(size: 13))
                                Slider(
                                    value: Binding(
                                        get: { Double(model.config.smartShift.scrollForce) },
                                        set: { val in
                                            var updated = model.config.smartShift
                                            updated.scrollForce = Int(val.rounded())
                                            model.updateSmartShift(updated)
                                        }
                                    ),
                                    in: 1...100,
                                    step: 5
                                )
                                Text("\(model.config.smartShift.scrollForce)%")
                                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(AppTheme.accent)
                                    .frame(width: 40, alignment: .trailing)
                            }
                            .padding(12)
                            .background(AppTheme.subtleFill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                    }
                    .disabled(!model.status.connected || !model.status.supportsSmartShift)
                }

                // 3. Scroll Direction Card
                SettingsCard(
                    title: l10n.scrollDirectionTitle,
                    subtitle: l10n.scrollDirectionSubtitle
                ) {
                    VStack(spacing: 10) {
                        toggleRow(
                            title: l10n.invertVerticalTitle,
                            subtitle: l10n.invertVerticalSubtitle,
                            isOn: Binding(
                                get: { model.config.scroll.invertVertical },
                                set: {
                                    model.config.scroll.invertVertical = $0
                                    model.saveAndApplyConfig()
                                }
                            )
                        )
                        toggleRow(
                            title: l10n.invertHorizontalTitle,
                            subtitle: l10n.invertHorizontalSubtitle,
                            isOn: Binding(
                                get: { model.config.scroll.invertHorizontal },
                                set: {
                                    model.config.scroll.invertHorizontal = $0
                                    model.saveAndApplyConfig()
                                }
                            )
                        )
                        toggleRow(
                            title: l10n.ignoreTrackpadTitle,
                            subtitle: l10n.ignoreTrackpadSubtitle,
                            isOn: Binding(
                                get: { model.config.scroll.ignoreTrackpad },
                                set: {
                                    model.config.scroll.ignoreTrackpad = $0
                                    model.saveAndApplyConfig()
                                }
                            )
                        )
                        toggleRow(
                            title: l10n.shiftWheelTitle,
                            subtitle: l10n.shiftWheelSubtitle,
                            isOn: Binding(
                                get: { model.config.scroll.shiftWheelHorizontalScroll },
                                set: {
                                    model.config.scroll.shiftWheelHorizontalScroll = $0
                                    model.saveAndApplyConfig()
                                }
                            )
                        )
                        toggleRow(
                            title: l10n.preferFirmwareInvertTitle,
                            subtitle: l10n.preferFirmwareInvertSubtitle,
                            isOn: Binding(
                                get: { model.config.scroll.preferFirmwareInvert },
                                set: {
                                    model.config.scroll.preferFirmwareInvert = $0
                                    model.saveAndApplyConfig()
                                }
                            )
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
            dpiDraft = Double(model.status.currentDPI ?? model.config.dpi.value ?? 1000)
        }
        .onChange(of: model.status.currentDPI) { _, newValue in
            if let newValue {
                dpiDraft = Double(newValue)
            }
        }
    }

    private func modePill(title: String, icon: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .foregroundStyle(isSelected ? AppTheme.accent : .primary)
            .liquidGlassCapsule(
                tint: isSelected ? AppTheme.accent.opacity(0.24) : nil,
                interactive: true
            )
        }
        .buttonStyle(.plain)
    }

    private func toggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(AppTheme.subtleFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
