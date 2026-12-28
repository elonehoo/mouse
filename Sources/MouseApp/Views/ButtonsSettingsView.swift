import AppKit
import MouseCore
import SwiftUI
import UniformTypeIdentifiers

struct ButtonsSettingsView: View {
    @Bindable var model: AppModel

    @State private var selectedProfileID: String = "default"
    @State private var selectedSlot: DiagramControlSlot = .gesture
    @State private var recordingTarget: (key: MouseButtonKey, title: String, initial: String)?
    @State private var cachedRunningApps: [(name: String, bundleID: String)] = []

    private var l10n: L10n { model.l10n }

    private var selectedProfile: MouseProfile {
        model.config.profiles.first(where: { $0.id == selectedProfileID }) ?? model.config.defaultProfile
    }

    private let quickChipActions: [MouseAction] = [
        .none,
        .missionControl,
        .showDesktop,
        .appExpose,
        .spaceLeft,
        .spaceRight,
        .browserBack,
        .browserForward,
        .switchScrollMode,
        .copy,
        .paste,
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !model.isInputMonitoringGranted {
                    permissionBanner(
                        icon: "lock.shield.fill",
                        title: l10n.inputMonitoringBannerTitle,
                        subtitle: l10n.inputMonitoringBannerSubtitle,
                        buttonTitle: l10n.grantInputMonitoring
                    ) {
                        model.requestInputMonitoringPermission()
                    }
                }

                if !model.isAccessibilityTrusted {
                    permissionBanner(
                        icon: "exclamationmark.triangle.fill",
                        title: l10n.accessibilityBannerTitle,
                        subtitle: l10n.accessibilityBannerSubtitle,
                        buttonTitle: l10n.openSettingsButton
                    ) {
                        model.requestAccessibilityPermission()
                    }
                }

                // Compact horizontal Liquid Glass Profile switcher bar
                profileBar

                // Centered full-width 3D Mouse Stage (or adaptive grid for non-MX-Master models)
                MouseDiagramView(
                    selectedSlot: $selectedSlot,
                    profile: selectedProfile,
                    gestureSwipesEnabled: model.config.gesture.enabled,
                    deviceFamily: model.status.deviceFamily,
                    supportedSlots: model.status.supportedSlots,
                    l10n: l10n
                )

                // Spacious Liquid Glass Action Editor
                actionEditorCard
            }
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
            .padding(.vertical, 18)
        }
        .onAppear {
            if !model.config.profiles.contains(where: { $0.id == selectedProfileID }) {
                selectedProfileID = model.config.defaultProfile.id
            }
            ensureSelectedSlotSupported()
            cachedRunningApps = runningAppSuggestions()
        }
        .onChange(of: model.status.supportedSlots) { _, _ in
            ensureSelectedSlotSupported()
        }
        .sheet(isPresented: Binding(
            get: { recordingTarget != nil },
            set: { if !$0 { recordingTarget = nil } }
        )) {
            if let target = recordingTarget {
                ShortcutRecorderSheet(
                    buttonTitle: target.title,
                    initialExpression: target.initial,
                    l10n: l10n,
                    onSave: { expr in
                        model.setAction(.customShortcut(expr), profileID: selectedProfile.id, key: target.key)
                        recordingTarget = nil
                    },
                    onCancel: {
                        recordingTarget = nil
                    }
                )
            }
        }
    }

    // MARK: - Horizontal Profile Bar

    private var profileBar: some View {
        HStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                LiquidGlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach(model.config.profiles, id: \.id) { profile in
                            let isSelected = profile.id == selectedProfile.id
                            let isLiveActive = profile.id == model.status.activeProfileID

                            Button {
                                withAnimation(.snappy(duration: 0.18)) {
                                    selectedProfileID = profile.id
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    profileIcon(for: profile)
                                    Text(profile.apps.isEmpty ? l10n.allApps : profile.name)
                                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                                        .lineLimit(1)
                                    if isLiveActive {
                                        Circle()
                                            .fill(AppTheme.accent)
                                            .frame(width: 6, height: 6)
                                            .help(l10n.activeProfileTooltip)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .foregroundStyle(isSelected ? AppTheme.accent : .primary)
                                .liquidGlassCapsule(
                                    tint: isSelected ? AppTheme.accent.opacity(0.24) : nil,
                                    interactive: true
                                )
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button(l10n.resetMappingsToDefault) {
                                    model.resetProfileMappings(id: profile.id)
                                }
                                if profile.id != "default" && !profile.apps.isEmpty {
                                    Divider()
                                    Button(l10n.deleteProfile, role: .destructive) {
                                        let id = profile.id
                                        selectedProfileID = model.config.defaultProfile.id
                                        model.deleteProfile(id: id)
                                    }
                                }
                            }
                        }

                        Menu {
                            Button(l10n.chooseApplication) {
                                pickApplicationForNewProfile()
                            }
                            if !cachedRunningApps.isEmpty {
                                Divider()
                                Section(l10n.runningApps) {
                                    ForEach(cachedRunningApps, id: \.bundleID) { app in
                                        Button(app.name) {
                                            selectedProfileID = model.addProfile(name: app.name, appBundleID: app.bundleID)
                                            cachedRunningApps = runningAppSuggestions()
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "plus")
                                    .font(.system(size: 11, weight: .bold))
                                Text(l10n.addAppProfile)
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .foregroundStyle(.secondary)
                            .liquidGlassCapsule(interactive: true)
                        }
                        .buttonStyle(.plain)
                        .menuIndicator(.hidden)
                    }
                    .padding(.vertical, 2)
                }
            }

            if selectedProfile.id != "default" && !selectedProfile.apps.isEmpty {
                Button(role: .destructive) {
                    let id = selectedProfile.id
                    selectedProfileID = model.config.defaultProfile.id
                    model.deleteProfile(id: id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12))
                        .frame(width: 28, height: 28)
                        .liquidGlassCapsule(interactive: true)
                }
                .buttonStyle(.plain)
                .help(l10n.deleteProfile)
            }
        }
    }

    @ViewBuilder
    private func profileIcon(for profile: MouseProfile) -> some View {
        if let bundleID = profile.apps.first, let icon = AppTheme.appIcon(forBundleID: bundleID) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: 15, height: 15)
        } else {
            Image(systemName: profile.apps.isEmpty ? "globe" : "app.fill")
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.accent)
        }
    }

    // MARK: - Banners & Action Editor

    private func permissionBanner(
        icon: String,
        title: String,
        subtitle: String,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(buttonTitle, action: action)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .liquidGlassControl(cornerRadius: 12, tint: Color.orange.opacity(0.18))
    }

    private var actionEditorCard: some View {
        SettingsCard(
            title: l10n.controlTitle(selectedSlot),
            subtitle: l10n.editorSubtitle(selectedSlot)
        ) {
            switch selectedSlot {
            case .thumbWheel:
                HStack(spacing: 16) {
                    nativeActionPicker(label: l10n.scrollLeftLabel, key: .hScrollLeft)
                    nativeActionPicker(label: l10n.scrollRightLabel, key: .hScrollRight)
                }

            case .gesture:
                nativeActionPicker(label: l10n.tapActionLabel, key: .gesture)

                Divider()
                    .opacity(0.45)

                HStack {
                    Toggle(l10n.enableHoldSwipes, isOn: Binding(
                        get: { model.config.gesture.enabled },
                        set: {
                            model.config.gesture.enabled = $0
                            model.saveAndApplyConfig()
                        }
                    ))
                    .toggleStyle(.switch)
                    .font(.system(size: 13, weight: .medium))

                    Spacer()

                    if model.config.gesture.enabled {
                        HStack(spacing: 8) {
                            Text(l10n.thresholdLabel)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Slider(
                                value: Binding(
                                    get: { model.config.gesture.threshold },
                                    set: {
                                        model.config.gesture.threshold = $0.rounded()
                                        model.saveAndApplyConfig()
                                    }
                                ),
                                in: 20...140,
                                step: 5
                            )
                            .frame(width: 140)
                            Text("\(Int(model.config.gesture.threshold)) px")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 42, alignment: .trailing)
                        }
                    }
                }

                if model.config.gesture.enabled {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 12) {
                        nativeActionPicker(label: l10n.swipeUpLabel, key: .gestureSwipeUp)
                        nativeActionPicker(label: l10n.swipeDownLabel, key: .gestureSwipeDown)
                        nativeActionPicker(label: l10n.swipeLeftLabel, key: .gestureSwipeLeft)
                        nativeActionPicker(label: l10n.swipeRightLabel, key: .gestureSwipeRight)
                    }
                }

            default:
                nativeActionPicker(label: l10n.assignedActionLabel, key: selectedSlot.primaryButtonKey)

                VStack(alignment: .leading, spacing: 8) {
                    Text(l10n.quickPresetsHeading)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                    FlowChipsView(
                        actions: quickChipActions,
                        selected: model.bindingForAction(profileID: selectedProfile.id, key: selectedSlot.primaryButtonKey),
                        l10n: l10n
                    ) { chosen in
                        model.setAction(chosen, profileID: selectedProfile.id, key: selectedSlot.primaryButtonKey)
                    }
                }
            }
        }
    }

    private func nativeActionPicker(label: String, key: MouseButtonKey) -> some View {
        let current = model.bindingForAction(profileID: selectedProfile.id, key: key)
        let binding = Binding<String>(
            get: { current.identifier },
            set: { newID in
                model.setAction(MouseAction(identifier: newID), profileID: selectedProfile.id, key: key)
            }
        )

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(l10n.recordShortcut) {
                    let existing: String
                    if case let .customShortcut(combo) = current {
                        existing = combo
                    } else {
                        existing = ""
                    }
                    recordingTarget = (key, label, existing)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AppTheme.accent)
            }

            Picker("", selection: binding) {
                if case .customShortcut = current {
                    Text(l10n.actionName(current)).tag(current.identifier)
                    Divider()
                }
                ForEach(MouseAction.Category.allCases.filter { $0 != .custom }, id: \.self) { category in
                    let items = MouseAction.allBuiltIn.filter { $0.category == category }
                    if !items.isEmpty {
                        Section(l10n.categoryName(category)) {
                            ForEach(items, id: \.identifier) { action in
                                Text(l10n.actionName(action)).tag(action.identifier)
                            }
                        }
                    }
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - App Pickers

    private func ensureSelectedSlotSupported() {
        let allowed = model.status.supportedSlots.map(DiagramControlSlot.init(logical:))
        if !allowed.isEmpty && !allowed.contains(selectedSlot) {
            selectedSlot = allowed[0]
        }
    }

    private func pickApplicationForNewProfile() {
        let panel = NSOpenPanel()
        panel.title = l10n.selectAppPanelTitle
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url, let bundle = Bundle(url: url) {
            let bundleID = bundle.bundleIdentifier ?? url.deletingPathExtension().lastPathComponent.lowercased()
            let displayName = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
                ?? url.deletingPathExtension().lastPathComponent
            selectedProfileID = model.addProfile(name: displayName, appBundleID: bundleID)
            cachedRunningApps = runningAppSuggestions()
        }
    }

    private func runningAppSuggestions() -> [(name: String, bundleID: String)] {
        let existingIDs = Set(model.config.profiles.flatMap { $0.apps.map { $0.lowercased() } })
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app -> (String, String)? in
                guard let id = app.bundleIdentifier?.lowercased(),
                      let name = app.localizedName,
                      !existingIDs.contains(id),
                      seen.insert(id).inserted
                else { return nil }
                return (name, id)
            }
            .sorted { $0.0.localizedCaseInsensitiveCompare($1.0) == .orderedAscending }
    }
}

private struct FlowChipsView: View {
    let actions: [MouseAction]
    let selected: MouseAction
    let l10n: L10n
    let onSelect: (MouseAction) -> Void

    var body: some View {
        LiquidGlassGroup(spacing: 6) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 7)], alignment: .leading, spacing: 7) {
                ForEach(actions, id: \.identifier) { action in
                    let isSelected = action == selected
                    Button {
                        onSelect(action)
                    } label: {
                        Text(l10n.shortActionName(action))
                            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(isSelected ? AppTheme.accent : .primary)
                            .liquidGlassCapsule(
                                tint: isSelected ? AppTheme.accent.opacity(0.24) : nil,
                                interactive: true
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
