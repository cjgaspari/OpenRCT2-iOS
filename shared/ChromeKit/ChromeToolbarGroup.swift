/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// A capsule of glass toolbar buttons on one shared plate, with the buttons
/// unioned so they blend and morph together. The desktop toolbar groups (Mac
/// HUD, large-screen iPhone/iPad) use it.
struct ChromeToolbarGroup<Item: Identifiable, ItemView: View>: View {
    let items: [Item]
    let unionID: String
    /// Tinted clear-glass plate (Mac HUD look). Nil uses the token glass.
    var plateTint: Color?
    var plateOpacity: Double = 0
    /// Black dimming under the plate, dropped under Reduce Transparency.
    var dimming: Double = 0
    var spacing: CGFloat = 6
    var scale: CGFloat = 1
    @ViewBuilder var itemView: (Item) -> ItemView

    @Environment(\.chromeGlass) private var glass
    @Namespace private var glassNS

    var body: some View {
        let pitch = spacing * scale
        GlassEffectContainer(spacing: pitch + 18) {
            HStack(spacing: pitch) {
                ForEach(items) { item in
                    itemView(item)
                        .glassEffectUnion(id: unionID, namespace: glassNS)
                }
            }
            .padding(.horizontal, 10 * scale)
            .padding(.vertical, 8 * scale)
            .background(Color.black.opacity(glass.boost(dimming)), in: Capsule())
            // Reduce Transparency / Increase Contrast: untinted token glass.
            .glassEffect(plate, in: .capsule)
        }
    }

    private var plate: Glass {
        if let plateTint, glass.allowsOpacityBoosts {
            return .clear.tint(plateTint.opacity(plateOpacity))
        }
        return glass.glass
    }
}
