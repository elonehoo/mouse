# mouse

A native, lightweight macOS Logitech MX mouse remapper written in Swift — designed to replace heavy Python/Qt or Logitech Options+ background processes with ~3–15 MB physical memory footprint.

## Requirements

- macOS 14+
- Swift 6.2+
- A Logitech HID++ 2.0 mouse (verified on **MX Master 3S for Mac** over Bluetooth Low Energy; supports Logi Bolt receivers)
- **Logitech Options+ must not be running** (both compete for HID++ access)
- **Accessibility permission** for live remapping (`mouse run`)

## Architecture

- **`MouseCore`** (library target):
  - Native `IOKit.hid` transport (`IOKitHIDTransport`) with deterministic resource cleanup (no Mach port / autorelease leaks)
  - HID++ 2.0 protocol client (`HIDPPClient`): feature discovery (`0x0000`), device name (`0x0005`), `REPROG_CONTROLS_V4` (`0x1B04`) divert + RawXY, DPI (`0x2201`), SmartShift (`0x2110` / `0x2111`), Hi-Res Wheel (`0x2121`), Thumbwheel (`0x2150`), and Unified Battery (`0x1004` / `0x1000`)
  - Native `CGEventTap` mouse hook (`MouseHook`) with trackpad filtering, scroll direction inversion, Shift+wheel horizontal scrolling, and pass-through when disconnected
  - Stroke-aware gesture swipe recognizer (`GestureRecognizer`)
  - Event-driven foreground app detector (`AppDetector` via `NSWorkspace.didActivateApplicationNotification`)
  - Sleep/wake automatic HID++ reconnect and profile orchestrator (`MouseEngine`)
- **`mouse`** (CLI target): hardware probe, DPI/SmartShift control, config initialization, and live engine runner

## Usage

```bash
# Build
swift build

# Run unit tests
swift test

# Check Accessibility permission, HID devices, and memory footprint
swift run mouse status

# Probe connected Logitech mouse via HID++ 2.0
swift run mouse probe

# Generate default config at ~/Library/Application Support/mouse/config.json
swift run mouse init-config

# Adjust DPI or SmartShift directly
swift run mouse set-dpi 1200
swift run mouse set-smartshift on 25

# Run live remapping, gestures, and per-app profiles (Ctrl+C cleanly undiverts)
swift run mouse run --verbose
```

## License

[MIT](./LICENSE)
