import AppKit
import Darwin
import Foundation
import MouseCore

@main
struct MouseCLI {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        let command = args.first ?? "help"

        switch command {
        case "probe":
            runProbe()
        case "status":
            runStatus()
        case "init-config":
            let force = args.contains("--force")
            runInitConfig(force: force)
        case "set-dpi":
            guard args.count >= 2, let dpi = Int(args[1]) else {
                fputs("Usage: mouse set-dpi <200..8000>\n", stderr)
                exit(1)
            }
            runSetDPI(dpi)
        case "set-smartshift":
            runSetSmartShift(Array(args.dropFirst()))
        case "run":
            runEngine(Array(args.dropFirst()))
        case "help", "-h", "--help":
            printHelp()
        default:
            fputs("Unknown command: \(command)\n\n", stderr)
            printHelp()
            exit(1)
        }
    }

    private static func printHelp() {
        print("""
        mouse — Native Swift Logitech MX remapper for macOS

        USAGE:
          mouse probe                              Inspect connected Logitech mouse via IOKit HID++ 2.0
          mouse status                             Show Accessibility permission, HID devices, and memory footprint
          mouse init-config [--force]              Write default config to ~/Library/Application Support/mouse/config.json
          mouse set-dpi <value>                    Set mouse sensor DPI (e.g. 1200)
          mouse set-smartshift <mode> [th] [force] Configure SmartShift (on|off|ratchet|freespin)
          mouse run [--config <path>] [--verbose]  Run live remapping, gestures, and per-app profiles
        """)
    }

    private static func runStatus() {
        let trusted = Accessibility.isTrusted(prompt: false)
        let devices = IOKitHIDTransport.enumerateLogitechDevices()
        let configURL = MouseConfig.defaultConfigURL
        let configExists = FileManager.default.fileExists(atPath: configURL.path)

        print("Accessibility permission : \(trusted ? "GRANTED" : "NOT GRANTED (needed for `mouse run`)")")
        print("Config file              : \(configURL.path) (\(configExists ? "exists" : "not created yet"))")
        if let mem = MemoryFootprint.currentMegabytes() {
            print(String(format: "Memory footprint         : %.2f MB", mem))
        }
        print("Logitech HID interfaces  : \(devices.count)")
        for dev in devices {
            print("  - \(dev.summary)")
        }
    }

    private static func runProbe() {
        let descriptors = IOKitHIDTransport.enumerateLogitechDevices()
        if descriptors.isEmpty {
            fputs("No Logitech HID devices found.\n", stderr)
            exit(1)
        }

        print("Found \(descriptors.count) Logitech HID interface(s):")
        for desc in descriptors {
            print("  • \(desc.summary)")
        }
        print("")

        let client = HIDPPClient()
        defer { client.disconnect() }

        do {
            let result = try client.connect(descriptors: descriptors)
            print("Connected HID++ 2.0 Device")
            print("  Name         : \(result.deviceName)")
            print("  Catalog Spec : \(result.spec?.displayName ?? "Generic Logitech")")
            print("  Product ID   : 0x\(String(format: "%04X", result.descriptor.productID))")
            print("  Transport    : \(result.descriptor.transport)")
            print("  Device Index : 0x\(String(format: "%02X", result.deviceIndex))")

            if let batt = result.battery {
                print("  Battery      : \(batt.percentage)%\(batt.isCharging ? " (charging)" : "")")
            }
            if let dpi = result.currentDPI {
                let defStr = result.defaultDPI.map { " (default \($0))" } ?? ""
                print("  DPI          : \(dpi)\(defStr)")
            }
            if let ss = result.smartShift {
                let forceStr = ss.scrollForce.map { ", force=\($0)" } ?? ""
                print("  SmartShift   : mode=\(ss.mode.rawValue), auto=\(ss.autoDisengageEnabled ? "ON" : "OFF"), threshold=\(ss.threshold)\(forceStr)")
            }
            if let wheelMode = result.hiResWheelMode {
                let flags = [
                    (wheelMode & 0x01) != 0 ? "divert" : nil,
                    (wheelMode & 0x02) != 0 ? "hi-res" : nil,
                    (wheelMode & 0x04) != 0 ? "invert" : nil,
                ].compactMap { $0 }.joined(separator: "+")
                print("  Wheel Mode   : 0x\(String(format: "%02X", wheelMode)) (\(flags.isEmpty ? "default" : flags))")
            }

            print("\nDiscovered Features (\(result.featureIndexes.count)):")
            for (feature, index) in result.featureIndexes.sorted(by: { $0.value < $1.value }) {
                print(String(format: "  [0x%02X] 0x%04X  %@", index, feature.rawValue, feature.displayName))
            }

            print("\nProgrammable Controls (\(result.reprogControls.count)):")
            for ctrl in result.reprogControls {
                var caps: [String] = []
                if ctrl.isDivertable { caps.append("divertable") }
                if ctrl.isPersistDivertable { caps.append("persist") }
                if ctrl.supportsRawXY { caps.append("rawXY") }
                if ctrl.isVirtual { caps.append("virtual") }
                print(String(
                    format: "  #%02d  CID=0x%04X  %-24@  [%@]",
                    ctrl.index,
                    ctrl.cid,
                    ctrl.displayName as NSString,
                    caps.joined(separator: ", ")
                ))
            }

            if let mem = MemoryFootprint.currentMegabytes() {
                print(String(format: "\nPhysical Memory Footprint: %.2f MB", mem))
            }
        } catch {
            fputs("Probe failed: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func runInitConfig(force: Bool) {
        let url = MouseConfig.defaultConfigURL
        if FileManager.default.fileExists(atPath: url.path) && !force {
            print("Config already exists at \(url.path) (pass --force to overwrite)")
            return
        }
        do {
            try MouseConfig().save(to: url)
            print("Wrote default config to \(url.path)")
        } catch {
            fputs("Failed to write config: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func runSetDPI(_ dpi: Int) {
        let descriptors = IOKitHIDTransport.enumerateLogitechDevices()
        let client = HIDPPClient()
        defer { client.disconnect() }

        do {
            let probe = try client.connect(descriptors: descriptors)
            let actual = try client.setDPI(dpi)
            print("\(probe.deviceName): DPI set to \(actual)")
        } catch {
            fputs("Failed to set DPI: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func runSetSmartShift(_ args: [String]) {
        guard let modeArg = args.first?.lowercased() else {
            fputs("Usage: mouse set-smartshift <on|off|ratchet|freespin> [threshold 1..50] [force 1..100]\n", stderr)
            exit(1)
        }
        let threshold = args.count >= 2 ? (Int(args[1]) ?? 25) : 25
        let force = args.count >= 3 ? Int(args[2]) : 50

        let state: SmartShiftState
        switch modeArg {
        case "on", "auto":
            state = SmartShiftState(mode: .ratchet, autoDisengageEnabled: true, threshold: threshold, scrollForce: force)
        case "off", "ratchet":
            state = SmartShiftState(mode: .ratchet, autoDisengageEnabled: false, threshold: threshold, scrollForce: force)
        case "freespin", "free":
            state = SmartShiftState(mode: .freeSpin, autoDisengageEnabled: false, threshold: threshold, scrollForce: force)
        default:
            fputs("Invalid SmartShift mode '\(modeArg)'. Use on, off, ratchet, or freespin.\n", stderr)
            exit(1)
        }

        let descriptors = IOKitHIDTransport.enumerateLogitechDevices()
        let client = HIDPPClient()
        defer { client.disconnect() }

        do {
            let probe = try client.connect(descriptors: descriptors)
            try client.setSmartShift(state)
            print("\(probe.deviceName): SmartShift updated -> mode=\(state.mode.rawValue), auto=\(state.autoDisengageEnabled ? "ON" : "OFF"), threshold=\(state.threshold)")
        } catch {
            fputs("Failed to set SmartShift: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    private static func runEngine(_ args: [String]) {
        var configURL = MouseConfig.defaultConfigURL
        var verbose = false

        var i = 0
        while i < args.count {
            if args[i] == "--config", i + 1 < args.count {
                configURL = URL(fileURLWithPath: args[i + 1])
                i += 2
            } else if args[i] == "--verbose" || args[i] == "-v" {
                verbose = true
                i += 1
            } else {
                i += 1
            }
        }

        if !Accessibility.isTrusted(prompt: true) {
            fputs(
                "Accessibility permission is required to intercept mouse events.\n"
                + "Grant permission to your terminal/app in System Settings -> Privacy & Security -> Accessibility, then re-run.\n",
                stderr
            )
            exit(1)
        }

        let config: MouseConfig
        do {
            config = try MouseConfig.load(from: configURL)
        } catch {
            fputs("Failed to load config at \(configURL.path): \(error.localizedDescription)\n", stderr)
            exit(1)
        }

        let isVerbose = verbose
        let engine = MouseEngine(config: config)
        engine.onLog = { message in
            if isVerbose || message.hasPrefix("[HID++] Connected") || message.hasPrefix("[Engine]") {
                print(message)
                fflush(stdout)
            }
        }
        engine.onStatusChange = { status in
            let mem = status.memoryMB.map { String(format: "%.1f MB", $0) } ?? "?"
            let batt = status.battery.map { "\($0.percentage)%\($0.isCharging ? "+" : "")" } ?? "-"
            let dpi = status.currentDPI.map(String.init) ?? "-"
            print("[Status] device=\(status.deviceName) profile=\(status.activeProfileName) dpi=\(dpi) batt=\(batt) mem=\(mem)")
            fflush(stdout)
        }

        do {
            try engine.start()
        } catch {
            fputs("Failed to start engine: \(error.localizedDescription)\n", stderr)
            exit(1)
        }

        // Clean shutdown on Ctrl+C / SIGTERM so HID++ buttons are always undiverted.
        signal(SIGINT, SIG_IGN)
        signal(SIGTERM, SIG_IGN)

        let shutdown = {
            print("\nShutting down mouse engine...")
            engine.stop()
            CFRunLoopStop(CFRunLoopGetMain())
        }

        let sigIntSource = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
        sigIntSource.setEventHandler(handler: shutdown)
        sigIntSource.resume()

        let sigTermSource = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        sigTermSource.setEventHandler(handler: shutdown)
        sigTermSource.resume()

        print("mouse engine running (Ctrl+C to quit)...")
        fflush(stdout)
        CFRunLoopRun()
    }
}
