/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// A capsule of glass toolbar buttons on one shared plate, with the buttons
/// unioned so they blend and morph together. The Mac HUD toolbar groups and
/// the iPhone Duo inner-display toolbar both use it.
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

/// A horizontal toolbar of catalog groups (build, park, windows), one glass
/// capsule per group. It scrolls when narrower than its content. Shown on the
/// iPhone Duo inner display; built from the same catalog as the Mac menus.
struct ChromeToolbarStrip: View {
    var sections: [ChromeMenuSection] = ChromeToolbarStrip.defaultSections
    var onSelect: (ChromeMenuItem) -> Void
    @Environment(\.chromeGlass) private var glass

    private var groups: some View {
        HStack(spacing: glass.clusterSpacing * 1.5) {
            ForEach(sections) { section in
                ChromeToolbarGroup(items: section.items, unionID: section.id, spacing: 2) { item in
                    GlassIconButton(
                        systemImage: item.systemImage,
                        fallbackImage: item.fallbackImage,
                        accessibilityLabel: item.title,
                        accessibilityIdentifier: "openrct2.chrome.toolbar.\(item.id)"
                    ) {
                        onSelect(item)
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(section.title)
            }
        }
    }

    static let defaultSections: [ChromeMenuSection] = [
        .init(id: "build", title: "Build", items: ChromeMenuCatalog.build),
        .init(id: "park", title: "Park", items: ChromeMenuCatalog.park),
        .init(id: "windows", title: "Windows", items: ChromeMenuCatalog.viewWindows),
    ]

    var body: some View {
        // Full width when it fits (and as the measured ideal size); scrolls
        // when the pane is narrower.
        ViewThatFits(in: .horizontal) {
            groups
            ScrollView(.horizontal) {
                groups
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
        .accessibilityIdentifier("openrct2.chrome.toolbarStrip")
    }
}
