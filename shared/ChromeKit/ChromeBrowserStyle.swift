/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// Platform metrics for the shared scenario and load/save browsers. iPhone and
/// iPad keep 44 pt+ rows and Dynamic Type; the Mac keeps its dense panel type.
enum ChromeBrowserMetrics {
    #if os(iOS)
    static let rowMinHeight: CGFloat = 52
    static let rowTitleFont: Font = .body.weight(.semibold)
    static let rowDetailFont: Font = .caption
    static let headerFont: Font = .footnote.weight(.semibold)
    static let detailTitleFont: Font = .title3.bold()
    static let detailBodyFont: Font = .body
    static let detailPaneWidth: CGFloat = 340
    static let listMinWidth: CGFloat = 300
    /// Narrower than this, the scenario browser pushes a detail page instead
    /// of showing list and detail side by side.
    static let columnBreakpoint: CGFloat = 680
    static let contentInset: CGFloat = 16
    static let topInset: CGFloat = 8
    static let primaryControlSize: ControlSize = .large
    #else
    static let rowMinHeight: CGFloat = 28
    static let rowTitleFont: Font = .system(size: 12, weight: .semibold)
    static let rowDetailFont: Font = .system(size: 10)
    static let headerFont: Font = .system(size: 10, weight: .semibold)
    static let detailTitleFont: Font = .headline
    static let detailBodyFont: Font = .system(size: 11)
    static let detailPaneWidth: CGFloat = 260
    static let listMinWidth: CGFloat = 340
    static let columnBreakpoint: CGFloat = 0
    static let contentInset: CGFloat = 10
    /// Clears the transparent NSPanel titlebar (title + traffic lights).
    static let topInset: CGFloat = 18
    static let primaryControlSize: ControlSize = .regular
    #endif
}

/// Label colours for the shared browsers. The Mac draws its panels on dark
/// glass with the Style Lab white levels; iPhone/iPad use system colours.
struct ChromeBrowserLabels {
    let primary: Color
    let secondary: Color

    init(_ glass: ChromeGlassTokens) {
        #if os(macOS)
        primary = Color.white.opacity(glass.primaryLabelOpacity)
        secondary = Color.white.opacity(glass.secondaryLabelOpacity)
        #else
        primary = .primary
        secondary = .secondary
        #endif
    }
}

extension View {
    /// The Mac lays a token text plate under lists and details on its glass
    /// panels; iPhone/iPad sheets keep plain system backgrounds.
    func chromeBrowserPlate() -> some View {
        #if os(macOS)
        background(ChromeTextPlate())
        #else
        self
        #endif
    }

    /// Plain list chrome shared by both browsers: no system selection colour,
    /// no separators, transparent content background.
    func chromeBrowserList() -> some View {
        listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, ChromeBrowserMetrics.rowMinHeight)
    }

    func chromeBrowserRow(selected: Bool) -> some View {
        listRowInsets(EdgeInsets(top: 1, leading: 4, bottom: 1, trailing: 4))
            .listRowSeparator(.hidden)
            .listRowBackground(ChromeSelectionBackground(selected: selected))
    }
}
