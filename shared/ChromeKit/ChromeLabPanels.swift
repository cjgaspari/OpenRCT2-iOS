/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *
 * Shared Options → Interface rows (glass HUD prefs and glass toolbar
 * buttons), the Glass Style Lab and the UI Lab (moved from the Mac
 * MacPanelPresenter.swift, MacGlassStyleLab.swift and MacUILab.swift). The
 * Mac keeps its floating utility panels; iPhone/iPad shows them as panel
 * sheets in the compact list style.
 *****************************************************************************/

import SwiftUI

// MARK: - Options → Interface

/// Glass HUD prefs and the glass toolbar button list. On iPhone/iPad they
/// drive the shared desktop toolbar (the Mac interface on large screens).
struct ChromeInterfaceRows: View {
    @Bindable private var prefs = ChromeUILabPrefs.shared

    var body: some View {
        let _ = prefs.toolbarEpoch
        glassScaleControls
        #if os(macOS)
        // iPhone/iPad has no news toast.
        newsToastEdgePicker
        #endif
        toolbarIconModePicker
        Toggle("Tint toolbar icons by group", isOn: $prefs.tintToolbarIcons)
            .chromePanelControl()
        #if os(iOS)
        Section("Layout") {
            Toggle("Always use simplified iPhone layout", isOn: alwaysSimplifiedLayout)
                .chromePanelControl()

            Picker("Default Build view", selection: defaultBuildView) {
                ForEach(ParkChromeBuildView.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.menu)
            .chromePanelControl()
        }
        #endif
        Section("Toolbar visibility") {
            ForEach(ChromeToolbarItem.optionsList.filter(\.isAvailableOnThisPlatform)) { item in
                Toggle(item.help, isOn: item.shownBinding)
                    .chromePanelControl()
            }
        }
        ForEach(ChromeToolbarCluster.allCases) { group in
            let items = ChromeToolbarItem.ordered(in: group).filter { $0.isAvailableOnThisPlatform }
            if !items.isEmpty {
                Section("Toolbar order — \(group.title)") {
                    ForEach(items) { item in
                        toolbarOrderRow(item: item, group: group, items: items)
                    }
                }
            }
        }
        Section {
            Button("Restore toolbar defaults") {
                ChromeToolbarItem.restoreToolbarCustomizationDefaults()
            }
            .chromePanelControl()
        }
    }

    private var newsToastEdgePicker: some View {
        Picker("News toast", selection: $prefs.newsToastEdge) {
            ForEach(ChromeNewsToastEdge.allCases) { edge in
                Text(edge.title).tag(edge)
            }
        }
        .pickerStyle(.segmented)
        .chromePanelControl()
    }

    private var toolbarIconModePicker: some View {
        Picker("Toolbar icons", selection: $prefs.toolbarIconMode) {
            ForEach(ChromeToolbarIconMode.allCases) { mode in
                Text(mode.title).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .chromePanelControl()
    }

    private var glassScaleControls: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Glass UI size")
                Spacer()
                Text("\(Int((prefs.glassChromeScale * 100).rounded()))%")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Slider(value: $prefs.glassChromeScale, in: 1.0...2.0, step: 0.25)
                .chromePanelControl()
            Text("Default 100% is the smallest glass HUD. Separate from classic window scale.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func toolbarOrderRow(item: ChromeToolbarItem, group: ChromeToolbarCluster, items: [ChromeToolbarItem]) -> some View {
        HStack(spacing: 10) {
            Label(item.help, systemImage: item.sfSymbol)
                .lineLimit(1)
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                Button {
                    ChromeToolbarItem.move(item, in: group, delta: -1)
                } label: {
                    Image(systemName: "arrow.up")
                }
                .buttonStyle(.glass)
                .chromePanelControl()
                .disabled(items.first == item)
                .accessibilityLabel("Move \(item.help) up")

                Button {
                    ChromeToolbarItem.move(item, in: group, delta: 1)
                } label: {
                    Image(systemName: "arrow.down")
                }
                .buttonStyle(.glass)
                .chromePanelControl()
                .disabled(items.last == item)
                .accessibilityLabel("Move \(item.help) down")
            }
        }
    }

    #if os(iOS)
    private var alwaysSimplifiedLayout: Binding<Bool> {
        Binding(
            get: {
                UserDefaults.standard.bool(forKey: "openrct2.touch.alwaysSimplifiedLayout")
            },
            set: { newValue in
                UserDefaults.standard.set(newValue, forKey: "openrct2.touch.alwaysSimplifiedLayout")
                NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
            }
        )
    }

    private var defaultBuildView: Binding<ParkChromeBuildView> {
        Binding(
            get: {
                UserDefaults.standard.string(forKey: "openrct2.touch.defaultBuildView")
                    .flatMap(ParkChromeBuildView.init(rawValue:)) ?? .bubbles
            },
            set: { newValue in
                UserDefaults.standard.set(newValue.rawValue, forKey: "openrct2.touch.defaultBuildView")
                NotificationCenter.default.post(name: .openRCT2ChromePrefsDidChange, object: nil)
            }
        )
    }
    #endif
}

// MARK: - Lab containers

/// Mac: a scrolling stack of group boxes (the floating lab panel). iPhone/iPad:
/// an inset-grouped list, one section per group.
private struct ChromeLabForm<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        #if os(macOS)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                content()
            }
            .padding(14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #else
        List {
            content()
        }
        .listStyle(.insetGrouped)
        #endif
    }
}

private struct ChromeLabGroup<Content: View>: View {
    let title: String
    var spacing: CGFloat = 10
    @ViewBuilder var content: () -> Content

    var body: some View {
        #if os(macOS)
        GroupBox(title) {
            VStack(alignment: .leading, spacing: spacing) {
                content()
            }
            .padding(6)
        }
        #else
        Section(title) {
            content()
        }
        #endif
    }
}

/// Mac-only heading (the iPhone/iPad sheet shows the title in its bar).
private struct ChromeLabHeader: View {
    let title: String
    let caption: String

    var body: some View {
        #if os(macOS)
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.title3.weight(.semibold))
            Text(caption)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        #endif
    }
}

// MARK: - Glass Style Lab

/// Every knob applies at once: the shared glass tokens on both platforms, and
/// the Mac's AppKit glass panels.
struct ChromeGlassStyleLabPanel: View {
    @Bindable private var knobs = ChromeGlassStyleKnobs.shared

    var body: some View {
        ChromeLabForm {
            ChromeLabHeader(
                title: "Glass Style Lab",
                caption: "Live knobs → open scenario / load panels. Develop menu, ⌥⌘G."
            )

            ChromeLabGroup(title: "Glass chrome") {
                Toggle("Clear glass (off = Regular, locked default)", isOn: binding(\.useClearGlass))
                labeledSlider("Corner radius", value: binding(\.cornerRadius), range: 0...36)
                #if os(macOS)
                // Tint and appearance style the Mac NSGlassEffectView panels;
                // iPhone/iPad panels are system sheets.
                Toggle("Tint enabled", isOn: binding(\.tintEnabled))
                if knobs.tintEnabled {
                    labeledSlider("Tint hue", value: binding(\.tintHue), range: 0...1)
                    labeledSlider("Tint saturation", value: binding(\.tintSaturation), range: 0...1)
                    labeledSlider("Tint brightness", value: binding(\.tintBrightness), range: 0...1)
                    labeledSlider("Tint opacity", value: binding(\.tintOpacity), range: 0...1)
                }
                Toggle("Force darkAqua appearance", isOn: binding(\.forceDarkAqua))
                #endif
            }

            ChromeLabGroup(title: "Text plates / frost") {
                Toggle("Localized frost (off = full wash)", isOn: binding(\.localizedFrost))
                Toggle("thinMaterial under text", isOn: binding(\.useThinMaterial))
                labeledSlider("Material opacity", value: binding(\.materialOpacity), range: 0...1)
                labeledSlider("Dark dimming", value: binding(\.dimmingOpacity), range: 0...1)
                labeledSlider("Plate corner radius", value: binding(\.plateCornerRadius), range: 0...24)
            }

            ChromeLabGroup(title: "Labels") {
                labeledSlider("Primary white", value: binding(\.primaryWhite), range: 0...1)
                labeledSlider("Secondary white", value: binding(\.secondaryWhite), range: 0...1)
                labelPreview
            }

            #if os(macOS)
            // Close = traffic lights only.
            HStack {
                Button("Reset defaults") {
                    knobs.resetDefaults()
                }
                .buttonStyle(.bordered)
                Spacer()
            }
            #else
            Section {
                Button("Reset defaults") {
                    knobs.resetDefaults()
                }
            }
            #endif
        }
    }

    private var labelPreview: some View {
        HStack {
            Text("Aa primary")
                .foregroundStyle(knobs.primaryLabel)
                .font(.title3.weight(.semibold))
            Text("Aa secondary")
                .foregroundStyle(knobs.secondaryLabel)
                .font(.caption)
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                LinearGradient(
                    colors: [.cyan, .blue, .white],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                ChromeTextPlate(cornerRadius: 8)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .environment(\.chromeGlassBase, knobs.tokens)
    }

    private func binding(_ keyPath: ReferenceWritableKeyPath<ChromeGlassStyleKnobs, Bool>) -> Binding<Bool> {
        Binding(
            get: { knobs[keyPath: keyPath] },
            set: {
                knobs[keyPath: keyPath] = $0
                knobs.applyChrome()
            }
        )
    }

    private func binding(_ keyPath: ReferenceWritableKeyPath<ChromeGlassStyleKnobs, Double>) -> Binding<Double> {
        Binding(
            get: { knobs[keyPath: keyPath] },
            set: {
                knobs[keyPath: keyPath] = $0
                knobs.applyChrome()
            }
        )
    }

    private func labeledSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.caption)
                Spacer()
                Text(value.wrappedValue, format: .number.precision(.fractionLength(2)))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
                .chromePanelControl()
        }
    }
}

// MARK: - UI Lab

/// Per-surface native vs classic switches, persisted. Surfaces with no
/// iPhone/iPad counterpart are left out there (`ChromeUISurface.isAvailable`).
struct ChromeUILabPanel: View {
    @Bindable private var prefs = ChromeUILabPrefs.shared

    private var grouped: [(String, [ChromeUISurface])] {
        let order = ["Title & chrome", "Dialogs", "Browsers", "Panels"]
        let dict = Dictionary(grouping: ChromeUISurface.allCases.filter(\.isAvailable), by: \.group)
        return order.compactMap { key in
            guard let items = dict[key] else { return nil }
            return (key, items)
        }
    }

    var body: some View {
        ChromeLabForm {
            ChromeLabHeader(
                title: "UI Lab",
                caption: "Every native surface can revert to classic. Persisted. Develop menu, ⌥⌘U."
            )

            ChromeLabGroup(title: "Loading", spacing: 8) {
                Toggle("Prefer classic in-game progress (default)", isOn: $prefs.preferClassicProgress)
                    .chromePanelControl()
                #if os(macOS)
                Text("When on, Progress/loading uses the engine window instead of the macOS spinner.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                #else
                Text("When on, Progress/loading uses the engine window instead of the progress card.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                #endif
            }

            ChromeLabGroup(title: "Park glass HUD", spacing: 8) {
                #if os(macOS)
                // iPhone/iPad has no news toast.
                Picker("News toast", selection: $prefs.newsToastEdge) {
                    ForEach(ChromeNewsToastEdge.allCases) { edge in
                        Text(edge.title).tag(edge)
                    }
                }
                .pickerStyle(.segmented)
                .chromePanelControl()
                #endif
                glassScaleControls
                toolbarIconModePicker
                Toggle("Tint toolbar icons by group", isOn: $prefs.tintToolbarIcons)
                    .chromePanelControl()
                Text("Soft session/construct/manage colors on icons (off by default). Toolbar list: Options → Interface.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            ForEach(grouped, id: \.0) { group, surfaces in
                ChromeLabGroup(title: group, spacing: 6) {
                    ForEach(surfaces) { surface in
                        Toggle(surface.title, isOn: prefs.binding(for: surface))
                            .chromePanelControl()
                            .disabled(surface == .progress && prefs.preferClassicProgress)
                    }
                }
            }

            #if os(macOS)
            // Close = traffic lights only.
            HStack {
                Button("Reset defaults") { prefs.resetDefaults() }
                    .buttonStyle(.bordered)
                Spacer()
                Button("Glass Style Lab…") { openGlassStyleLab() }
                    .buttonStyle(.bordered)
            }
            #else
            Section {
                Button("Reset defaults") { prefs.resetDefaults() }
                Button("Glass Style Lab…") { openGlassStyleLab() }
            }
            #endif
        }
    }

    private func openGlassStyleLab() {
        _ = ChromePanels.presenter?.present(ChromePanelRequest(kind: .glassStyleLab))
    }

    private var toolbarIconModePicker: some View {
        Picker("Toolbar icons", selection: $prefs.toolbarIconMode) {
            ForEach(ChromeToolbarIconMode.allCases) { mode in
                Text(mode.title).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .chromePanelControl()
    }

    private var glassScaleControls: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Glass UI size")
                Spacer()
                Text("\(Int((prefs.glassChromeScale * 100).rounded()))%")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .font(.caption)
            Slider(value: $prefs.glassChromeScale, in: 1.0...2.0, step: 0.25)
                .chromePanelControl()
            Text("1.0× is the default (smallest). Independent of classic window scale.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
