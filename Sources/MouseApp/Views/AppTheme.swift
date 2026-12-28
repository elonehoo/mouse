import AppKit
import SwiftUI

enum AppTheme {
    /// Crisp teal accent that pairs cleanly with matte graphite hardware in Light and Dark Mode.
    static let accent = Color(red: 0.0, green: 0.78, blue: 0.65)
    static let accentSoft = Color(red: 0.0, green: 0.78, blue: 0.65).opacity(0.14)

    static let subtleFill = Color.primary.opacity(0.05)
    static let hairline = Color.primary.opacity(0.08)

    static func appIcon(forBundleID bundleID: String) -> NSImage? {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return nil
    }

    static func loadBundledImage(named name: String, ext: String = "png") -> NSImage? {
        // 1. Inside Mouse.app/Contents/Resources/mouse_MouseApp.bundle
        if let resURL = Bundle.main.resourceURL {
            let direct = resURL.appendingPathComponent("\(name).\(ext)")
            if let img = NSImage(contentsOf: direct) {
                return img
            }
            let spmBundleURL = resURL.appendingPathComponent("mouse_MouseApp.bundle")
            if let bundle = Bundle(url: spmBundleURL),
               let url = bundle.url(forResource: name, withExtension: ext),
               let img = NSImage(contentsOf: url)
            {
                return img
            }
        }
        // 2. Fallback to SwiftPM Bundle.module (e.g. `swift run MouseApp`)
        if let url = Bundle.module.url(forResource: name, withExtension: ext),
           let img = NSImage(contentsOf: url)
        {
            return img
        }
        return nil
    }
}

/// Groups sibling Liquid Glass controls into a single macOS 26/27 compositor pass.
struct LiquidGlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat = 10, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

extension View {
    @ViewBuilder
    func windowGlassBackground() -> some View {
        if #available(macOS 15.0, *) {
            self.containerBackground(.ultraThinMaterial, for: .window)
        } else {
            self
        }
    }

    /// Applies true Liquid Glass to floating foreground controls and main cards.
    @ViewBuilder
    func liquidGlassControl(
        cornerRadius: CGFloat = 12,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            let base: Glass = .regular
            let tinted: Glass = tint.map { base.tint($0) } ?? base
            let finalGlass: Glass = interactive ? tinted.interactive() : tinted
            self.glassEffect(finalGlass, in: shape)
        } else {
            self
                .background(.regularMaterial, in: shape)
                .overlay(
                    shape.strokeBorder(
                        tint?.opacity(0.6) ?? Color.primary.opacity(0.10),
                        lineWidth: 1
                    )
                )
        }
    }

    @ViewBuilder
    func liquidGlassCapsule(
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        if #available(macOS 26.0, *) {
            let base: Glass = .regular
            let tinted: Glass = tint.map { base.tint($0) } ?? base
            let finalGlass: Glass = interactive ? tinted.interactive() : tinted
            self.glassEffect(finalGlass, in: Capsule())
        } else {
            self
                .background(.regularMaterial, in: Capsule())
                .overlay(
                    Capsule().strokeBorder(
                        tint?.opacity(0.6) ?? Color.primary.opacity(0.10),
                        lineWidth: 1
                    )
                )
        }
    }
}

/// Translucent ambient wash over the window's native Liquid Glass backdrop (lets wallpaper refract through).
struct StudioCanvasBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            Color.clear

            RadialGradient(
                colors: [
                    AppTheme.accent.opacity(colorScheme == .dark ? 0.08 : 0.05),
                    Color.clear,
                ],
                center: UnitPoint(x: 0.52, y: 0.24),
                startRadius: 20,
                endRadius: 460
            )

            RadialGradient(
                colors: [
                    Color.blue.opacity(colorScheme == .dark ? 0.06 : 0.04),
                    Color.clear,
                ],
                center: .bottomTrailing,
                startRadius: 40,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
    }
}

/// Native Liquid Glass card surface for main detail views.
struct SettingsCard<Content: View>: View {
    let title: String?
    let subtitle: String?
    @ViewBuilder let content: () -> Content

    init(
        title: String? = nil,
        subtitle: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if title != nil || subtitle != nil {
                VStack(alignment: .leading, spacing: 3) {
                    if let title {
                        Text(title)
                            .font(.system(size: 14, weight: .semibold))
                    }
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassControl(cornerRadius: 18)
    }
}

struct StatusPill: View {
    let icon: String
    let text: String
    let tint: Color

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .monospacedDigit()
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .liquidGlassCapsule(tint: tint == .secondary ? nil : tint.opacity(0.16))
    }
}
