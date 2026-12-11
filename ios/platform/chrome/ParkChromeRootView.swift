/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

struct ParkChromeRootView: View {
    @Bindable var model: ParkChromeModel

    var body: some View {
        VStack {
            TopChromeBar(model: model)
            Spacer()
            HStack(alignment: .bottom) {
                if model.swapBottomControls {
                    BuildCluster(model: model)
                    Spacer()
                    ParkChromeDockView(model: model)
                } else {
                    ParkChromeDockView(model: model)
                    Spacer()
                    BuildCluster(model: model)
                }
            }
        }
        .padding(.bottom, 8)
        .padding(.horizontal, 16)
        .opacity(model.isParkOpen ? 1 : 0)
        .allowsHitTesting(model.isParkOpen)
    }
}

struct ParkChromeDockView: View {
    @Bindable var model: ParkChromeModel

    var body: some View {
        ViewRotateCluster(model: model, forceVertical: model.isDuoRightChromeActive)
    }
}

/// Keep sheet presentation on a small, always-present chrome host so moving
/// controls between the standard layout and the app-owned Duo rail doesn't
/// replace the presenter above SDL's Metal surface.
struct ParkChromeStatusView: View {
    @Bindable var model: ParkChromeModel

    var body: some View {
        StatusMenu(model: model)
        .sheet(isPresented: $model.isShowingViewTools) {
            ViewToolsSheet(model: model)
        }
        .sheet(isPresented: $model.isShowingBuildTools) {
            BuildToolsSheet(model: model)
        }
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
                    .disabled(model.usesDuoRightChrome)
                    .accessibilityIdentifier("openrct2.touch.swapBottomControls")

                    Toggle(isOn: $model.usesDuoRightChrome) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Duo right-edge chrome")
                                    .font(.body.weight(.semibold))
                                Text("Status along bottom; controls in the Duo right-side safe area")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            ChromeSymbol(
                                systemImage: "sidebar.right",
                                primary: .blue,
                                secondary: .cyan)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .accessibilityIdentifier("openrct2.touch.duoRightChrome")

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
