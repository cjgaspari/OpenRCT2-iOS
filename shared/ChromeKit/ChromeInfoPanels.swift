/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Shared information panels (one implementation for Mac and iPhone/iPad):
 * Recent Messages, About, Changelog, Object Load Error, New Campaign and the
 * progress / network status card. Moved from the Mac MacRecentNews.swift,
 * MacAboutPanel.swift, MacOptionsCheats.swift and MacDensePanels.swift.
 *****************************************************************************/

import SwiftUI

/// The shared view for a panel request. Platforms wrap it in their host
/// (Mac NSPanel, iOS sheet) but never replace it.
struct ChromePanelContent: View {
    let request: ChromePanelRequest
    var progress: ChromeProgressModel? = nil

    var body: some View {
        switch request.kind {
        case .options:
            ChromeOptionsPanel()
        case .cheats:
            ChromeCheatsPanel()
        case .themes:
            ChromeThemesPanel()
        case .newCampaign:
            ChromeNewCampaignPanel(campaignType: Int16(truncatingIfNeeded: request.arg))
        case .recentNews:
            ChromeRecentNewsPanel()
        case .about:
            ChromeAboutPanel()
        case .objectLoadError:
            ChromeObjectLoadErrorPanel(path: request.text, rows: request.detail)
        case .shortcutKeys:
            ChromeShortcutKeysPanel()
        case .customCurrency:
            ChromeCustomCurrencyPanel()
        case .debugPaint:
            ChromeDebugPaintPanel()
        case .transparency:
            ChromeTransparencyPanel()
        case .viewClipping:
            ChromeViewClippingPanel()
        case .assetPacks:
            ChromeAssetPacksPanel()
        case .changelog:
            ChromeChangelogPanel(personality: request.arg)
        case .progress, .networkStatus:
            if let progress {
                ChromeProgressPanel(model: progress)
            }
        case .glassStyleLab:
            ChromeGlassStyleLabPanel()
        case .uiLab:
            ChromeUILabPanel()
        }
    }
}

// MARK: - Recent messages

struct ChromeRecentNewsPanel: View {
    private struct Row: Identifiable {
        var id: Int { index }
        let index: Int
        let date: String
        let text: String
        let hasSubject: Bool
        let hasLocation: Bool
    }

    @State private var selected: Int?
    @State private var items: [Row] = []
    @Environment(\.chromeGlass) private var glass

    private var messageCountLabel: String {
        switch items.count {
        case 0: return "No messages"
        case 1: return "1 message"
        default: return "\(items.count) messages"
        }
    }

    var body: some View {
        let labels = ChromeBrowserLabels(glass)
        VStack(spacing: 0) {
            #if os(macOS)
            // Title in the NSPanel titlebar; Close = traffic lights only.
            Color.clear
                .frame(height: 18)
            #endif

            List {
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.date)
                            .font(ChromePanelFont.newsDate)
                            .foregroundStyle(labels.secondary)
                        Text(item.text)
                            .font(ChromePanelFont.newsText)
                            .foregroundStyle(labels.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .chromeBrowserRow(selected: selected == item.index)
                    .onTapGesture {
                        selected = item.index
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            #if os(macOS)
            .environment(\.defaultMinListRowHeight, 28)
            .padding(4)
            .chromeBrowserPlate()
            .padding(.horizontal, 10)
            #endif

            footer(labels)
        }
        .background(Color.clear)
        .onAppear { reload() }
    }

    private func footer(_ labels: ChromeBrowserLabels) -> some View {
        HStack(spacing: 8) {
            Text(messageCountLabel)
                .font(ChromePanelFont.caption)
                .foregroundStyle(labels.secondary)
            Button {
                OpenRCT2ChromeNewsRefresh()
                reload()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.glass)
            .chromePanelControl()
            .help("Refresh")
            .accessibilityLabel("Refresh")
            Spacer()
            if let selected, let item = items.first(where: { $0.index == selected }) {
                if item.hasSubject {
                    Button {
                        OpenRCT2ChromeNewsOpenSubject(Int32(item.index))
                        closeOnTouch()
                    } label: {
                        Label("Open", systemImage: "info.circle")
                    }
                    .buttonStyle(.glass)
                    .chromePanelControl()
                }
                if item.hasLocation {
                    Button {
                        OpenRCT2ChromeNewsLocate(Int32(item.index))
                        closeOnTouch()
                    } label: {
                        Label("Locate", systemImage: "location.viewfinder")
                    }
                    .buttonStyle(.glass)
                    .chromePanelControl()
                }
            }
        }
        .padding(.horizontal, ChromeBrowserMetrics.contentInset)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The sheet would cover the subject window or the located spot on
    /// iPhone/iPad; the Mac panel floats beside the park and stays open.
    private func closeOnTouch() {
        #if os(iOS)
        ChromePanels.presenter?.close(.recentNews)
        #endif
    }

    private func reload() {
        let count = Int(OpenRCT2ChromeNewsCount())
        items = (0..<count).map { index in
            Row(
                index: index,
                date: chromeReadString(capacity: 128) { OpenRCT2ChromeNewsGetDate(Int32(index), $0, $1) },
                text: Self.cleanNewsText(
                    chromeReadString(capacity: 1024) { OpenRCT2ChromeNewsGetText(Int32(index), $0, $1) }),
                hasSubject: OpenRCT2ChromeNewsHasSubject(Int32(index)),
                hasLocation: OpenRCT2ChromeNewsHasLocation(Int32(index))
            )
        }
        if selected == nil, let first = items.first {
            selected = first.index
        } else if let current = selected, !items.contains(where: { $0.index == current }) {
            selected = items.first?.index
        }
    }

    /// Format leftovers like `{NEWLINE}` / literal "NEWLINE".
    private static func cleanNewsText(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "NEWLINE", with: "\n")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - About

struct ChromeAboutPanel: View {
    private let version = chromeReadString { OpenRCT2ChromeVersionString($0, $1) }
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        #if os(macOS)
        // Mid-legibility Lab plate; Close = traffic lights only.
        ChromePanelSurface(padding: 24, cornerRadius: 14) {
            VStack(spacing: 16) {
                rows
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        #else
        List {
            Section {
                rows
            }
            .frame(maxWidth: .infinity)
            .listRowSeparator(.hidden)
            Section {
                Button("Changelog…") { ChromeRelatedWindow.changelog.open() }
                Button("Contributors…") { ChromeRelatedWindow.contributors.open() }
            }
        }
        .listStyle(.insetGrouped)
        #endif
    }

    @ViewBuilder
    private var rows: some View {
        let labels = ChromeBrowserLabels(glass)
        Text("OpenRCT2")
            #if os(macOS)
            .font(.system(size: 22, weight: .semibold))
            #else
            .font(.title2.weight(.semibold))
            #endif
            .foregroundStyle(labels.primary)
        Text("An open-source re-implementation of RollerCoaster Tycoon 2.")
            .font(.body)
            .multilineTextAlignment(.center)
            .foregroundStyle(labels.secondary)
            .padding(.horizontal)
        Text(version)
            .font(.caption.monospaced())
            .foregroundStyle(labels.primary)
            .multilineTextAlignment(.center)
            .textSelection(.enabled)
        Button("Copy Version") {
            ChromePasteboard.copy(version)
        }
        .buttonStyle(.glass)
        #if os(macOS)
        // The classic About window's Changelog and Contributors buttons; on
        // iPhone/iPad they are list rows below.
        HStack(spacing: 12) {
            Button("Changelog…") { ChromeRelatedWindow.changelog.open() }
            Button("Contributors…") { ChromeRelatedWindow.contributors.open() }
        }
        .buttonStyle(.glass)
        #endif
    }
}

/// The Mac content plate under a panel (Style Lab dimming); iPhone/iPad
/// sheets keep their system background.
struct ChromePanelSurface<Content: View>: View {
    var padding: CGFloat = 8
    var cornerRadius: CGFloat? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            #if os(macOS)
            .background(ChromeTextPlate(cornerRadius: cornerRadius).padding(4))
            #endif
    }
}

// MARK: - Changelog / contributors / new version

struct ChromeChangelogPanel: View {
    let personality: Int32
    @State private var text: String = ""

    var body: some View {
        ScrollView {
            Text(text)
                .font(ChromePanelFont.longText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
                .padding(10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            text = chromeReadString(capacity: 512 * 1024) { buffer, length in
                _ = OpenRCT2ChromeChangelogGetText(personality, buffer, length)
            }
        }
    }
}

// MARK: - Object load error

struct ChromeObjectLoadErrorPanel: View {
    let path: String
    let rows: String

    private var lines: [String] {
        rows.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Group {
                Text("Missing objects — the park could not load all required objects.")
                    .font(ChromePanelFont.row)
                Text(path)
                    .font(ChromePanelFont.captionMono)
                    .lineLimit(2)
                    .foregroundStyle(.secondary)
            }
            #if os(iOS)
            .padding(.horizontal)
            #endif
            List(lines, id: \.self) { line in
                Text(line)
                    .font(ChromePanelFont.rowMono)
                    .textSelection(.enabled)
            }
            #if os(macOS)
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            #else
            .listStyle(.insetGrouped)
            #endif
            HStack {
                Button("Copy All") {
                    ChromePasteboard.copy(rows)
                }
                .chromePanelControl()
                Spacer()
            }
            #if os(iOS)
            .buttonStyle(.bordered)
            .padding(.horizontal)
            .padding(.bottom, 8)
            #endif
        }
        .chromePanelPadding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - New campaign

struct ChromeNewCampaignPanel: View {
    let campaignType: Int16
    @State private var rides: [String] = []
    @State private var selected: Int = 0
    @State private var weeks: Double = 2

    var body: some View {
        ChromePanelForm {
            if !rides.isEmpty {
                Picker("Target", selection: $selected) {
                    ForEach(rides.indices, id: \.self) { index in
                        Text(rides[index]).tag(index)
                    }
                }
                .chromePanelControl()
            }
            HStack {
                Text("Weeks")
                Stepper(value: $weeks, in: 2...12, step: 1) {
                    Text("\(Int(weeks))")
                        .monospacedDigit()
                        .frame(minWidth: 24, alignment: .trailing)
                }
                .chromePanelControl()
            }
            Button("Start Campaign") {
                OpenRCT2ChromeCampaignStart(campaignType, Int32(selected), Int32(weeks))
                #if os(iOS)
                ChromePanels.presenter?.close(.newCampaign)
                #endif
            }
            .chromePanelControl()
        }
        .onAppear { reload() }
    }

    private func reload() {
        let count = Int(OpenRCT2ChromeCampaignRideCount(campaignType))
        rides = (0..<count).map { index in
            chromeReadString(capacity: 128) { OpenRCT2ChromeCampaignRideName(campaignType, Int32(index), $0, $1) }
        }
        selected = 0
    }
}

// MARK: - Progress / network status

struct ChromeProgressPanel: View {
    @Bindable var model: ChromeProgressModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.caption)
                .font(ChromePanelFont.body)
                .lineLimit(2)
            if model.total > 0 {
                ProgressView(value: Double(model.current), total: Double(model.total))
                    .chromePanelControl()
                Text("\(model.current) of \(model.total)")
                    .font(ChromePanelFont.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            } else {
                ProgressView()
                    .chromePanelControl()
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
