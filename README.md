# Mouse

[English](README.md) | [简体中文](README_CN.md)

A native, ultra-lightweight macOS remapper and hardware controller for Logitech HID++ 2.0 mice — built from scratch in **Swift 6**, **IOKit**, **CoreGraphics**, and **SwiftUI** with macOS **Liquid Glass** UI.

Designed as a clean, zero-bloat replacement for Logitech Options+ and Python/Qt remappers: **~3.6 MB** app bundle, **~19 MB** resident memory, **0% idle CPU**, zero telemetry, zero cloud, zero account required.

---

## Highlights

- **Native macOS Performance** — Direct `IOKit.hid` + `CGEventTap` + `NSWorkspace` notifications. No Python runtime, no Qt/Electron, no polling loops, and clean `undivert` on exit so buttons never get stuck.
- **Native Liquid Glass Menu Bar App (`Mouse.app`)** — Runs quietly in the menu bar (`LSUIElement`, no Dock icon) with a top-tabbed Liquid Glass settings window on macOS 26/27 and graceful material fallback on macOS 14–15.
- **Interactive Button & Gesture Remapping** — Remap Middle, Back, Forward, Mode Shift, DPI Switch, Horizontal Scroll / Thumbwheel, and Gesture buttons. Hold the thumb gesture button to trigger stroke-aware 4-way swipes (Up / Down / Left / Right) without slow-drift false triggers.
- **Per-Application Profiles** — Automatically switches button mappings when the foreground app changes using event-driven `NSWorkspace.didActivateApplicationNotification`.
- **Native macOS Actions & Custom Shortcuts** — Built-in support for Mission Control, App Exposé, Show Desktop, Launchpad, Previous/Next Space (via symbolic hotkeys), media keys, mouse clicks, and a native shortcut recorder (`Cmd/Ctrl/Opt/Shift + Key`).
- **Full HID++ 2.0 Hardware Control** — Live battery & charging indicator, DPI slider & presets (`100–25600`), MagSpeed Ratchet / Free-Spin / SmartShift (`0x2110` & `0x2111`) with sensitivity & scroll force, firmware/OS scroll inversion, automatic Mac Trackpad & Magic Mouse filtering, Shift+Wheel horizontal scroll, and sleep/wake auto-reconnect.
- **Multi-Language UI (Instant Switch)** — **English**, **简体中文**, **日本語**, and **Follow System** — switches immediately without restarting.
- **One-Click Migration from Mouser** — Import existing mappings and settings from `~/Library/Application Support/Mouser/config.json`.

---

## Supported Devices

Connects over **Bluetooth Low Energy**, **Logi Bolt**, **Logi Unifying**, **Lightspeed**, or **USB**:

| Family | Models | Key Capabilities |
|---|---|---|
| **MX Master** | MX Master 4, MX Master 3S, MX Master 3, MX Master 2S, MX Master | 3D interactive hotspot view, SmartShift, thumbwheel, gesture button (`0x01A0` / `0x00C3`) + RawXY swipes, 200–8000 DPI |
| **MX Anywhere** | MX Anywhere 3S, MX Anywhere 3, MX Anywhere 2S, MX Anywhere 2 | Adaptive control layout, SmartShift / Mode Shift (3 / 3S), wheel tilt, 200–8000 DPI |
| **Ergonomic** | MX Vertical | Dedicated top DPI switch button (`0x00FD`), middle & side buttons, 400–4000 DPI |
| **M Multi-Device** | M720 Triathlon, M650 Signature, M585 / M590 | M720 physical gesture button (`0x00D0`) + RawXY swipes, wheel tilt, Unifying receiver name matching |
| **G502 Gaming** | G502 HERO, G502 LIGHTSPEED, G502 X / PLUS, G502 Proteus | Connects via `ADJUSTABLE_DPI` (`0x2201`) even without `REPROG_V4`, up to 25600 DPI + standard button/tilt remapping |
| **Other Logitech HID++ 2.0** | Generic fallback | Automatic feature probing + standard button & scroll remapping |

---

## Requirements

- **macOS 14.0+** (macOS 26/27 for native Liquid Glass)
- **Swift 6.2+** (for building from source)
- **Quit Logitech Options+ / Mouser** before launching Mouse (multiple HID++ clients conflict over the same vendor channel)

---

## Build & Install `Mouse.app`

```bash
# Clone & test
git clone https://github.com/elonehoo/mouse.git
cd mouse
swift test

# Build release bundle -> dist/Mouse.app
chmod +x scripts/build_app.sh
./scripts/build_app.sh

# Or build and install straight into /Applications/Mouse.app
./scripts/build_app.sh --install

# Launch
open /Applications/Mouse.app
```

### Tip: Stable macOS Permissions Across Rebuilds

By default `scripts/build_app.sh` ad-hoc signs (`--sign -`), which changes the app's code signature hash on rebuild and may prompt macOS to re-verify permissions. Pass your local signing certificate SHA-1 (from `security find-identity -v -p codesigning`) to keep Accessibility & Input Monitoring grants stable across rebuilds:

```bash
MOUSE_SIGN_IDENTITY="YOUR_CERT_SHA1" ./scripts/build_app.sh --install
```

---

## macOS Permissions

macOS requires two privacy permissions for full functionality (both are guided with one-click buttons inside the app):

1. **Accessibility** (`System Settings → Privacy & Security → Accessibility`) — Required for `CGEventTap` button interception, scroll inversion, and synthetic shortcut injection.
2. **Input Monitoring** (`System Settings → Privacy & Security → Input Monitoring`) — Required by macOS TCC for `IOHIDDeviceOpen` so Mouse can talk to Logitech's HID++ 2.0 channel (battery, DPI, SmartShift, and gesture button).

---

## Headless CLI Usage

`mouse` also ships a lightweight CLI sharing the exact same `MouseCore` engine:

```bash
# Check permissions, detected Logitech HID interfaces, and memory footprint
swift run mouse status

# Probe connected Logitech mouse via HID++ 2.0 (features, battery, DPI, SmartShift, controls)
swift run mouse probe

# Create default config at ~/Library/Application Support/mouse/config.json
swift run mouse init-config

# Adjust DPI or SmartShift from the terminal
swift run mouse set-dpi 1200
swift run mouse set-smartshift on 25
swift run mouse set-smartshift freespin

# Run headless remapping & gesture engine (Ctrl+C cleanly undiverts all buttons)
swift run mouse run --verbose
```

---

## Configuration

All settings are stored locally in plain JSON at:

```text
~/Library/Application Support/mouse/config.json
```

---

## Project Architecture

```text
Sources/
├── MouseCore/                    # Reusable native macOS core library
│   ├── HID/
│   │   ├── IOKitHIDTransport.swift   # ARC-safe IOKit HID manager/device transport
│   │   ├── HIDPPProtocol.swift       # HID++ 2.0 frame codec & feature parsers
│   │   └── HIDPPClient.swift         # Discovery, DPI, SmartShift, Battery, ReprogV4
│   ├── Hook/MouseHook.swift          # CGEventTap interception, scroll invert, trackpad filter
│   ├── Gesture/GestureRecognizer.swift # Stroke-aware 4-way swipe state machine
│   ├── Action/ActionExecutor.swift   # CGEvent shortcuts, Symbolic HotKeys, media keys
│   ├── App/AppDetector.swift         # Event-driven NSWorkspace foreground app monitor
│   ├── Config/MouseConfig.swift      # Codable JSON config & profile resolution
│   ├── Engine/MouseEngine.swift      # Lifecycle, reconnect, sleep/wake orchestrator
│   └── System/                       # DeviceCatalog (17 models), Accessibility, InputMonitoring, SMAppService
├── MouseApp/                     # SwiftUI Liquid Glass menu bar app (LSUIElement)
│   ├── MouseAppMain.swift
│   ├── AppModel.swift
│   ├── Localization/L10n.swift       # Instant EN / 简体中文 / 日本語 localization
│   ├── Resources/mx_master_3s.png    # Unbranded 3D studio render
│   └── Views/                        # Top-tab Settings, 3D Diagram, Shortcut Recorder, Popover
└── mouse/mouse.swift             # Headless CLI entrypoint
```

---

## License

[MIT](./LICENSE)

*Mouse is an independent open-source project and is not affiliated with Logitech.*
