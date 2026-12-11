/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Platform styling for the shared native panels. The Mac keeps its dense
 * small controls inside Liquid Glass NSPanels; iPhone/iPad use the compact
 * inset-grouped list style of the Build sheet (44 pt rows, Dynamic Type).
 *****************************************************************************/

import SwiftUI

#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Fonts for panel text that the Mac draws at fixed dense sizes. iPhone/iPad
/// use text styles so Dynamic Type applies.
enum ChromePanelFont {
    #if os(macOS)
    static let row: Font = .system(size: 11)
    static let rowMono: Font = .system(size: 11, design: .monospaced)
    static let caption: Font = .system(size: 10)
    static let captionMono: Font = .system(size: 10, design: .monospaced)
    static let header: Font = .system(size: 10, weight: .semibold)
    static let body: Font = .system(size: 12)
    static let newsDate: Font = .system(size: 10, weight: .semibold)
    static let newsText: Font = .system(size: 12, weight: .medium)
    static let longText: Font = .system(size: 11, design: .monospaced)
    #else
    static let row: Font = .body
    static let rowMono: Font = .body.monospaced()
    static let caption: Font = .footnote
    static let captionMono: Font = .footnote.monospaced()
    static let header: Font = .footnote.weight(.semibold)
    static let body: Font = .body
    static let newsDate: Font = .footnote.weight(.semibold)
    static let newsText: Font = .body
    static let longText: Font = .footnote.monospaced()
    #endif
}

extension View {
    /// Dense small controls on the Mac; default touch-sized controls elsewhere.
    func chromePanelControl() -> some View {
        #if os(macOS)
        controlSize(.small)
        #else
        self
        #endif
    }

    /// Tap-to-select list row. The Mac List selection handles this itself;
    /// iPhone/iPad lists outside edit mode need the tap and a highlight.
    func chromePanelSelectableRow(selected: Bool, onSelect: @escaping () -> Void) -> some View {
        #if os(macOS)
        self
        #else
        contentShape(Rectangle())
            .onTapGesture(perform: onSelect)
            .listRowBackground(selected ? Color.accentColor.opacity(0.18) : Color(uiColor: .secondarySystemGroupedBackground))
        #endif
    }

    /// Padding the Mac panels keep around their content; none in iOS lists.
    func chromePanelPadding(_ length: CGFloat) -> some View {
        #if os(macOS)
        padding(length)
        #else
        self
        #endif
    }
}

/// Settings-style container: a grouped Form on the Mac (small controls), an
/// inset-grouped List on iPhone/iPad.
struct ChromePanelForm<Content: View>: View {
    var macPadding: CGFloat = 8
    @ViewBuilder var content: () -> Content

    var body: some View {
        #if os(macOS)
        Form {
            content()
        }
        .formStyle(.grouped)
        .controlSize(.small)
        .padding(macPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        #else
        List {
            content()
        }
        .listStyle(.insetGrouped)
        #endif
    }
}

/// Tabbed settings: segmented tabs over one grouped Form on the Mac (classic
/// top tabs), one section per tab in a single list on iPhone/iPad.
struct ChromePanelTabs<Rows: View>: View {
    let tabs: [String]
    @ViewBuilder var rows: (String) -> Rows
    @State private var selected: String

    init(tabs: [String], @ViewBuilder rows: @escaping (String) -> Rows) {
        self.tabs = tabs
        self.rows = rows
        _selected = State(initialValue: tabs.first ?? "")
    }

    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            Picker("", selection: $selected) {
                ForEach(tabs, id: \.self) { tab in
                    Text(tab).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .controlSize(.mini)
            .padding(.horizontal, 8)
            .padding(.top, 6)

            Form {
                rows(selected)
            }
            .formStyle(.grouped)
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        #else
        List {
            ForEach(tabs, id: \.self) { tab in
                Section(tab) {
                    rows(tab)
                }
            }
        }
        .listStyle(.insetGrouped)
        #endif
    }
}

/// Tabs whose rows are grouped in sections (Options): segmented tabs over one
/// grouped Form on the Mac, as ChromePanelTabs; on iPhone/iPad a list of the
/// tabs, each opening its own page of sections.
struct ChromePanelGroupedTabs<Page: View>: View {
    let tabs: [String]
    @ViewBuilder var page: (String) -> Page
    #if os(macOS)
    @State private var selected: String
    #endif

    init(tabs: [String], @ViewBuilder page: @escaping (String) -> Page) {
        self.tabs = tabs
        self.page = page
        #if os(macOS)
        _selected = State(initialValue: tabs.first ?? "")
        #endif
    }

    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            Picker("", selection: $selected) {
                ForEach(tabs, id: \.self) { tab in
                    Text(tab).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .controlSize(.mini)
            .padding(.horizontal, 8)
            .padding(.top, 6)

            Form {
                page(selected)
            }
            .formStyle(.grouped)
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        #else
        List {
            ForEach(tabs, id: \.self) { tab in
                NavigationLink(tab) {
                    List {
                        page(tab)
                    }
                    .listStyle(.insetGrouped)
                    .navigationTitle(tab)
                    .navigationBarTitleDisplayMode(.inline)
                }
            }
        }
        .listStyle(.insetGrouped)
        #endif
    }
}

enum ChromePasteboard {
    static func copy(_ text: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #else
        UIPasteboard.general.string = text
        #endif
    }
}
