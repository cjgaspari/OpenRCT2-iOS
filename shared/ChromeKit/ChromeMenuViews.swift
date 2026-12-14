/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// Two-line menu or sheet row: title, subtitle, and a coloured catalog symbol.
struct ChromeMenuRow: View {
    let item: ChromeMenuItem

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.body.weight(.semibold))
                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            ChromeSymbol(item: item)
        }
    }
}

struct ChromeMenuLabel: View {
    let item: ChromeMenuItem

    var body: some View {
        // Plain SF Symbol so the icon adopts the menu's label colour in light/dark.
        Label(item.title, systemImage: item.systemImage)
    }
}

/// Palette when the symbol has two layers (snow cap, canopy/trunk, water highlight);
/// hierarchical otherwise so a single tint still has depth.
struct ChromeSymbol: View {
    let systemImage: String
    var primary: Color
    var secondary: Color?

    init(systemImage: String, primary: Color, secondary: Color? = nil) {
        self.systemImage = systemImage
        self.primary = primary
        self.secondary = secondary
    }

    init(item: ChromeMenuItem) {
        let style = ChromeSymbolStyle.colors(for: item.id)
        self.systemImage = item.systemImage
        self.primary = style.primary
        self.secondary = style.secondary
    }

    var body: some View {
        let image = Image(systemName: systemImage)
        if let secondary {
            image
                .symbolRenderingMode(.palette)
                .foregroundStyle(primary, secondary)
        } else {
            image
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(primary)
        }
    }
}

private enum ChromeSymbolStyle {
    static func colors(for id: String) -> (primary: Color, secondary: Color?) {
        switch id {
        case "ride":
            return (.blue, .cyan)
        case "scenery", "seeThroughScenery":
            return (.green, .mint)
        case "paths":
            return (.brown, .gray)
        case "land":
            return (.white, Color(red: 0.45, green: 0.28, blue: 0.14))
        case "water":
            return (.blue, .teal)
        case "clear":
            return (.orange, .yellow)
        case "rides", "seeThroughRides":
            return (.indigo, .purple)
        case "park":
            return (.green, .yellow)
        case "staff", "showStaff":
            return (.blue, .indigo)
        case "guests", "showGuests":
            return (.purple, .pink)
        case "finances":
            return (.green, .mint)
        case "research":
            return (.teal, .purple)
        case "news":
            return (.blue, .gray)
        case "map":
            return (.green, .brown)
        case "viewOptions":
            return (.blue, .cyan)
        case "viewport":
            return (.indigo, .blue)
        case "clip":
            return (.gray, nil)
        case "transparency":
            return (.purple, .blue)
        case "underground":
            return (.brown, .gray)
        case "pathIssues":
            return (.orange, .red)
        case "heightMarks":
            return (.yellow, .brown)
        case "save":
            return (.blue, .cyan)
        case "options":
            return (.gray, .blue)
        case "cheats":
            return (.purple, .pink)
        case "inspector":
            return (.orange, .yellow)
        case "about":
            return (.blue, .cyan)
        case "quit":
            return (.red, nil)
        default:
            return (.accentColor, nil)
        }
    }
}
