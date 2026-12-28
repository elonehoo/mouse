import AppKit
import MouseCore
import SwiftUI

struct ShortcutRecorderSheet: View {
    let buttonTitle: String
    let initialExpression: String
    let l10n: L10n
    let onSave: (String) -> Void
    let onCancel: () -> Void

    @State private var recordedExpression: String
    @State private var manualText: String
    @State private var isRecording: Bool = true
    @State private var eventMonitor: Any?

    init(
        buttonTitle: String,
        initialExpression: String,
        l10n: L10n,
        onSave: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.buttonTitle = buttonTitle
        self.initialExpression = initialExpression
        self.l10n = l10n
        self.onSave = onSave
        self.onCancel = onCancel
        _recordedExpression = State(initialValue: initialExpression)
        _manualText = State(initialValue: initialExpression)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(l10n.shortcutSheetTitle(buttonTitle))
                .font(.headline)

            Picker("", selection: $isRecording) {
                Text(l10n.recordKeysMode).tag(true)
                Text(l10n.typeManuallyMode).tag(false)
            }
            .labelsHidden()
            .pickerStyle(.segmented)

            if isRecording {
                VStack(spacing: 8) {
                    Text(recordedExpression.isEmpty ? l10n.pressShortcutPlaceholder : recordedExpression)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(recordedExpression.isEmpty ? .secondary : .primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(AppTheme.accentSoft)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .strokeBorder(AppTheme.accent.opacity(0.55), lineWidth: 1.5)
                                )
                        )
                    Text(l10n.shortcutExampleHint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    TextField("Cmd+Shift+P", text: $manualText)
                        .textFieldStyle(.roundedBorder)
                    let valid = KeyCombo.parse(manualText) != nil
                    Text(valid ? l10n.validShortcut : l10n.invalidShortcutHint)
                        .font(.caption)
                        .foregroundStyle(valid ? AppTheme.accent : .secondary)
                }
            }

            HStack {
                Button(l10n.clearButton) {
                    recordedExpression = ""
                    manualText = ""
                }
                Spacer()
                Button(l10n.cancelButton, role: .cancel) {
                    onCancel()
                }
                Button(l10n.saveButton) {
                    let chosen = isRecording ? recordedExpression : manualText
                    onSave(chosen)
                }
                .buttonStyle(.borderedProminent)
                .disabled(KeyCombo.parse(isRecording ? recordedExpression : manualText) == nil)
            }
        }
        .padding(20)
        .frame(width: 390)
        .onAppear {
            installMonitor()
        }
        .onDisappear {
            removeMonitor()
        }
    }

    private func installMonitor() {
        removeMonitor()
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard isRecording else { return event }
            if event.keyCode == 53 && event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty {
                onCancel()
                return nil
            }
            if let formatted = Self.formatEvent(event) {
                recordedExpression = formatted
                manualText = formatted
                return nil
            }
            return event
        }
    }

    private func removeMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    private static func formatEvent(_ event: NSEvent) -> String? {
        guard let keyToken = keyName(for: event) else { return nil }
        let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])
        var parts: [String] = []
        if mods.contains(.control) { parts.append("Ctrl") }
        if mods.contains(.option) { parts.append("Opt") }
        if mods.contains(.shift) { parts.append("Shift") }
        if mods.contains(.command) { parts.append("Cmd") }
        parts.append(keyToken)
        let candidate = parts.joined(separator: "+")
        return KeyCombo.parse(candidate) != nil ? candidate : nil
    }

    private static func keyName(for event: NSEvent) -> String? {
        switch event.keyCode {
        case 0x24: return "Return"
        case 0x30: return "Tab"
        case 0x31: return "Space"
        case 0x33: return "Backspace"
        case 0x35: return "Escape"
        case 0x75: return "ForwardDelete"
        case 0x7B: return "Left"
        case 0x7C: return "Right"
        case 0x7D: return "Down"
        case 0x7E: return "Up"
        case 0x73: return "Home"
        case 0x77: return "End"
        case 0x74: return "PageUp"
        case 0x79: return "PageDown"
        case 0x7A: return "F1"
        case 0x78: return "F2"
        case 0x63: return "F3"
        case 0x76: return "F4"
        case 0x60: return "F5"
        case 0x61: return "F6"
        case 0x62: return "F7"
        case 0x64: return "F8"
        case 0x65: return "F9"
        case 0x6D: return "F10"
        case 0x67: return "F11"
        case 0x6F: return "F12"
        default:
            guard let chars = event.charactersIgnoringModifiers?.trimmingCharacters(in: .whitespacesAndNewlines),
                  chars.count == 1
            else {
                return nil
            }
            return chars.uppercased()
        }
    }
}
