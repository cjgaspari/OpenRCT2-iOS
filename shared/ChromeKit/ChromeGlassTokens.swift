/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// The one Liquid Glass token set shared by the iPhone/iPad and Mac chrome.
///
/// `standard` holds the locked Mac Glass Style Lab defaults (2026-11-24):
/// regular glass (not clear), 18 pt glass corners, 20 pt text-plate corners,
/// a light 0.15 dimming plate with localized frost, no panel tint. Only the
/// primary action (Build / construct) carries a tint. Interactive glass
/// controls never drop below the 44 pt HIG hit target.
///
/// Read the accessibility-resolved tokens with `@Environment(\.chromeGlass)`:
/// when Reduce Transparency or Increase Contrast is on, the custom opacity
/// boosts (dimming plates, frost material, clear glass, translucent labels)
/// are switched off and the system glass handles legibility.
struct ChromeGlassTokens: Equatable {
    /// Clear glass (true) or regular glass (false, the locked default).
    var usesClearGlass = false
    /// Corner radius of floating glass panels.
    var cornerRadius: CGFloat = 18
    /// Corner radius of the text plates laid under lists and details.
    var plateCornerRadius: CGFloat = 20
    /// Black dimming laid under text on glass panels.
    var plateDimmingOpacity: Double = 0.15
    /// Draw a thin material frost under text plates.
    var usesPlateMaterial = true
    /// Opacity of that frost material.
    var plateMaterialOpacity: Double = 0
    /// Frost only behind text (true) rather than washing the whole panel.
    var usesLocalizedFrost = true
    /// White levels for labels drawn on dark glass panels.
    var primaryLabelOpacity: Double = 1.0
    var secondaryLabelOpacity: Double = 0.78
    /// Spacing between controls inside one glass cluster.
    var clusterSpacing: CGFloat = 8
    /// Padding inside compact glass capsules (status, playback).
    var capsulePadding = EdgeInsets(top: 7, leading: 8, bottom: 7, trailing: 8)
    /// Minimum interactive size for any glass control.
    var minimumHitTarget: CGFloat = 44
    /// Tint reserved for the primary action only.
    var primaryActionTint: Color = .orange
    /// False when Reduce Transparency or Increase Contrast is on.
    var allowsOpacityBoosts = true

    static let standard = ChromeGlassTokens()

    /// Tokens adjusted for the current accessibility settings.
    func resolved(reduceTransparency: Bool, increaseContrast: Bool) -> ChromeGlassTokens {
        guard reduceTransparency || increaseContrast else {
            return self
        }
        var tokens = self
        tokens.allowsOpacityBoosts = false
        tokens.usesClearGlass = false
        tokens.plateDimmingOpacity = 0
        tokens.plateMaterialOpacity = 0
        tokens.usesPlateMaterial = false
        tokens.primaryLabelOpacity = 1
        tokens.secondaryLabelOpacity = 1
        return tokens
    }

    /// Glass for ordinary floating controls.
    var glass: Glass {
        usesClearGlass ? .clear : .regular
    }

    /// Glass for ordinary interactive controls (untinted).
    var controlGlass: Glass {
        glass.interactive()
    }

    /// Glass for the single primary action (tinted, interactive).
    var primaryActionGlass: Glass {
        .regular.tint(primaryActionTint).interactive()
    }

    /// Applies a requested custom opacity boost only when allowed.
    func boost(_ opacity: Double) -> Double {
        allowsOpacityBoosts ? opacity : 0
    }
}

extension EnvironmentValues {
    /// Unresolved tokens for this subtree. Defaults to `ChromeGlassTokens.standard`;
    /// the Mac Glass Style Lab injects its live knob values here.
    @Entry var chromeGlassBase: ChromeGlassTokens = .standard

    /// Shared glass tokens, resolved against Reduce Transparency and Increase
    /// Contrast.
    var chromeGlass: ChromeGlassTokens {
        chromeGlassBase.resolved(
            reduceTransparency: accessibilityReduceTransparency,
            increaseContrast: colorSchemeContrast == .increased
        )
    }
}

/// Dimming (and optional frost) plate laid under text on a glass panel, from
/// the shared tokens. Draws nothing extra when opacity boosts are off.
struct ChromeTextPlate: View {
    var cornerRadius: CGFloat?
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius ?? glass.plateCornerRadius, style: .continuous)
        ZStack {
            if glass.usesPlateMaterial, glass.allowsOpacityBoosts {
                shape
                    .fill(.thinMaterial)
                    .opacity(glass.plateMaterialOpacity)
            }
            shape.fill(Color.black.opacity(glass.boost(glass.plateDimmingOpacity)))
        }
    }
}

/// Rounded selection fill for list rows, inset so corners stay concentric
/// with the list plate. Always reserves the inset so padding never shifts.
struct ChromeSelectionBackground: View {
    var selected: Bool
    var cornerRadius: CGFloat = 10
    var inset: CGFloat = 2

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(selected ? Color.accentColor.opacity(0.28) : Color.clear)
            .padding(inset)
    }
}
