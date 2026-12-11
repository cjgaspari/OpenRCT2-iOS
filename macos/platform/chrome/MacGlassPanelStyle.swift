/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Live-tunable mid-legibility Liquid Glass knobs (CJ Glass Style Lab).
 * Clear/regular glass + localized frost/dimming; park show-through preserved.
 *****************************************************************************/

import AppKit
import SwiftUI

@MainActor
@Observable
final class MacGlassStyleKnobs {
    static let shared = MacGlassStyleKnobs()

    // Glass chrome — locked CJ Lab defaults (2026-11-24), now the shared
    // ChromeKit token set (`ChromeGlassTokens.standard`). Knobs stay live for
    // the Style Lab; Reset returns them to the shared tokens.
    var useClearGlass: Bool = ChromeGlassTokens.standard.usesClearGlass // Regular glass
    var cornerRadius: Double = Double(ChromeGlassTokens.standard.cornerRadius)
    var tintEnabled: Bool = false
    var tintHue: Double = 0.55
    var tintSaturation: Double = 0.20
    var tintBrightness: Double = 0.35
    var tintOpacity: Double = 0.30

    // Text plates
    var dimmingOpacity: Double = ChromeGlassTokens.standard.plateDimmingOpacity
    var localizedFrost: Bool = ChromeGlassTokens.standard.usesLocalizedFrost
    var useThinMaterial: Bool = ChromeGlassTokens.standard.usesPlateMaterial
    var materialOpacity: Double = ChromeGlassTokens.standard.plateMaterialOpacity
    var plateCornerRadius: Double = Double(ChromeGlassTokens.standard.plateCornerRadius)

    // Labels
    var primaryWhite: Double = ChromeGlassTokens.standard.primaryLabelOpacity
    var secondaryWhite: Double = ChromeGlassTokens.standard.secondaryLabelOpacity
    var forceDarkAqua: Bool = true

    var glassStyle: NSGlassEffectView.Style { useClearGlass ? .clear : .regular }

    /// Current knob values as shared ChromeKit tokens, injected into panel
    /// roots so shared views (scenario / load-save browsers) follow the Lab.
    var tokens: ChromeGlassTokens {
        var tokens = ChromeGlassTokens.standard
        tokens.usesClearGlass = useClearGlass
        tokens.cornerRadius = CGFloat(cornerRadius)
        tokens.plateDimmingOpacity = dimmingOpacity
        tokens.usesLocalizedFrost = localizedFrost
        tokens.usesPlateMaterial = useThinMaterial
        tokens.plateMaterialOpacity = materialOpacity
        tokens.plateCornerRadius = CGFloat(plateCornerRadius)
        tokens.primaryLabelOpacity = primaryWhite
        tokens.secondaryLabelOpacity = secondaryWhite
        return tokens
    }

    var primaryLabel: Color { Color.white.opacity(primaryWhite) }
    var secondaryLabel: Color { Color.white.opacity(secondaryWhite) }

    var nsTintColor: NSColor? {
        guard tintEnabled else { return nil }
        return NSColor(
            hue: tintHue,
            saturation: tintSaturation,
            brightness: tintBrightness,
            alpha: tintOpacity
        )
    }

    func resetDefaults() {
        let tokens = ChromeGlassTokens.standard
        useClearGlass = tokens.usesClearGlass
        cornerRadius = Double(tokens.cornerRadius)
        tintEnabled = false
        tintHue = 0.55
        tintSaturation = 0.20
        tintBrightness = 0.35
        tintOpacity = 0.30
        dimmingOpacity = tokens.plateDimmingOpacity
        localizedFrost = tokens.usesLocalizedFrost
        useThinMaterial = tokens.usesPlateMaterial
        materialOpacity = tokens.plateMaterialOpacity
        plateCornerRadius = Double(tokens.plateCornerRadius)
        primaryWhite = tokens.primaryLabelOpacity
        secondaryWhite = tokens.secondaryLabelOpacity
        forceDarkAqua = true
        MacGlassPanelHost.applyLiveChrome()
    }

    /// Call after any knob edit so AppKit glass chrome updates immediately.
    func applyChrome() {
        MacGlassPanelHost.applyLiveChrome()
    }
}

/// Compatibility façade used by older call sites (MainActor UI only).
@MainActor
enum MacGlassPanelStyle {
    static var dimmingOpacity: CGFloat {
        get { MacGlassStyleKnobs.shared.dimmingOpacity }
        set { MacGlassStyleKnobs.shared.dimmingOpacity = newValue }
    }

    static var cornerRadius: CGFloat { MacGlassStyleKnobs.shared.cornerRadius }
    static var glassStyle: NSGlassEffectView.Style { MacGlassStyleKnobs.shared.glassStyle }
    static var primaryLabel: Color { MacGlassStyleKnobs.shared.primaryLabel }
    static var secondaryLabel: Color { MacGlassStyleKnobs.shared.secondaryLabel }

    @ViewBuilder
    static func textPlate(cornerRadius: CGFloat? = nil) -> some View {
        MacGlassTextPlate(cornerRadius: cornerRadius)
    }
}

struct MacGlassTextPlate: View {
    var cornerRadius: CGFloat?
    @Bindable private var knobs = MacGlassStyleKnobs.shared
    /// Reduce Transparency / Increase Contrast switch the custom boosts off.
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        let radius = cornerRadius ?? knobs.plateCornerRadius
        ZStack {
            if knobs.useThinMaterial, glass.allowsOpacityBoosts {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.thinMaterial)
                    .opacity(knobs.materialOpacity)
            }
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color.black.opacity(glass.boost(knobs.dimmingOpacity)))
        }
    }
}

/// Injects the live Style Lab knobs as the shared ChromeKit glass tokens.
struct MacGlassTokensScope<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @Bindable private var knobs = MacGlassStyleKnobs.shared

    var body: some View {
        content()
            .environment(\.chromeGlassBase, knobs.tokens)
    }
}

/// Optional full-panel wash when localized frost is off.
struct MacGlassFullWash: View {
    @Bindable private var knobs = MacGlassStyleKnobs.shared

    var body: some View {
        if !knobs.localizedFrost {
            MacGlassTextPlate(cornerRadius: 0)
                .ignoresSafeArea()
        }
    }
}

/// Rounded selection fill — shared with the iPhone/iPad browsers (ChromeKit).
typealias MacGlassSelectionBackground = ChromeSelectionBackground

// MARK: - Shared Lab-default surfaces (reuse across all native screens)

/// Standard content plate + padding — one place for Lab dimming/frost defaults.
struct MacGlassContentSurface<Content: View>: View {
    var padding: CGFloat = 8
    var platePadding: CGFloat = 4
    var cornerRadius: CGFloat? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                MacGlassTextPlate(cornerRadius: cornerRadius)
                    .padding(platePadding)
            )
    }
}

struct MacGlassPrimaryText: View {
    let text: String
    var size: CGFloat = 12
    var weight: Font.Weight = .semibold
    @Bindable private var knobs = MacGlassStyleKnobs.shared

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: weight))
            .foregroundStyle(knobs.primaryLabel)
    }
}

struct MacGlassSecondaryText: View {
    let text: String
    var size: CGFloat = 10
    @Bindable private var knobs = MacGlassStyleKnobs.shared

    var body: some View {
        Text(text)
            .font(.system(size: size))
            .foregroundStyle(knobs.secondaryLabel)
    }
}

/// Compact chip — real Liquid Glass (`.buttonStyle(.glass)`).
struct MacGlassChipButton: View {
    let title: String
    var systemImage: String? = nil
    var prominent: Bool = false
    let action: () -> Void

    var body: some View {
        let label = HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .semibold))
            }
            Text(title)
                .font(.system(size: 12, weight: .semibold))
        }
        Group {
            if prominent {
                Button(action: action) { label }
                    .buttonStyle(.glassProminent)
            } else {
                Button(action: action) { label }
                    .buttonStyle(.glass)
            }
        }
        .controlSize(.regular)
        .accessibilityLabel(title)
    }
}

/// Large title-menu tile (~classic 82×82) — real Liquid Glass.
/// Optional `tint` (e.g. `.green.opacity(0.5)`) colors the glass.
struct MacGlassIconTile: View {
    let title: String
    var systemImage: String
    var nsImage: NSImage? = nil
    var tint: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Group {
                    if let nsImage {
                        Image(nsImage: nsImage)
                            .resizable()
                            .interpolation(.none)
                            .scaledToFit()
                    } else {
                        Image(systemName: systemImage)
                            .font(.system(size: 28, weight: .semibold))
                    }
                }
                .frame(width: 36, height: 36)

                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(width: 82, height: 82)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .controlSize(.large)
        .tint(tint ?? Color.primary)
        .accessibilityLabel(title)
    }
}

/// Clear footer strip — no material plate (Lab lock: footers stay clear).
struct MacGlassClearFooter<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(spacing: 8) {
            content()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.clear)
    }
}

private final class MacGlassPanelEntry {
    weak var panel: NSPanel?
    weak var glass: NSGlassEffectView?
}

/// Clear/regular NSPanel + NSGlassEffectView.contentView — shared host.
enum MacGlassPanelHost {
    @MainActor private static var registry: [MacGlassPanelEntry] = []

    @MainActor
    static func present(
        title: String,
        size: NSSize,
        minSize: NSSize = NSSize(width: 320, height: 200),
        resizable: Bool = true,
        root: some View
    ) -> NSPanel {
        var style: NSWindow.StyleMask = [.titled, .closable, .fullSizeContentView]
        if resizable {
            style.insert(.resizable)
        }
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: style,
            backing: .buffered,
            defer: false
        )
        panel.title = title
        panel.titlebarAppearsTransparent = true
        // Show title in the transparent titlebar; Close = traffic lights only.
        panel.titleVisibility = .visible
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.minSize = minSize

        let knobs = MacGlassStyleKnobs.shared
        if knobs.forceDarkAqua {
            panel.appearance = NSAppearance(named: .darkAqua)
        }

        let sizedRoot = AnyView(
            MacGlassTokensScope {
                root
                    .frame(minWidth: size.width, minHeight: size.height)
                    .preferredColorScheme(.dark)
                    .environment(\.colorScheme, .dark)
                    .background { MacGlassFullWash() }
            }
        )
        let host = NSHostingView(rootView: sizedRoot)
        host.wantsLayer = true
        host.layer?.backgroundColor = NSColor.clear.cgColor

        let glass = NSGlassEffectView()
        glass.style = knobs.glassStyle
        glass.cornerRadius = knobs.cornerRadius
        glass.tintColor = knobs.nsTintColor
        glass.contentView = host
        glass.frame = NSRect(origin: .zero, size: size)
        glass.autoresizingMask = [.width, .height]

        panel.contentView = glass
        panel.center()
        if let screen = panel.screen ?? NSScreen.main {
            var frame = panel.frame
            let topLimit = screen.visibleFrame.maxY - 80
            if frame.maxY > topLimit {
                frame.origin.y -= (frame.maxY - topLimit)
                panel.setFrame(frame, display: true)
            }
        }
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        let entry = MacGlassPanelEntry()
        entry.panel = panel
        entry.glass = glass
        registry.append(entry)
        pruneRegistry()
        MacGlassStyleLab.installHotkeyIfNeeded()
        MacUILab.installHotkeyIfNeeded()
        return panel
    }

    @MainActor
    static func applyLiveChrome() {
        pruneRegistry()
        let knobs = MacGlassStyleKnobs.shared
        for entry in registry {
            guard let glass = entry.glass else { continue }
            glass.style = knobs.glassStyle
            glass.cornerRadius = knobs.cornerRadius
            glass.tintColor = knobs.nsTintColor
            if let panel = entry.panel {
                panel.appearance = knobs.forceDarkAqua ? NSAppearance(named: .darkAqua) : nil
            }
        }
    }

    @MainActor
    private static func pruneRegistry() {
        registry.removeAll { $0.panel == nil || $0.glass == nil }
    }
}
