/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// Icon-only glass control. The glass button style supplies the circle; the
/// label is only the glyph so the material does not pick up an extra frame.
/// The hit area never drops below the token minimum (44 pt, HIG).
struct GlassIconButton: View {
    var systemImage: String?
    var title: String?
    var fallbackImage: String?
    let accessibilityLabel: String
    var accessibilityIdentifier: String?
    /// Primary action: tinted with the token primary-action tint.
    var prominent = false
    var controlSize: ControlSize = .regular
    var action: () -> Void
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        Button(action: action, label: label)
            .controlSize(controlSize)
            .buttonBorderShape(.circle)
            .contentShape(Circle())
            .frame(minWidth: glass.minimumHitTarget, minHeight: glass.minimumHitTarget)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityIdentifier(accessibilityIdentifier ?? "")
            .modifier(GlassIconButtonStyle(prominent: prominent, tint: glass.primaryActionTint))
    }

    private func label() -> some View {
        Group {
            if let title {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
            } else {
                Image(systemName: systemImage ?? fallbackImage ?? "circle")
                    .font(.body.weight(.semibold))
                    .imageScale(.medium)
            }
        }
        .contentShape(Circle())
    }
}

private struct GlassIconButtonStyle: ViewModifier {
    var prominent: Bool
    var tint: Color

    func body(content: Content) -> some View {
        if prominent {
            content.buttonStyle(.glass).tint(tint)
        } else {
            content.buttonStyle(.glass)
        }
    }
}

/// Groups neighbouring glass controls so their shapes blend and morph
/// together. Spacing defaults to the token cluster spacing.
struct ChromeGlassCluster<Content: View>: View {
    var spacing: CGFloat?
    @ViewBuilder var content: () -> Content
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        GlassEffectContainer(spacing: spacing ?? glass.clusterSpacing) {
            content()
        }
    }
}
