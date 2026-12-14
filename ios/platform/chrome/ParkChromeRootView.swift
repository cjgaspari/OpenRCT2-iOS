/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// The whole park chrome in one SwiftUI tree, hosted by one pass-through
/// `ParkChromeHostingController`. Compact screens and a folded iPhone Duo get
/// the simplified touch chrome, placed by `ChromeRegionLayout` per
/// `ChromeRegion` (top bar, bottom bar, trailing rail); a large screen (the
/// open Duo inner display, iPad) gets the shared Mac desktop chrome unless
/// the user keeps the simplified layout. Inert anchors present the sheets,
/// so open sheets survive a mode switch.
struct ParkChromeRootView: View {
    @Bindable var model: ParkChromeModel
    var scenarioModel: ScenarioPickerModel
    var loadSaveModel: LoadSaveModel
    var panelCenter: ParkChromePanelCenter
    var layout: ParkChromeLayoutContext

    var body: some View {
        let inputs = layout.inputs
        let mode = ChromeRegionPlanner.interfaceMode(inputs, alwaysSimplified: model.alwaysSimplifiedLayout)
        Group {
            if mode == .desktop {
                ZStack {
                    if model.isTitleStartupOpen {
                        TitleStartupView(model: model)
                    }
                    if model.isParkOpen {
                        DesktopParkChrome(model: model, layout: layout)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .coordinateSpace(.named(desktopChromeSpace))
                .onPreferenceChange(DesktopHitFramesKey.self) { frames in
                    layout.recordDesktop(frames)
                }
            } else {
                ZStack {
                    if model.isTitleStartupOpen {
                        TitleStartupView(model: model)
                    }
                    simplified(inputs)
                }
                .ignoresSafeArea()
            }
        }
        .onChange(of: mode, initial: true) { _, newMode in
            NSLog("[OpenRCT2Touch] native chrome: interface mode %@", newMode.rawValue)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("openrct2.touch.parkChrome")
        .background {
            ZStack {
                Color.clear
                    .sheet(isPresented: $model.isShowingViewTools) {
                        ViewToolsSheet(model: model)
                    }
                    .sheet(isPresented: $model.isShowingBuildTools) {
                        BuildToolsSheet(model: model)
                    }
                ScenarioPickerRootView(model: scenarioModel)
                LoadSaveRootView(model: loadSaveModel)
                ParkChromePanelAnchor(center: panelCenter)
            }
            .allowsHitTesting(false)
        }
        .overlay(alignment: .bottom) {
            ParkChromeStatusOverlay(center: panelCenter)
        }
        // Shared glass tokens (chrome, browsers, panel sheets) follow the
        // Glass Style Lab knobs live.
        .chromeGlassStyleLabTokens()
    }

    private func simplified(_ inputs: ChromeRegionInputs) -> some View {
        let axes = ChromeRegionPlanner.axes(inputs, buildTrayItems: parkChromeBuildTrayItemCount)
        return ChromeRegionLayout(inputs: inputs, onPlace: layout.record) {
            if model.isParkOpen {
                StatusMenu(model: model)
                    .chromeSlot(.status)
                PlaybackCluster(model: model, axis: axes.playback)
                    .chromeSlot(.playback)
                ViewRotateCluster(model: model, axis: axes.view)
                    .chromeSlot(.view)
                BuildCluster(model: model, trayAxis: axes.buildTray, hammerLeads: axes.buildHammerLeads)
                    .chromeSlot(.build)
            }
        }
    }
}

private struct TitleStartupView: View {
    let model: ParkChromeModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(spacing: 10) {
                titleAction("New Game", icon: "sparkles", action: .newGame)
                titleAction("Load Game", icon: "folder.fill", action: .loadGamePrompt)
                titleAction("Options", icon: "gearshape.fill", action: .options)
                titleAction("About", icon: "info.circle.fill", action: .about)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .frame(maxWidth: 420)
            .glassEffect(.regular, in: .rect(cornerRadius: 22, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("openrct2.touch.titleStartup")
        .allowsHitTesting(true)
    }

    private func titleAction(_ title: String, icon: String, action: ChromeAction) -> some View {
        Button {
            model.queue(action, extra: 0)
        } label: {
            Label(title, systemImage: icon)
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: 44)
                .padding(.horizontal, 14)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .accessibilityIdentifier("openrct2.touch.titleStartup.\(action.rawValue)")
    }
}

struct BuildToolsSheet: View {
    var model: ParkChromeModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ChromeToolsSheetScaffold(title: "Build", onClose: dismissSheet) {
            List {
                ParkToolsButtonSection(title: nil, items: ChromeMenuCatalog.build, onSelect: select)
            }
            .listStyle(.plain)
            .modifier(ClearListBackground())
        }
    }

    private func select(_ item: ChromeMenuItem) {
        dismissSheet()
        model.queue(item.action)
    }

    private func dismissSheet() {
        model.isShowingBuildTools = false
        dismiss()
    }
}

struct ViewToolsSheet: View {
    @Bindable var model: ParkChromeModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ChromeToolsSheetScaffold(title: "View", onClose: dismissSheet) {
            List {
                ParkToolsButtonSection(title: "Windows", items: ChromeMenuCatalog.viewWindows, onSelect: select)

                Section("Options") {
                    Toggle(isOn: $model.swapBottomControls) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Swap bottom controls")
                                    .font(.body.weight(.semibold))
                                Text("View and Build trade edges")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            ChromeSymbol(
                                systemImage: "arrow.left.arrow.right",
                                primary: .blue,
                                secondary: .cyan)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("openrct2.touch.swapBottomControls")

                    Toggle(isOn: $model.alwaysSimplifiedLayout) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Always use simplified iPhone layout")
                                    .font(.body.weight(.semibold))
                                Text("Keep these controls on large screens instead of the Mac toolbar")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            ChromeSymbol(systemImage: "iphone", primary: .blue, secondary: .cyan)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("openrct2.touch.alwaysSimplifiedLayout")

                    Picker(selection: $model.defaultBuildView) {
                        ForEach(ParkChromeBuildView.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Default Build view")
                                    .font(.body.weight(.semibold))
                                Text("What the Build hammer opens")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            ChromeSymbol(
                                systemImage: ChromeMenuCatalog.buildSheetSymbol,
                                primary: .orange,
                                secondary: .yellow)
                        }
                    }
                    .pickerStyle(.menu)
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("openrct2.touch.defaultBuildView")

                    ForEach(ChromeMenuCatalog.viewToggles) { item in
                        Toggle(isOn: model.toggleBinding(for: item.action)) {
                            ChromeMenuRow(item: item)
                        }
                        .listRowBackground(Color.clear)
                    }
                }
            }
            .listStyle(.plain)
            .modifier(ClearListBackground())
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Zoom out", systemImage: "minus.magnifyingglass") {
                        model.queue(.zoomOut)
                    }
                    .labelStyle(.iconOnly)
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(.primary)
                    .tint(.primary)
                    .accessibilityIdentifier("openrct2.touch.zoomOut")

                    Button("Zoom in", systemImage: "plus.magnifyingglass") {
                        model.queue(.zoomIn)
                    }
                    .labelStyle(.iconOnly)
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(.primary)
                    .tint(.primary)
                    .accessibilityIdentifier("openrct2.touch.zoomIn")
                }
            }
        }
    }

    private func select(_ item: ChromeMenuItem) {
        dismissSheet()
        model.queue(item.action)
    }

    private func dismissSheet() {
        model.isShowingViewTools = false
        dismiss()
    }
}

private struct ChromeToolsSheetScaffold<Content: View>: View {
    let title: String
    var onClose: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        NavigationStack {
            content()
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", action: onClose)
                    }
                }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationContentInteraction(.scrolls)
        .presentationSizing(.page)
    }
}

private struct ParkToolsButtonSection: View {
    var title: String?
    let items: [ChromeMenuItem]
    let onSelect: (ChromeMenuItem) -> Void

    var body: some View {
        if let title {
            Section(title) {
                rows
            }
        } else {
            Section {
                rows
            }
        }
    }

    private var rows: some View {
        ForEach(items) { item in
            Button {
                onSelect(item)
            } label: {
                ChromeMenuRow(item: item)
            }
            .listRowBackground(Color.clear)
        }
    }
}

private struct ClearListBackground: ViewModifier {
    func body(content: Content) -> some View {
        content.scrollContentBackground(.hidden)
    }
}

/// Inert anchor that presents the shared ChromeKit scenario browser as a
/// native medium sheet, so it reads like the View/Build tools rather than
/// covering the whole scene.
struct ScenarioPickerRootView: View {
    @Bindable var model: ScenarioPickerModel

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .sheet(isPresented: engineDrivenPresentation(model.isPresented, cancel: model.cancel)) {
                ScenarioPickerBrowser(model: model)
                    .modifier(ChromeBrowserSheet())
            }
    }
}

/// Inert anchor for the shared ChromeKit load/save browser sheet.
struct LoadSaveRootView: View {
    @Bindable var model: LoadSaveModel

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .sheet(isPresented: engineDrivenPresentation(model.isPresented, cancel: model.cancel)) {
                LoadSaveBrowser(model: model)
                    .modifier(ChromeBrowserSheet())
            }
    }
}

/// Routes a user swipe-dismiss through the engine cancel path while the engine
/// stays the source of truth for presentation.
private func engineDrivenPresentation(_ isPresented: Bool, cancel: @escaping () -> Void) -> Binding<Bool> {
    Binding(
        get: { isPresented },
        set: { newValue in
            if !newValue, isPresented {
                cancel()
            }
        }
    )
}

/// Medium/large page sheet: works in portrait and landscape on iPhone and iPad.
private struct ChromeBrowserSheet: ViewModifier {
    func body(content: Content) -> some View {
        content
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationContentInteraction(.scrolls)
            .presentationSizing(.page)
    }
}
