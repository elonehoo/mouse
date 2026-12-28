import AppKit
import CoreGraphics
import Darwin
import Foundation

public enum MouseEventMarker {
    public static let scrollInvert: Int64 = 0x4D4F5553
    public static let injected: Int64 = 0x4D4F5554
    public static let shiftWheelHScroll: Int64 = 0x4D4F5556
}

public enum MouseAction: Equatable, Sendable {
    case none

    // Navigation & macOS Window Management
    case cmdTab
    case cmdShiftTab
    case missionControl
    case appExpose
    case showDesktop
    case launchpad
    case spaceLeft
    case spaceRight
    case pageUp
    case pageDown
    case home
    case end

    // Browser
    case browserBack
    case browserForward
    case closeTab
    case newTab
    case nextTab
    case prevTab

    // Editing
    case copy
    case paste
    case cut
    case undo
    case redo
    case selectAll
    case save
    case find

    // Media
    case volumeUp
    case volumeDown
    case volumeMute
    case playPause
    case nextTrack
    case prevTrack

    // Zoom
    case zoomIn
    case zoomOut

    // Mouse buttons
    case mouseLeftClick
    case mouseRightClick
    case mouseMiddleClick
    case mouseBackClick
    case mouseForwardClick

    // Device control (handled by MouseEngine)
    case switchScrollMode
    case toggleSmartShift
    case cycleDPI

    // Custom shortcut, e.g. "custom:Cmd+Shift+P"
    case customShortcut(String)

    public init(identifier: String) {
        let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("custom:") {
            let combo = String(trimmed.dropFirst("custom:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            self = combo.isEmpty ? .none : .customShortcut(combo)
            return
        }

        switch trimmed.lowercased() {
        case "", "none", "pass_through": self = .none
        case "cmd_tab", "alt_tab": self = .cmdTab
        case "cmd_shift_tab", "alt_shift_tab": self = .cmdShiftTab
        case "mission_control", "task_view": self = .missionControl
        case "app_expose": self = .appExpose
        case "show_desktop", "win_d": self = .showDesktop
        case "launchpad": self = .launchpad
        case "space_left": self = .spaceLeft
        case "space_right": self = .spaceRight
        case "page_up": self = .pageUp
        case "page_down": self = .pageDown
        case "home": self = .home
        case "end": self = .end
        case "browser_back": self = .browserBack
        case "browser_forward": self = .browserForward
        case "close_tab": self = .closeTab
        case "new_tab": self = .newTab
        case "next_tab": self = .nextTab
        case "prev_tab": self = .prevTab
        case "copy": self = .copy
        case "paste": self = .paste
        case "cut": self = .cut
        case "undo": self = .undo
        case "redo": self = .redo
        case "select_all": self = .selectAll
        case "save": self = .save
        case "find": self = .find
        case "volume_up": self = .volumeUp
        case "volume_down": self = .volumeDown
        case "volume_mute": self = .volumeMute
        case "play_pause": self = .playPause
        case "next_track": self = .nextTrack
        case "prev_track": self = .prevTrack
        case "zoom_in": self = .zoomIn
        case "zoom_out": self = .zoomOut
        case "mouse_left_click": self = .mouseLeftClick
        case "mouse_right_click": self = .mouseRightClick
        case "mouse_middle_click": self = .mouseMiddleClick
        case "mouse_back_click": self = .mouseBackClick
        case "mouse_forward_click": self = .mouseForwardClick
        case "switch_scroll_mode": self = .switchScrollMode
        case "toggle_smart_shift": self = .toggleSmartShift
        case "cycle_dpi": self = .cycleDPI
        default: self = .none
        }
    }

    public var identifier: String {
        switch self {
        case .none: "none"
        case .cmdTab: "cmd_tab"
        case .cmdShiftTab: "cmd_shift_tab"
        case .missionControl: "mission_control"
        case .appExpose: "app_expose"
        case .showDesktop: "show_desktop"
        case .launchpad: "launchpad"
        case .spaceLeft: "space_left"
        case .spaceRight: "space_right"
        case .pageUp: "page_up"
        case .pageDown: "page_down"
        case .home: "home"
        case .end: "end"
        case .browserBack: "browser_back"
        case .browserForward: "browser_forward"
        case .closeTab: "close_tab"
        case .newTab: "new_tab"
        case .nextTab: "next_tab"
        case .prevTab: "prev_tab"
        case .copy: "copy"
        case .paste: "paste"
        case .cut: "cut"
        case .undo: "undo"
        case .redo: "redo"
        case .selectAll: "select_all"
        case .save: "save"
        case .find: "find"
        case .volumeUp: "volume_up"
        case .volumeDown: "volume_down"
        case .volumeMute: "volume_mute"
        case .playPause: "play_pause"
        case .nextTrack: "next_track"
        case .prevTrack: "prev_track"
        case .zoomIn: "zoom_in"
        case .zoomOut: "zoom_out"
        case .mouseLeftClick: "mouse_left_click"
        case .mouseRightClick: "mouse_right_click"
        case .mouseMiddleClick: "mouse_middle_click"
        case .mouseBackClick: "mouse_back_click"
        case .mouseForwardClick: "mouse_forward_click"
        case .switchScrollMode: "switch_scroll_mode"
        case .toggleSmartShift: "toggle_smart_shift"
        case .cycleDPI: "cycle_dpi"
        case let .customShortcut(combo): "custom:\(combo)"
        }
    }

    public var isMouseButtonAction: Bool {
        switch self {
        case .mouseLeftClick, .mouseRightClick, .mouseMiddleClick, .mouseBackClick, .mouseForwardClick:
            return true
        default:
            return false
        }
    }

    public enum Category: String, CaseIterable, Sendable {
        case passThrough = "Pass-Through"
        case navigation = "Navigation & macOS"
        case browser = "Browser"
        case editing = "Editing"
        case media = "Media & Zoom"
        case device = "Scroll & Device"
        case mouse = "Mouse Buttons"
        case custom = "Custom Shortcut"
    }

    public var category: Category {
        switch self {
        case .none: .passThrough
        case .cmdTab, .cmdShiftTab, .missionControl, .appExpose, .showDesktop, .launchpad,
             .spaceLeft, .spaceRight, .pageUp, .pageDown, .home, .end:
            .navigation
        case .browserBack, .browserForward, .closeTab, .newTab, .nextTab, .prevTab:
            .browser
        case .copy, .paste, .cut, .undo, .redo, .selectAll, .save, .find:
            .editing
        case .volumeUp, .volumeDown, .volumeMute, .playPause, .nextTrack, .prevTrack, .zoomIn, .zoomOut:
            .media
        case .switchScrollMode, .toggleSmartShift, .cycleDPI:
            .device
        case .mouseLeftClick, .mouseRightClick, .mouseMiddleClick, .mouseBackClick, .mouseForwardClick:
            .mouse
        case .customShortcut:
            .custom
        }
    }

    public var displayName: String {
        switch self {
        case .none: "Do Nothing (Pass-through)"
        case .cmdTab: "Cmd + Tab (Switch App)"
        case .cmdShiftTab: "Cmd + Shift + Tab (Reverse Switch)"
        case .missionControl: "Mission Control"
        case .appExpose: "App Exposé"
        case .showDesktop: "Show Desktop"
        case .launchpad: "Launchpad"
        case .spaceLeft: "Previous Desktop (Space Left)"
        case .spaceRight: "Next Desktop (Space Right)"
        case .pageUp: "Page Up"
        case .pageDown: "Page Down"
        case .home: "Home"
        case .end: "End"
        case .browserBack: "Browser Back (Cmd+[)"
        case .browserForward: "Browser Forward (Cmd+])"
        case .closeTab: "Close Tab (Cmd+W)"
        case .newTab: "New Tab (Cmd+T)"
        case .nextTab: "Next Tab (Cmd+Shift+])"
        case .prevTab: "Previous Tab (Cmd+Shift+[)"
        case .copy: "Copy (Cmd+C)"
        case .paste: "Paste (Cmd+V)"
        case .cut: "Cut (Cmd+X)"
        case .undo: "Undo (Cmd+Z)"
        case .redo: "Redo (Cmd+Shift+Z)"
        case .selectAll: "Select All (Cmd+A)"
        case .save: "Save (Cmd+S)"
        case .find: "Find (Cmd+F)"
        case .volumeUp: "Volume Up"
        case .volumeDown: "Volume Down"
        case .volumeMute: "Volume Mute"
        case .playPause: "Play / Pause"
        case .nextTrack: "Next Track"
        case .prevTrack: "Previous Track"
        case .zoomIn: "Zoom In (Cmd+=)"
        case .zoomOut: "Zoom Out (Cmd+-)"
        case .mouseLeftClick: "Left Click"
        case .mouseRightClick: "Right Click"
        case .mouseMiddleClick: "Middle Click"
        case .mouseBackClick: "Back Click (Button 4)"
        case .mouseForwardClick: "Forward Click (Button 5)"
        case .switchScrollMode: "Switch Scroll Mode (Ratchet / Free-Spin)"
        case .toggleSmartShift: "Toggle SmartShift"
        case .cycleDPI: "Cycle DPI Presets"
        case let .customShortcut(combo): "Shortcut: \(combo)"
        }
    }

    public static let allBuiltIn: [MouseAction] = [
        .none,
        .missionControl, .appExpose, .showDesktop, .launchpad, .spaceLeft, .spaceRight,
        .cmdTab, .cmdShiftTab, .pageUp, .pageDown, .home, .end,
        .browserBack, .browserForward, .newTab, .closeTab, .prevTab, .nextTab,
        .copy, .paste, .cut, .undo, .redo, .selectAll, .save, .find,
        .playPause, .volumeUp, .volumeDown, .volumeMute, .nextTrack, .prevTrack, .zoomIn, .zoomOut,
        .switchScrollMode, .toggleSmartShift, .cycleDPI,
        .mouseLeftClick, .mouseRightClick, .mouseMiddleClick, .mouseBackClick, .mouseForwardClick,
    ]
}

extension MouseAction: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        self.init(identifier: raw)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(identifier)
    }
}

public struct KeyCombo: Equatable, Sendable {
    public let keyCode: CGKeyCode
    public let modifiers: CGEventFlags

    public init(keyCode: CGKeyCode, modifiers: CGEventFlags = []) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public static func parse(_ expression: String) -> KeyCombo? {
        let parts = expression
            .split(separator: "+")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
        guard !parts.isEmpty else { return nil }

        var flags: CGEventFlags = []
        var mainKey: CGKeyCode?

        for token in parts {
            switch token {
            case "cmd", "command", "meta", "super", "⌘":
                flags.insert(.maskCommand)
            case "ctrl", "control", "⌃":
                flags.insert(.maskControl)
            case "alt", "opt", "option", "⌥":
                flags.insert(.maskAlternate)
            case "shift", "⇧":
                flags.insert(.maskShift)
            default:
                guard let code = MacKeyCodeMap.keyCode(for: token) else {
                    return nil
                }
                mainKey = code
            }
        }

        guard let keyCode = mainKey else { return nil }
        return KeyCombo(keyCode: keyCode, modifiers: flags)
    }
}

public enum MacKeyCodeMap {
    public static let command: CGKeyCode = 0x37
    public static let shift: CGKeyCode = 0x38
    public static let option: CGKeyCode = 0x3A
    public static let control: CGKeyCode = 0x3B
    public static let tab: CGKeyCode = 0x30
    public static let space: CGKeyCode = 0x31
    public static let returnKey: CGKeyCode = 0x24
    public static let backspace: CGKeyCode = 0x33
    public static let forwardDelete: CGKeyCode = 0x75
    public static let escape: CGKeyCode = 0x35
    public static let leftArrow: CGKeyCode = 0x7B
    public static let rightArrow: CGKeyCode = 0x7C
    public static let downArrow: CGKeyCode = 0x7D
    public static let upArrow: CGKeyCode = 0x7E
    public static let home: CGKeyCode = 0x73
    public static let end: CGKeyCode = 0x77
    public static let pageUp: CGKeyCode = 0x74
    public static let pageDown: CGKeyCode = 0x79
    public static let leftBracket: CGKeyCode = 0x21
    public static let rightBracket: CGKeyCode = 0x1E
    public static let equal: CGKeyCode = 0x18
    public static let minus: CGKeyCode = 0x1B

    private static let table: [String: CGKeyCode] = [
        "a": 0x00, "s": 0x01, "d": 0x02, "f": 0x03, "h": 0x04, "g": 0x05, "z": 0x06,
        "x": 0x07, "c": 0x08, "v": 0x09, "b": 0x0B, "q": 0x0C, "w": 0x0D, "e": 0x0E,
        "r": 0x0F, "y": 0x10, "t": 0x11, "1": 0x12, "2": 0x13, "3": 0x14, "4": 0x15,
        "6": 0x16, "5": 0x17, "=": 0x18, "9": 0x19, "7": 0x1A, "-": 0x1B, "8": 0x1C,
        "0": 0x1D, "]": 0x1E, "o": 0x1F, "u": 0x20, "[": 0x21, "i": 0x22, "p": 0x23,
        "l": 0x25, "j": 0x26, "'": 0x27, "k": 0x28, ";": 0x29, "\\": 0x2A, ",": 0x2B,
        "/": 0x2C, "n": 0x2D, "m": 0x2E, ".": 0x2F, "`": 0x32,
        "return": 0x24, "enter": 0x24, "tab": 0x30, "space": 0x31,
        "backspace": 0x33, "delete": 0x33, "forwarddelete": 0x75, "del": 0x75,
        "esc": 0x35, "escape": 0x35,
        "left": 0x7B, "right": 0x7C, "down": 0x7D, "up": 0x7E,
        "home": 0x73, "end": 0x77, "pageup": 0x74, "pgup": 0x74, "pagedown": 0x79, "pgdn": 0x79,
        "f1": 0x7A, "f2": 0x78, "f3": 0x63, "f4": 0x76, "f5": 0x60, "f6": 0x61,
        "f7": 0x62, "f8": 0x64, "f9": 0x65, "f10": 0x6D, "f11": 0x67, "f12": 0x6F,
    ]

    public static func keyCode(for name: String) -> CGKeyCode? {
        table[name.lowercased()]
    }
}

private enum PrivateDockBridge {
    typealias CoreDockSendNotificationFn = @convention(c) (CFString, Int32) -> Int32
    typealias CGSGetSymbolicHotKeyValueFn = @convention(c) (
        UInt32,
        UnsafeMutablePointer<UInt16>,
        UnsafeMutablePointer<UInt16>,
        UnsafeMutablePointer<UInt32>
    ) -> Int32
    typealias CGSIsSymbolicHotKeyEnabledFn = @convention(c) (UInt32) -> Bool
    typealias CGSSetSymbolicHotKeyEnabledFn = @convention(c) (UInt32, Bool) -> Int32

    private nonisolated(unsafe) static let appServicesHandle: UnsafeMutableRawPointer? = dlopen(
        "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices",
        RTLD_LAZY
    )

    private static let sendNotification: CoreDockSendNotificationFn? = {
        guard let handle = appServicesHandle,
              let symbol = dlsym(handle, "CoreDockSendNotification")
        else { return nil }
        return unsafeBitCast(symbol, to: CoreDockSendNotificationFn.self)
    }()

    private static let getSymbolicHotKeyValue: CGSGetSymbolicHotKeyValueFn? = {
        guard let handle = appServicesHandle,
              let symbol = dlsym(handle, "CGSGetSymbolicHotKeyValue")
        else { return nil }
        return unsafeBitCast(symbol, to: CGSGetSymbolicHotKeyValueFn.self)
    }()

    private static let isSymbolicHotKeyEnabled: CGSIsSymbolicHotKeyEnabledFn? = {
        guard let handle = appServicesHandle,
              let symbol = dlsym(handle, "CGSIsSymbolicHotKeyEnabled")
        else { return nil }
        return unsafeBitCast(symbol, to: CGSIsSymbolicHotKeyEnabledFn.self)
    }()

    private static let setSymbolicHotKeyEnabled: CGSSetSymbolicHotKeyEnabledFn? = {
        guard let handle = appServicesHandle,
              let symbol = dlsym(handle, "CGSSetSymbolicHotKeyEnabled")
        else { return nil }
        return unsafeBitCast(symbol, to: CGSSetSymbolicHotKeyEnabledFn.self)
    }()

    static let symbolicHotKeySpaceLeft: UInt32 = 79
    static let symbolicHotKeySpaceRight: UInt32 = 81

    static func send(_ name: String) -> Bool {
        guard let fn = sendNotification else { return false }
        return fn(name as CFString, 0) == 0
    }

    static func postSymbolicHotKey(_ hotkey: UInt32) -> Bool {
        guard let getValue = getSymbolicHotKeyValue,
              let isEnabled = isSymbolicHotKeyEnabled,
              let setEnabled = setSymbolicHotKeyEnabled
        else {
            return false
        }

        var keyEquivalent: UInt16 = 0
        var virtualKey: UInt16 = 0
        var modifiers: UInt32 = 0
        guard getValue(hotkey, &keyEquivalent, &virtualKey, &modifiers) == 0 else {
            return false
        }

        let wasEnabled = isEnabled(hotkey)
        if !wasEnabled {
            _ = setEnabled(hotkey, true)
        }
        defer {
            if !wasEnabled {
                _ = setEnabled(hotkey, false)
            }
        }

        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(virtualKey), keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(virtualKey), keyDown: false)
        else {
            return false
        }

        let flags = CGEventFlags(rawValue: UInt64(modifiers))
        down.flags = flags
        up.flags = flags
        down.setIntegerValueField(.eventSourceUserData, value: MouseEventMarker.injected)
        up.setIntegerValueField(.eventSourceUserData, value: MouseEventMarker.injected)
        down.post(tap: .cgSessionEventTap)
        up.post(tap: .cgSessionEventTap)
        Thread.sleep(forTimeInterval: 0.05)
        return true
    }
}

/// Executes keyboard shortcuts, macOS desktop actions, media keys, and synthetic mouse clicks.
public final class ActionExecutor: Sendable {
    public init() {}

    public func execute(_ action: MouseAction) {
        autoreleasepool {
            switch action {
            case .none, .switchScrollMode, .toggleSmartShift, .cycleDPI:
                return

            case .cmdTab:
                sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.tab, modifiers: .maskCommand))
            case .cmdShiftTab:
                sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.tab, modifiers: [.maskCommand, .maskShift]))
            case .missionControl:
                if !PrivateDockBridge.send("com.apple.expose.awake") {
                    sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.upArrow, modifiers: .maskControl), tap: .cgSessionEventTap)
                }
            case .appExpose:
                if !PrivateDockBridge.send("com.apple.expose.front.awake") {
                    sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.downArrow, modifiers: .maskControl), tap: .cgSessionEventTap)
                }
            case .showDesktop:
                if !PrivateDockBridge.send("com.apple.showdesktop.awake") {
                    sendKeyCombo(KeyCombo(keyCode: 0x67), tap: .cgSessionEventTap)
                }
            case .launchpad:
                if !PrivateDockBridge.send("com.apple.launchpad.toggle") {
                    sendKeyCombo(KeyCombo(keyCode: 0x76), tap: .cgSessionEventTap)
                }
            case .spaceLeft:
                if !PrivateDockBridge.postSymbolicHotKey(PrivateDockBridge.symbolicHotKeySpaceLeft) {
                    sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.leftArrow, modifiers: .maskControl), tap: .cgSessionEventTap)
                }
            case .spaceRight:
                if !PrivateDockBridge.postSymbolicHotKey(PrivateDockBridge.symbolicHotKeySpaceRight) {
                    sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.rightArrow, modifiers: .maskControl), tap: .cgSessionEventTap)
                }
            case .pageUp:
                sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.pageUp))
            case .pageDown:
                sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.pageDown))
            case .home:
                sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.home))
            case .end:
                sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.end))

            case .browserBack:
                sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.leftBracket, modifiers: .maskCommand))
            case .browserForward:
                sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.rightBracket, modifiers: .maskCommand))
            case .closeTab:
                sendKeyCombo(KeyCombo(keyCode: 0x0D, modifiers: .maskCommand))
            case .newTab:
                sendKeyCombo(KeyCombo(keyCode: 0x11, modifiers: .maskCommand))
            case .nextTab:
                sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.rightBracket, modifiers: [.maskCommand, .maskShift]))
            case .prevTab:
                sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.leftBracket, modifiers: [.maskCommand, .maskShift]))

            case .copy:
                sendKeyCombo(KeyCombo(keyCode: 0x08, modifiers: .maskCommand))
            case .paste:
                sendKeyCombo(KeyCombo(keyCode: 0x09, modifiers: .maskCommand))
            case .cut:
                sendKeyCombo(KeyCombo(keyCode: 0x07, modifiers: .maskCommand))
            case .undo:
                sendKeyCombo(KeyCombo(keyCode: 0x06, modifiers: .maskCommand))
            case .redo:
                sendKeyCombo(KeyCombo(keyCode: 0x06, modifiers: [.maskCommand, .maskShift]))
            case .selectAll:
                sendKeyCombo(KeyCombo(keyCode: 0x00, modifiers: .maskCommand))
            case .save:
                sendKeyCombo(KeyCombo(keyCode: 0x01, modifiers: .maskCommand))
            case .find:
                sendKeyCombo(KeyCombo(keyCode: 0x03, modifiers: .maskCommand))

            case .volumeUp:
                sendMediaKey(0)
            case .volumeDown:
                sendMediaKey(1)
            case .volumeMute:
                sendMediaKey(7)
            case .playPause:
                sendMediaKey(16)
            case .nextTrack:
                sendMediaKey(17)
            case .prevTrack:
                sendMediaKey(18)

            case .zoomIn:
                for _ in 0..<3 {
                    sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.equal, modifiers: .maskCommand))
                }
            case .zoomOut:
                for _ in 0..<3 {
                    sendKeyCombo(KeyCombo(keyCode: MacKeyCodeMap.minus, modifiers: .maskCommand))
                }

            case .mouseLeftClick, .mouseRightClick, .mouseMiddleClick, .mouseBackClick, .mouseForwardClick:
                injectMouse(action: action, isDown: true)
                injectMouse(action: action, isDown: false)

            case let .customShortcut(expression):
                if let combo = KeyCombo.parse(expression) {
                    sendKeyCombo(combo)
                }
            }
        }
    }

    public func injectMouse(action: MouseAction, isDown: Bool) {
        autoreleasepool {
            let spec: (down: CGEventType, up: CGEventType, button: CGMouseButton)?
            switch action {
            case .mouseLeftClick:
                spec = (.leftMouseDown, .leftMouseUp, .left)
            case .mouseRightClick:
                spec = (.rightMouseDown, .rightMouseUp, .right)
            case .mouseMiddleClick:
                spec = (.otherMouseDown, .otherMouseUp, .center)
            case .mouseBackClick:
                spec = (.otherMouseDown, .otherMouseUp, CGMouseButton(rawValue: 3)!)
            case .mouseForwardClick:
                spec = (.otherMouseDown, .otherMouseUp, CGMouseButton(rawValue: 4)!)
            default:
                spec = nil
            }
            guard let spec else { return }
            let location = CGEvent(source: nil)?.location ?? .zero
            let type = isDown ? spec.down : spec.up
            guard let event = CGEvent(
                mouseEventSource: nil,
                mouseType: type,
                mouseCursorPosition: location,
                mouseButton: spec.button
            ) else {
                return
            }
            event.setIntegerValueField(.eventSourceUserData, value: MouseEventMarker.injected)
            event.post(tap: .cghidEventTap)
        }
    }

    public func sendKeyCombo(_ combo: KeyCombo, tap: CGEventTapLocation = .cghidEventTap, holdMs: Int = 20) {
        guard let down = CGEvent(keyboardEventSource: nil, virtualKey: combo.keyCode, keyDown: true),
              let up = CGEvent(keyboardEventSource: nil, virtualKey: combo.keyCode, keyDown: false)
        else {
            return
        }
        down.flags = combo.modifiers
        up.flags = combo.modifiers
        down.setIntegerValueField(.eventSourceUserData, value: MouseEventMarker.injected)
        up.setIntegerValueField(.eventSourceUserData, value: MouseEventMarker.injected)
        down.post(tap: tap)
        if holdMs > 0 {
            Thread.sleep(forTimeInterval: Double(holdMs) / 1000.0)
        }
        up.post(tap: tap)
    }

    private func sendMediaKey(_ keyType: Int32) {
        let downData1 = Int((keyType << 16) | (0x0A << 8))
        let upData1 = Int((keyType << 16) | (0x0B << 8))

        if let downEvent = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: NSEvent.ModifierFlags(rawValue: 0xA00),
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: downData1,
            data2: -1
        )?.cgEvent {
            downEvent.post(tap: .cghidEventTap)
        }

        if let upEvent = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: NSEvent.ModifierFlags(rawValue: 0xB00),
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: upData1,
            data2: -1
        )?.cgEvent {
            upEvent.post(tap: .cghidEventTap)
        }
    }
}
