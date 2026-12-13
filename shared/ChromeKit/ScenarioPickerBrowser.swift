/*****************************************************************************
 * Copyright (c) 2026 OpenRCT2 Touch contributors
 *
 * OpenRCT2 Touch is licensed under the GNU General Public License version 3.
 *****************************************************************************/

import SwiftUI

/// Scenario picker shared by the iPhone/iPad sheet and the Mac glass panel,
/// driven by `ScenarioPickerModel`. Layout follows the Mac design: a source
/// selector, the scenario list, and a detail pane with the park preview and a
/// Start button. Narrow iPhone widths push the detail as a page instead.
struct ScenarioPickerBrowser: View {
    @Bindable var model: ScenarioPickerModel
    #if os(iOS)
    @State private var path: [ScenarioPickerScenario] = []
    #endif

    var body: some View {
        #if os(iOS)
        NavigationStack(path: $path) {
            content
                .navigationTitle(model.snapshot?.title ?? "Select Scenario")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        ScenarioCloseButton(model: model)
                    }
                }
                .navigationDestination(for: ScenarioPickerScenario.self) { scenario in
                    ScenarioDetailPane(model: model, scenario: scenario)
                        .navigationTitle(scenario.title)
                        .navigationBarTitleDisplayMode(.inline)
                        .onAppear {
                            model.selectScenario(scenario.id)
                        }
                }
        }
        .tint(.blue)
        .onChange(of: model.presentationGeneration) {
            path.removeAll()
        }
        #else
        content
        #endif
    }

    private var content: some View {
        GeometryReader { proxy in
            let usesColumns = proxy.size.width >= ChromeBrowserMetrics.columnBreakpoint
            VStack(spacing: 0) {
                if let snapshot = model.snapshot {
                    if snapshot.sources.count > 1 {
                        ScenarioSourcePicker(model: model, sources: snapshot.sources)
                            .padding(.horizontal, ChromeBrowserMetrics.contentInset)
                            .padding(.top, ChromeBrowserMetrics.topInset)
                            .padding(.bottom, 6)
                    }
                    if usesColumns {
                        HStack(alignment: .top, spacing: 8) {
                            ScenarioList(model: model, pushesDetail: false)
                                .padding(4)
                                .chromeBrowserPlate()
                                .frame(minWidth: ChromeBrowserMetrics.listMinWidth)
                            ScenarioDetailPane(model: model, scenario: model.selectedScenario)
                                .chromeBrowserPlate()
                                .frame(width: ChromeBrowserMetrics.detailPaneWidth)
                        }
                        .padding(.horizontal, ChromeBrowserMetrics.contentInset)
                        .padding(.bottom, ChromeBrowserMetrics.contentInset)
                        .padding(.top, 2)
                    } else {
                        ScenarioList(model: model, pushesDetail: true)
                    }
                } else {
                    ProgressView("Loading scenarios…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }
}

#if os(iOS)
private struct ScenarioCloseButton: View {
    let model: ScenarioPickerModel

    var body: some View {
        Button("Close", systemImage: "xmark") {
            model.cancel()
        }
        .accessibilityIdentifier("openrct2.touch.scenario.close")
    }
}
#endif

/// Segmented when every source fits, otherwise a pull-down menu.
private struct ScenarioSourcePicker: View {
    let model: ScenarioPickerModel
    let sources: [ScenarioPickerSource]

    private var selection: Binding<Int32> {
        Binding(
            get: { model.selectedSourceID ?? sources.first?.id ?? 0 },
            set: { model.selectSource($0) }
        )
    }

    var body: some View {
        Group {
            #if os(macOS)
            ScrollView(.horizontal, showsIndicators: false) {
                picker
                    .pickerStyle(.segmented)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.vertical, 1)
            }
            .controlSize(.small)
            #else
            ViewThatFits(in: .horizontal) {
                picker
                    .pickerStyle(.segmented)
                    .fixedSize()
                picker
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            #endif
        }
        .accessibilityIdentifier("openrct2.touch.scenario.sources")
    }

    private var picker: some View {
        Picker("Source", selection: selection) {
            ForEach(sources) { source in
                Text(source.shortTitle).tag(source.id)
            }
        }
        .labelsHidden()
    }
}

private struct ScenarioList: View {
    let model: ScenarioPickerModel
    let pushesDetail: Bool
    @Environment(\.chromeGlass) private var glass

    private var scenarios: [ScenarioPickerScenario] {
        guard let sourceID = model.selectedSourceID else {
            return []
        }
        return model.scenarios(for: sourceID)
    }

    var body: some View {
        // No List(selection:): avoids the hard system selection colour; rows
        // draw the shared rounded highlight instead.
        List {
            if model.selectedSource?.showsCategories == true {
                ForEach(categoryIDs, id: \.self) { categoryID in
                    let matches = scenarios.filter { $0.categoryID == categoryID }
                    if let first = matches.first {
                        Text(first.categoryTitle)
                            .font(ChromeBrowserMetrics.headerFont)
                            .foregroundStyle(ChromeBrowserLabels(glass).secondary)
                            .padding(.horizontal, 8)
                            .padding(.top, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .chromeBrowserRow(selected: false)
                            .accessibilityAddTraits(.isHeader)
                        rows(matches)
                    }
                }
            } else {
                rows(scenarios)
            }
        }
        .chromeBrowserList()
        .overlay {
            if scenarios.isEmpty {
                ContentUnavailableView(
                    "No Scenarios",
                    systemImage: "flag.checkered",
                    description: Text("No scenarios from this source are installed.")
                )
            }
        }
    }

    private var categoryIDs: [Int32] {
        var seen = Set<Int32>()
        return scenarios.compactMap { scenario in
            seen.insert(scenario.categoryID).inserted ? scenario.categoryID : nil
        }
    }

    @ViewBuilder
    private func rows(_ scenarios: [ScenarioPickerScenario]) -> some View {
        ForEach(scenarios) { scenario in
            if pushesDetail {
                NavigationLink(value: scenario) {
                    ScenarioRow(scenario: scenario)
                }
                .chromeBrowserRow(selected: false)
                .accessibilityIdentifier("openrct2.touch.scenario.row.\(scenario.id)")
            } else {
                let selected = scenario.id == model.selectedScenarioID
                Button {
                    model.selectScenario(scenario.id)
                } label: {
                    ScenarioRow(scenario: scenario)
                }
                .buttonStyle(.plain)
                .chromeBrowserRow(selected: selected)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("openrct2.touch.scenario.row.\(scenario.id)")
            }
        }
    }
}

private struct ScenarioRow: View {
    let scenario: ScenarioPickerScenario
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        let labels = ChromeBrowserLabels(glass)
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(scenario.title)
                    .font(ChromeBrowserMetrics.rowTitleFont)
                    .foregroundStyle(labels.primary)
                    .lineLimit(1)
                if let completedBy = scenario.completedBy {
                    Text("Completed by \(completedBy)")
                        .font(ChromeBrowserMetrics.rowDetailFont)
                        .foregroundStyle(labels.secondary)
                        .lineLimit(1)
                } else if !scenario.details.isEmpty {
                    Text(scenario.details)
                        .font(ChromeBrowserMetrics.rowDetailFont)
                        .foregroundStyle(labels.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            if scenario.isLocked {
                Image(systemName: "lock.fill")
                    .foregroundStyle(labels.secondary)
                    .accessibilityLabel("Locked")
            } else if scenario.completedBy != nil {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .accessibilityLabel("Completed")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .opacity(scenario.isLocked ? 0.55 : 1)
    }
}

/// Preview, description, objective, and the Start button pinned below.
private struct ScenarioDetailPane: View {
    let model: ScenarioPickerModel
    let scenario: ScenarioPickerScenario?
    @Environment(\.chromeGlass) private var glass

    var body: some View {
        if let scenario {
            VStack(alignment: .leading, spacing: 10) {
                ScrollView {
                    details(scenario)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                ScenarioStartButton(model: model, scenario: scenario)
            }
            .padding(ChromeBrowserMetrics.contentInset)
        } else {
            ContentUnavailableView(
                "Choose a Scenario",
                systemImage: "flag.checkered",
                description: Text("Select a scenario to see its preview and objective.")
            )
        }
    }

    private func details(_ scenario: ScenarioPickerScenario) -> some View {
        let labels = ChromeBrowserLabels(glass)
        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(scenario.title)
                    .font(ChromeBrowserMetrics.detailTitleFont)
                    .foregroundStyle(labels.primary)
                if model.selectedSource?.showsCategories == true {
                    Text(scenario.categoryTitle)
                        .font(ChromeBrowserMetrics.rowDetailFont.weight(.semibold))
                        .foregroundStyle(labels.secondary)
                }
            }

            ScenarioPreviewArt(model: model, scenario: scenario)

            if scenario.isLocked {
                Label(model.snapshot?.lockedTitle ?? "Scenario Locked", systemImage: "lock.fill")
                    .font(ChromeBrowserMetrics.detailBodyFont.weight(.semibold))
                    .foregroundStyle(.orange)
                Text(model.snapshot?.lockedMessage ?? "Complete earlier scenarios to unlock this scenario.")
                    .font(ChromeBrowserMetrics.detailBodyFont)
                    .foregroundStyle(labels.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                if !scenario.details.isEmpty {
                    Text(scenario.details)
                        .font(ChromeBrowserMetrics.detailBodyFont)
                        .foregroundStyle(labels.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                section("Objective", scenario.objective, labels: labels)
                if let completedBy = scenario.completedBy {
                    section(
                        "Best Result",
                        "Completed by \(completedBy) with a company value of \(scenario.companyValue ?? "—").",
                        labels: labels
                    )
                }
                if let debugPath = scenario.debugPath {
                    section("Path", debugPath, labels: labels)
                }
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ text: String, labels: ChromeBrowserLabels) -> some View {
        if !text.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(ChromeBrowserMetrics.detailBodyFont.weight(.semibold))
                    .foregroundStyle(labels.primary)
                Text(text)
                    .font(ChromeBrowserMetrics.detailBodyFont)
                    .foregroundStyle(labels.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct ScenarioStartButton: View {
    let model: ScenarioPickerModel
    let scenario: ScenarioPickerScenario

    var body: some View {
        Button {
            model.start(scenario)
        } label: {
            Group {
                if model.isStarting {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Label("Start Scenario", systemImage: "play.fill")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .controlSize(ChromeBrowserMetrics.primaryControlSize)
        .disabled(scenario.isLocked || model.isStarting)
        .accessibilityIdentifier("openrct2.touch.scenario.start")
    }
}

private struct ScenarioPreviewArt: View {
    let model: ScenarioPickerModel
    let scenario: ScenarioPickerScenario

    var body: some View {
        ZStack {
            if scenario.isLocked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(.secondary)
            } else if model.isPreviewLoading {
                ProgressView("Loading preview…")
                    .controlSize(.small)
            } else if let image = model.previewImage {
                Image(decorative: image, scale: 1)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: 6, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                    }
            } else {
                Image(systemName: "photo")
                    .font(.system(size: 28))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 100, maxHeight: 180)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(scenario.isLocked ? "Locked scenario" : "Park preview")
    }
}
